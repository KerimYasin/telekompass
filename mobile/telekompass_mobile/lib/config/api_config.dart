import 'package:flutter/foundation.dart';

/// Telekompass FastAPI (`telekompass/backend/app/main.py` → `prefix="/api/v1"`).
///
/// **Not:** `haber_proje` yalnızca haber ETL + `/api/haberler` sunar; tarife listesi burada
/// yok. Planlar/Tarifeler ekranı bu **Telekompass backend** ile konuşur (`GET /api/v1/plans`).
///
/// Yerel geliştirme (varsayılan `TELEKOMPASS_API_PORT=8000`):
/// - **Web (Chrome)** (`kIsWeb`): tam taban **`http://localhost:8000/api/v1`**
/// - **Android emülatör**: **`http://10.0.2.2:8000/api/v1`**
/// - **iOS simülatör / Windows masaüstü**: `http://127.0.0.1:<port>/api/v1`
///
/// Port varsayılanı `8000`. Başka port (ör. yanlışlıkla `haber_proje` Docker `8001`) için:
/// - `--dart-define=TELEKOMPASS_API_PORT=8001`
///
/// Tam taban veya kök host:
/// - `--dart-define=TELEKOMPASS_API_BASE=http://192.168.1.10:8000/api/v1`
/// - `--dart-define=TELEKOMPASS_API_HOST=http://192.168.1.10:8000`
class ApiConfig {
  /// Tam taban (trailing slash toleransı). Öncelik en yüksek.
  static const String _envFullBase = String.fromEnvironment(
    'TELEKOMPASS_API_BASE',
    defaultValue: '',
  );

  /// Sadece kök: `http://host:port` — `/api/v1` otomatik eklenir.
  static const String _envHost = String.fromEnvironment(
    'TELEKOMPASS_API_HOST',
    defaultValue: '',
  );

  /// Yerel kök seçilirken kullanılan port (`TELEKOMPASS_API_HOST` / `TELEKOMPASS_API_BASE`
  /// doluysa bu değer yok sayılır; host URL içindeki port geçerlidir).
  static const String _envPort = String.fromEnvironment(
    'TELEKOMPASS_API_PORT',
    defaultValue: '8000',
  );

  static const String healthEndpoint = '/health'; // kök; [healthUrl] kullanın
  static const String authRegisterEndpoint = '/auth/register';
  static const String authLoginEndpoint = '/auth/login';
  static const String authGoogleEndpoint = '/auth/google';
  static const String authAppleEndpoint = '/auth/apple';
  static const String operatorsEndpoint = '/operators';
  static const String plansEndpoint = '/plans';
  static const String plansCompareEndpoint = '/plans/compare';
  static const String newsEndpoint = '/news';
  static const String newsOperatorsEndpoint = '/news/meta/operatorler';
  static const String newsCategoriesEndpoint = '/news/meta/kategoriler';
  static const String newsStatsEndpoint = '/news/meta/istatistikler';
  static const String recommendationsEndpoint = '/recommendations';

  static const Duration connectionTimeout = Duration(seconds: 45);
  static const Duration receiveTimeout = Duration(seconds: 90);
  static const Duration sendTimeout = Duration(seconds: 45);

  static Map<String, String> get defaultHeaders => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

  static Map<String, String> authHeaders(String token) => {
        ...defaultHeaders,
        'Authorization': 'Bearer $token',
      };

  /// `GET /health` — FastAPI’de **kökte** (`/health`), `/api/v1` altında değil.
  static String get healthUrl => '${_originRoot()}/health';

  /// Dio `baseUrl`: `.../api/v1` (sonda `/` yok).
  static String get baseUrl {
    final trimmed = _envFullBase.trim();
    if (trimmed.isNotEmpty) {
      var u = trimmed;
      if (u.endsWith('/')) u = u.substring(0, u.length - 1);
      return u;
    }
    final host = _hostRootOnly();
    return '$host/api/v1';
  }

  static String _hostRootOnly() {
    final h = _envHost.trim();
    if (h.isNotEmpty) {
      final withScheme = (h.startsWith('http://') || h.startsWith('https://'))
          ? h
          : 'http://$h';
      return _stripTrailingSlash(withScheme);
    }

    final port = _envPort.trim().isEmpty ? '8000' : _envPort.trim();

    if (kIsWeb) {
      return 'http://localhost:$port';
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:$port';
    }

    return 'http://127.0.0.1:$port';
  }

  static String _originRoot() {
    final envBase = _envFullBase.trim();
    if (envBase.isNotEmpty) {
      try {
        return _stripTrailingSlash(Uri.parse(envBase).origin);
      } catch (_) {
        /* aşaıdaki mantığa düş */
      }
    }
    return _hostRootOnly();
  }

  static String _stripTrailingSlash(String s) =>
      s.endsWith('/') ? s.substring(0, s.length - 1) : s;
}
