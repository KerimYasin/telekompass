import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Google / Apple istemci kimlikleri.
/// Öncelik: `--dart-define` → `mobile/telekompass_mobile/.env` → `.env.example`
class AuthConfig {
  AuthConfig._();

  static const _googleFromDefine = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue: '',
  );
  static const _appleServiceFromDefine = String.fromEnvironment(
    'APPLE_SERVICE_ID',
    defaultValue: '',
  );
  static const _appleRedirectFromDefine = String.fromEnvironment(
    'APPLE_REDIRECT_URI',
    defaultValue: '',
  );

  static String _readEnv(String primaryKey, {List<String> fallbacks = const []}) {
    for (final key in [primaryKey, ...fallbacks]) {
      final value = dotenv.maybeGet(key)?.trim();
      if (value != null && value.isNotEmpty) {
        return value;
      }
    }
    return '';
  }

  static String get googleWebClientId {
    if (_googleFromDefine.trim().isNotEmpty) {
      return _googleFromDefine.trim();
    }
    return _readEnv(
      'GOOGLE_WEB_CLIENT_ID',
      fallbacks: const ['GOOGLE_CLIENT_ID'],
    );
  }

  static String get appleServiceId {
    if (_appleServiceFromDefine.trim().isNotEmpty) {
      return _appleServiceFromDefine.trim();
    }
    return _readEnv('APPLE_SERVICE_ID', fallbacks: const ['APPLE_CLIENT_ID']);
  }

  static String get appleRedirectUri {
    if (_appleRedirectFromDefine.trim().isNotEmpty) {
      return _appleRedirectFromDefine.trim();
    }
    return _readEnv('APPLE_REDIRECT_URI');
  }

  static bool get isGoogleConfigured => googleWebClientId.isNotEmpty;

  static bool get isAppleConfigured =>
      appleServiceId.isNotEmpty && appleRedirectUri.isNotEmpty;

  static String get missingGoogleConfigMessage {
    if (isGoogleConfigured) {
      return '';
    }
    return 'Eksik ayar: GOOGLE_WEB_CLIENT_ID. '
        'Dosya: mobile/telekompass_mobile/.env';
  }

  static String get missingAppleConfigMessage {
    if (isAppleConfigured) {
      return '';
    }
    return 'Eksik ayar: APPLE_SERVICE_ID + APPLE_REDIRECT_URI. '
        'Dosya: mobile/telekompass_mobile/.env';
  }

  static String get missingConfigMessage {
    final missing = <String>[];
    if (!isGoogleConfigured) {
      missing.add('GOOGLE_WEB_CLIENT_ID');
    }
    if (!isAppleConfigured) {
      missing.add('APPLE_SERVICE_ID + APPLE_REDIRECT_URI');
    }
    if (missing.isEmpty) {
      return '';
    }
    return 'Eksik ayar: ${missing.join(', ')}. '
        'Dosya: mobile/telekompass_mobile/.env';
  }
}
