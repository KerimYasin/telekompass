import 'dart:convert';
import 'dart:developer' as developer;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'token_storage.dart';
import '../config/api_config.dart';
import '../models/index.dart';

class ApiService {
  late final Dio dio;
  final TokenStorage _storage = TokenStorage();
  String? _accessToken;

  /// Opsiyonel 401 callback: AuthService tarafından atanır.
  void Function()? onUnauthorized;

  ApiService() {
    // ignore: avoid_print — uçtan uca sağlık: uygulama açılışında çözümlenen API kökü
    print('🌐 Telekompass API baseUrl = ${ApiConfig.baseUrl}');
    // ignore: avoid_print
    print('🌐 Health URL (kök) = ${ApiConfig.healthUrl}');
    if (kDebugMode) {
      debugPrint('[ApiService] kIsWeb=$kIsWeb  platform=${defaultTargetPlatform.name}');
      debugPrint('[ApiService] Dio baseUrl → ${ApiConfig.baseUrl}');
      debugPrint('[ApiService] Health probe → ${ApiConfig.healthUrl}');
    }

    dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: ApiConfig.connectionTimeout,
        receiveTimeout: ApiConfig.receiveTimeout,
        sendTimeout: ApiConfig.sendTimeout,
        headers: ApiConfig.defaultHeaders,
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await getToken();
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          // ignore: avoid_print — agresif terminal logu (Web / emülatör)
          print('🚀 İSTEK ATILIYOR: ${options.uri}');
          return handler.next(options);
        },
        onError: (DioException error, handler) {
          final uri = error.requestOptions.uri.toString();
          // ignore: avoid_print — agresif terminal logu (bağlantı / HTTP hataları)
          print(
            '❌ BAĞLANTI HATASI: type=${error.type} | ${error.message} | $uri'
            '${error.response != null ? ' | status=${error.response?.statusCode}' : ''}',
          );
          if (error.response?.statusCode == 401) {
            onUnauthorized?.call();
          }
          return handler.next(error);
        },
      ),
    );
  }

  // ── Token management ──────────────────────────────────────────────────────

  Future<void> setToken(String token) async {
    _accessToken = token;
    await _storage.write('access_token', token);
  }

  Future<String?> getToken() async {
    if (_accessToken != null) return _accessToken;
    _accessToken = await _storage.read('access_token');
    return _accessToken;
  }

  Future<void> setRefreshToken(String token) async {
    await _storage.write('refresh_token', token);
  }

  Future<String?> getRefreshToken() async {
    return _storage.read('refresh_token');
  }

  Future<void> clearToken() async {
    _accessToken = null;
    await _storage.delete('access_token');
    await _storage.delete('refresh_token');
    await _storage.delete('user_email');
    await _storage.delete('user_name');
  }

  Future<void> saveUserMeta({
    required String email,
    String? name,
  }) async {
    await _storage.write('user_email', email);
    if (name != null) await _storage.write('user_name', name);
  }

  Future<Map<String, String?>> loadUserMeta() async {
    return {
      'email': await _storage.read('user_email'),
      'name': await _storage.read('user_name'),
    };
  }

  // ── JWT decoder (dart:convert, no extra package) ──────────────────────────

  /// JWT payload'ını decode eder (imza doğrulamaz, sadece claims okur).
  Map<String, dynamic> decodeJwtPayload(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return {};
      final payload = base64Url.normalize(parts[1]);
      final decoded = utf8.decode(base64Url.decode(payload));
      return json.decode(decoded) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  // ── Auth ──────────────────────────────────────────────────────────────────

  /// Yeni kullanıcı kaydı.
  /// Backend: `POST /auth/register` → `UserResponse` (envelope yok)
  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    String? fullName,
  }) async {
    try {
      final response = await dio.post(
        ApiConfig.authRegisterEndpoint,
        data: {
          'email': email.trim(),
          'password': password,
          if (fullName != null && fullName.trim().isNotEmpty)
            'full_name': fullName.trim(),
        },
      );
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  /// Kullanıcı girişi.
  /// Backend: `POST /auth/login` → `{ access_token, refresh_token, token_type }` (envelope yok)
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await dio.post(
        ApiConfig.authLoginEndpoint,
        data: {'email': email.trim(), 'password': password},
      );
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  /// Google ile giriş (id_token veya access_token).
  Future<Map<String, dynamic>> loginWithGoogle({
    String? idToken,
    String? accessToken,
    String? fullName,
    String? avatarUrl,
  }) async {
    return _oauthLogin(
      endpoint: ApiConfig.authGoogleEndpoint,
      idToken: idToken,
      accessToken: accessToken,
      fullName: fullName,
      avatarUrl: avatarUrl,
    );
  }

  /// Apple identity token ile giriş.
  Future<Map<String, dynamic>> loginWithApple({
    required String idToken,
    String? fullName,
  }) async {
    return _oauthLogin(
      endpoint: ApiConfig.authAppleEndpoint,
      idToken: idToken,
      fullName: fullName,
    );
  }

  Future<Map<String, dynamic>> _oauthLogin({
    required String endpoint,
    String? idToken,
    String? accessToken,
    String? fullName,
    String? avatarUrl,
  }) async {
    try {
      final response = await dio.post(
        endpoint,
        data: {
          if (idToken != null && idToken.isNotEmpty) 'id_token': idToken,
          if (accessToken != null && accessToken.isNotEmpty)
            'access_token': accessToken,
          if (fullName != null && fullName.trim().isNotEmpty)
            'full_name': fullName.trim(),
          if (avatarUrl != null && avatarUrl.trim().isNotEmpty)
            'avatar_url': avatarUrl.trim(),
        },
      );
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // ── Operators ─────────────────────────────────────────────────────────────

  Future<List<Operator>> getOperators() async {
    try {
      final response = await dio.get(ApiConfig.operatorsEndpoint);
      final data = response.data;
      if (data == null) return <Operator>[];
      final list = data as List;
      return list
          .map((e) => Operator.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      _logDioFailure('GET ${ApiConfig.operatorsEndpoint}', e);
      throw _handleError(e);
    }
  }

  // ── Plans ─────────────────────────────────────────────────────────────────

  /// FastAPI: `GET /api/v1/plans` — `operator` **slug** (örn. `turkcell`), uuid değil.
  Future<List<Plan>> getPlans({
    String? operator,
    double? minPrice,
    double? maxPrice,
    double? minData,
    int? page,
    int? pageSize,
    bool excludeAnomalies = true,
    String? billingPeriod,
    String? category,
  }) async {
    try {
      final queryParams = <String, dynamic>{
        'exclude_anomalies': excludeAnomalies,
        'quality_filter': true,
      };
      final op = operator?.trim();
      if (op != null && op.isNotEmpty) queryParams['operator'] = op;
      if (minPrice != null) queryParams['min_price'] = minPrice;
      if (maxPrice != null) queryParams['max_price'] = maxPrice;
      if (minData != null) queryParams['min_data'] = minData;
      if (page != null) queryParams['page'] = page;
      if (pageSize != null) queryParams['limit'] = pageSize;
      final bp = billingPeriod?.trim();
      if (bp != null && bp.isNotEmpty) queryParams['billing_period'] = bp;
      final cat = category?.trim();
      if (cat != null && cat.isNotEmpty) queryParams['category'] = cat;

      if (kDebugMode) {
        final qs = queryParams.entries
            .map(
              (e) =>
                  '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent('${e.value}')}',
            )
            .join('&');
        debugPrint(
          '[ApiService] getPlans → ${dio.options.baseUrl}${ApiConfig.plansEndpoint}'
          '${qs.isNotEmpty ? '?$qs' : ''}',
        );
      }

      final response = await dio.get(
        ApiConfig.plansEndpoint,
        queryParameters: queryParams,
      );
      if (kDebugMode) {
        debugPrint(
          '[ApiService] getPlans ← status=${response.statusCode}, '
          'type=${response.data.runtimeType}',
        );
      }
      final raw = response.data;
      if (raw == null) {
        if (kDebugMode) {
          debugPrint('[ApiService] getPlans ← body null, boş liste kabul edildi');
        }
        return <Plan>[];
      }
      if (raw is! List) {
        final msg =
            'Beklenmeyen tarife yanıtı (liste değil): ${raw.runtimeType} — $raw';
        debugPrint('[ApiService] getPlans FORMAT: $msg');
        developer.log(msg, name: 'TelekompassApi');
        throw FormatException(msg);
      }
      final parsedPlans = raw
          .map((e) => Plan.fromJson(e as Map<String, dynamic>))
          .toList();
      // ignore: avoid_print — DEBUG: ham yanıt (UI / PlanList filtreleri uygulanmadan önce, bu GET sayfasının kart sayısı)
      print(
        '🚨 DİKKAT: VERİTABANINDAN ÇEKİLEN HAM TARİFE SAYISI: ${parsedPlans.length}',
      );
      return parsedPlans;
    } on DioException catch (e) {
      _logDioFailure('GET ${ApiConfig.plansEndpoint}', e);
      throw _handleError(e);
    } catch (e, st) {
      final buf =
          '[TelekompassApi] GET ${ApiConfig.plansEndpoint} beklenmeyen hata: $e';
      developer.log(buf, name: 'TelekompassApi', error: e, stackTrace: st);
      debugPrint('$buf\n$st');
      rethrow;
    }
  }

  Future<Map<String, dynamic>> comparePlans({
    required double dataGb,
    required int minutes,
    required int sms,
    required double maxPrice,
  }) async {
    try {
      final response = await dio.post(
        ApiConfig.plansCompareEndpoint,
        data: {
          'data_gb': dataGb,
          'minutes': minutes,
          'sms': sms,
          'max_price': maxPrice,
        },
      );
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      _logDioFailure('POST ${ApiConfig.plansCompareEndpoint}', e);
      throw _handleError(e);
    }
  }

  // ── News ──────────────────────────────────────────────────────────────────

  /// Sayfalanmış haber listesi — backend `{ success, data, error }` zarfını açar.
  Future<NewsPage> getNews({
    String? operator,
    String? kategori,
    bool aktif = true,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final queryParams = <String, dynamic>{
        'page': page,
        'page_size': pageSize,
        'aktif': aktif,
      };
      if (operator != null && operator.isNotEmpty) {
        queryParams['operator'] = operator;
      }
      if (kategori != null && kategori.isNotEmpty) {
        queryParams['kategori'] = kategori;
      }

      final response = await dio.get(
        ApiConfig.newsEndpoint,
        queryParameters: queryParams,
      );
      final envelope = response.data as Map<String, dynamic>;
      if (envelope['success'] != true) {
        throw envelope['error'] ?? 'API hatası';
      }
      return NewsPage.fromJson(envelope['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  /// Haberlerde mevcut operatör isimlerini döner (filtre için).
  Future<List<String>> getNewsOperators() async {
    try {
      final response = await dio.get(ApiConfig.newsOperatorsEndpoint);
      final envelope = response.data as Map<String, dynamic>;
      if (envelope['success'] != true) {
        throw envelope['error'] ?? 'Operatörler alınamadı';
      }
      return List<String>.from(envelope['data'] as List);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  /// Mevcut kategori listesini döner — /news/meta/kategoriler
  Future<List<String>> getNewsCategories() async {
    try {
      final response = await dio.get(ApiConfig.newsCategoriesEndpoint);
      final envelope = response.data as Map<String, dynamic>;
      if (envelope['success'] != true) {
        throw envelope['error'] ?? 'Kategoriler alınamadı';
      }
      return List<String>.from(envelope['data'] as List);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // ── Recommendations ───────────────────────────────────────────────────────

  Future<List<RecommendationResult>> getRecommendations({
    required RecommendationRequest request,
  }) async {
    try {
      final response = await dio.post(
        ApiConfig.recommendationsEndpoint,
        data: request.toJson(),
      );
      final body = response.data;
      List<dynamic> list;
      if (body is List) {
        list = body;
      } else if (body is Map<String, dynamic>) {
        list = (body['recommended'] as List<dynamic>?) ?? [];
      } else {
        list = [];
      }
      return list
          .map((e) => RecommendationResult.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // ── Health ────────────────────────────────────────────────────────────────

  Future<bool> healthCheck() async {
    try {
      await dio.get(ApiConfig.healthUrl);
      return true;
    } on DioException catch (e) {
      _logDioFailure('GET /health', e);
      return false;
    } catch (_) {
      return false;
    }
  }

  // ── Error handler ─────────────────────────────────────────────────────────

  void _logDioFailure(String label, DioException e) {
    final uri = e.requestOptions.uri.toString();
    final status = e.response?.statusCode;
    final body = e.response?.data;
    final msg = StringBuffer()
      ..writeln('[TelekompassApi] $label FAILED')
      ..writeln('  uri: $uri')
      ..writeln('  dioType: ${e.type}')
      ..writeln('  message: ${e.message}');
    if (status != null) {
      msg.writeln('  status: $status');
      msg.writeln('  body: $body');
    }
    final text = msg.toString();
    developer.log(text, name: 'TelekompassApi');
    debugPrint(text);
  }

  String _handleError(DioException error) {
    if (error.response != null) {
      final statusCode = error.response!.statusCode;
      final data = error.response!.data;
      String message;
      if (data is Map) {
        message = data['detail']?.toString() ??
            data['error']?.toString() ??
            'Bilinmeyen hata';
      } else {
        message = data?.toString() ?? 'Bilinmeyen hata';
      }
      if (statusCode == 401) return 'E-posta veya şifre hatalı';
      if (statusCode == 400) return message;
      if (statusCode == 404) {
        if (error.requestOptions.path.contains('/auth/google') ||
            error.requestOptions.path.contains('/auth/apple')) {
          return 'Sosyal giriş sunucuda aktif değil. Backend\'i yeniden başlatın.';
        }
        return 'Kayıt bulunamadı';
      }
      if (statusCode == 422) return 'Geçersiz istek formatı';
      return 'Sunucu hatası ($statusCode): $message';
    } else if (error.type == DioExceptionType.connectionTimeout) {
      return 'Bağlantı zaman aşımı. İnternet bağlantınızı kontrol edin.';
    } else if (error.type == DioExceptionType.receiveTimeout) {
      return 'Sunucu yanıt vermedi. Lütfen tekrar deneyin.';
    } else if (error.type == DioExceptionType.connectionError) {
      return 'Sunucuya bağlanılamıyor. İnternet bağlantınızı kontrol edin.';
    } else {
      return 'Ağ hatası: ${error.message}';
    }
  }
}
