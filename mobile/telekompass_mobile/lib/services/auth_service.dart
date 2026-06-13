import 'package:flutter/foundation.dart';

import '../models/index.dart';
import '../config/auth_config.dart';
import 'api_service.dart';
import 'social_auth_service.dart';

class AuthService extends ChangeNotifier {
  final ApiService apiService;
  final SocialAuthService _socialAuthService;

  AuthService({
    required this.apiService,
    SocialAuthService? socialAuthService,
  }) : _socialAuthService = socialAuthService ?? SocialAuthService() {
    apiService.onUnauthorized = _handleUnauthorized;
  }

  User? _currentUser;
  bool _isLoading = false;
  bool _isLoggedIn = false;
  String? _errorMessage;

  // ── Getters ────────────────────────────────────────────────────────────────

  User? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  bool get isLoggedIn => _isLoggedIn;
  String? get errorMessage => _errorMessage;

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  /// Uygulama başladığında token varlığını kontrol eder.
  /// Token varsa kullanıcıyı oturumlu kabul eder; yoksa login ekranına yönlendir.
  Future<void> initialize() async {
    _setLoading(true);
    try {
      final token = await apiService.getToken();
      if (token == null) {
        _isLoggedIn = false;
        return;
      }

      // JWT payload'ından temel bilgileri çıkar
      final claims = apiService.decodeJwtPayload(token);
      final meta = await apiService.loadUserMeta();

      // Token süresi dolmuş mu?
      final exp = claims['exp'];
      if (exp != null) {
        final expiry =
            DateTime.fromMillisecondsSinceEpoch((exp as int) * 1000);
        if (expiry.isBefore(DateTime.now())) {
          // Token süresi dolmuş — temizle
          await apiService.clearToken();
          _isLoggedIn = false;
          return;
        }
      }

      _currentUser = User.fromJwtClaims(
        claims,
        email: meta['email'],
      ).copyWith(name: meta['name'] ?? meta['email']?.split('@').first);
      _isLoggedIn = true;
      _errorMessage = null;
    } catch (e) {
      _errorMessage = e.toString();
      _isLoggedIn = false;
    } finally {
      _setLoading(false);
    }
  }

  // ── Register ───────────────────────────────────────────────────────────────

  /// Kayıt akışı:
  /// 1. POST /auth/register → UserResponse (token yok)
  /// 2. POST /auth/login → TokenResponse → token'ları sakla
  Future<bool> register({
    required String email,
    required String password,
    String? fullName,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      // Step 1: Kayıt
      final registerResponse = await apiService.register(
        email: email,
        password: password,
        fullName: fullName,
      );

      // Backend UserResponse döner (id, email, is_active, created_at)
      // Token içeriyorsa (gelecek geliştirme) — doğrudan kullan
      if (registerResponse['access_token'] != null) {
        return await _storeTokensAndUser(
          registerResponse,
          email: email,
          name: fullName,
        );
      }

      // Step 2: Otomatik giriş
      final loginResponse = await apiService.login(
        email: email,
        password: password,
      );
      return await _storeTokensAndUser(
        loginResponse,
        email: email,
        name: fullName,
        userJsonFallback: registerResponse,
      );
    } catch (e) {
      _errorMessage = _friendlyError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // ── Login ──────────────────────────────────────────────────────────────────

  Future<bool> login({required String email, required String password}) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      final response = await apiService.login(
        email: email,
        password: password,
      );
      return await _storeTokensAndUser(response, email: email);
    } catch (e) {
      _errorMessage = _friendlyError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> loginWithGoogle() async {
    return _loginWithSocial(
      signIn: _socialAuthService.signInWithGoogle,
      exchange: (credentials) => apiService.loginWithGoogle(
        idToken: credentials.idToken,
        accessToken: credentials.accessToken,
        fullName: credentials.fullName,
        avatarUrl: credentials.avatarUrl,
      ),
      signOut: _socialAuthService.signOutGoogle,
    );
  }

  Future<bool> loginWithApple() async {
    return _loginWithSocial(
      signIn: _socialAuthService.signInWithApple,
      exchange: (credentials) {
        final idToken = credentials.idToken;
        if (idToken == null || idToken.isEmpty) {
          throw StateError('Apple oturum jetonu alınamadı.');
        }
        return apiService.loginWithApple(
          idToken: idToken,
          fullName: credentials.fullName,
        );
      },
    );
  }

  Future<bool> _loginWithSocial({
    required Future<SocialAuthCredentials?> Function() signIn,
    required Future<Map<String, dynamic>> Function(SocialAuthCredentials credentials)
        exchange,
    Future<void> Function()? signOut,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      final credentials = await signIn();
      if (credentials == null) {
        return false;
      }

      final response = await exchange(credentials);
      final email = credentials.email ?? 'social-user@telekompass.local';
      return await _storeTokensAndUser(
        response,
        email: email,
        name: credentials.fullName,
      );
    } catch (e) {
      await signOut?.call();
      _errorMessage = _friendlyError(e.toString());
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // ── Logout ─────────────────────────────────────────────────────────────────

  Future<void> logout() async {
    _setLoading(true);
    try {
      await apiService.clearToken();
      _currentUser = null;
      _isLoggedIn = false;
      _errorMessage = null;
      notifyListeners();
    } finally {
      _setLoading(false);
    }
  }

  // ── Internal helpers ───────────────────────────────────────────────────────

  Future<bool> _storeTokensAndUser(
    Map<String, dynamic> tokenResponse, {
    required String email,
    String? name,
    Map<String, dynamic>? userJsonFallback,
  }) async {
    final accessToken = tokenResponse['access_token'] as String?;
    if (accessToken == null) return false;

    await apiService.setToken(accessToken);

    final refreshToken = tokenResponse['refresh_token'] as String?;
    if (refreshToken != null) {
      await apiService.setRefreshToken(refreshToken);
    }

    // JWT payload'ından kullanıcı bilgisi
    final claims = apiService.decodeJwtPayload(accessToken);

    // Kullanıcı adı: öncelik sırası: form input > UserResponse > JWT claims
    final resolvedName = name?.trim().isNotEmpty == true
        ? name
        : userJsonFallback?['full_name']?.toString() ??
            userJsonFallback?['name']?.toString() ??
            claims['name']?.toString() ??
            email.split('@').first;

    await apiService.saveUserMeta(email: email, name: resolvedName);

    _currentUser = User.fromJwtClaims(claims, email: email)
        .copyWith(name: resolvedName);
    _isLoggedIn = true;
    _errorMessage = null;
    notifyListeners();
    return true;
  }

  void _handleUnauthorized() {
    _currentUser = null;
    _isLoggedIn = false;
    notifyListeners();
    // UI katmanı (main.dart / navigation) bu değişimi izleyerek login'e yönlendirir.
  }

  String _friendlyError(String raw) {
    if (raw.contains('E-posta veya şifre hatalı') ||
        raw.contains('401') ||
        raw.contains('Unauthorized')) {
      return 'E-posta veya şifre hatalı';
    }
    if (raw.contains('already') || raw.contains('zaten') ||
        raw.contains('exists')) {
      return 'Bu e-posta adresi zaten kullanımda';
    }
    if (raw.contains('bağlanılamıyor') ||
        raw.contains('connectionError') ||
        raw.contains('SocketException')) {
      return 'Sunucuya bağlanılamıyor. İnternet bağlantınızı kontrol edin.';
    }
    if (raw.contains('yapılandırılmamış') ||
        raw.contains('GOOGLE_WEB_CLIENT_ID') ||
        raw.contains('APPLE_SERVICE_ID') ||
        raw.contains('dart-define')) {
      final hint = AuthConfig.missingConfigMessage;
      if (hint.isNotEmpty) {
        return hint;
      }
      return 'Sosyal giriş yapılandırılmamış. mobile/telekompass_mobile/.env dosyasını kontrol edin.';
    }
    if (raw.contains('People API') ||
        raw.contains('people.googleapis.com') ||
        raw.contains('SERVICE_DISABLED')) {
      return 'Google People API kapalı. Cloud Console → Library → '
          '"Google People API" → Enable, birkaç dakika bekleyip tekrar dene.';
    }
    return raw;
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
