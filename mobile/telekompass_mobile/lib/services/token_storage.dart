import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// JWT ve kullanıcı meta verisi.
///
/// Web'de `http://192.168.x.x` gibi LAN adreslerinden açıldığında tarayıcı
/// [crypto.subtle] API'sini kapalı tutar (yalnızca HTTPS veya localhost güvenlidir).
/// [FlutterSecureStorage] bu durumda `generateKey` hatası verir; o zaman
/// [SharedPreferences] kullanılır (yerel demo / sunum için).
class TokenStorage {
  TokenStorage({FlutterSecureStorage? secure, SharedPreferences? prefs})
      : _secure = secure ?? const FlutterSecureStorage(),
        _prefs = prefs;

  final FlutterSecureStorage _secure;
  SharedPreferences? _prefs;

  static const _prefPrefix = 'tk_';

  /// Web + HTTP + LAN IP → düz depolama gerekir.
  bool get _usePlainWebStorage {
    if (!kIsWeb) return false;
    final host = Uri.base.host.toLowerCase();
    return host != 'localhost' && host != '127.0.0.1' && host != '[::1]';
  }

  Future<SharedPreferences> _prefsInstance() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<void> write(String key, String value) async {
    if (_usePlainWebStorage) {
      final p = await _prefsInstance();
      await p.setString('$_prefPrefix$key', value);
      return;
    }
    try {
      await _secure.write(key: key, value: value);
    } catch (_) {
      if (kIsWeb) {
        final p = await _prefsInstance();
        await p.setString('$_prefPrefix$key', value);
        return;
      }
      rethrow;
    }
  }

  Future<String?> read(String key) async {
    if (_usePlainWebStorage) {
      final p = await _prefsInstance();
      return p.getString('$_prefPrefix$key');
    }
    try {
      return await _secure.read(key: key);
    } catch (_) {
      if (kIsWeb) {
        final p = await _prefsInstance();
        return p.getString('$_prefPrefix$key');
      }
      rethrow;
    }
  }

  Future<void> delete(String key) async {
    if (_usePlainWebStorage) {
      final p = await _prefsInstance();
      await p.remove('$_prefPrefix$key');
      return;
    }
    try {
      await _secure.delete(key: key);
    } catch (_) {
      if (kIsWeb) {
        final p = await _prefsInstance();
        await p.remove('$_prefPrefix$key');
        return;
      }
      rethrow;
    }
  }
}
