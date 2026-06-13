/// Haber ve operatör kartları için yerel fallback görsel yolları.
class FallbackImageHelper {
  FallbackImageHelper._();

  static const List<String> turkcellPaths = [
    'assets/images/fallbacks/turkcell_0.png',
    'assets/images/fallbacks/turkcell_1.png',
    'assets/images/fallbacks/turkcell_2.png',
    'assets/images/fallbacks/turkcell_3.png',
  ];

  static const List<String> vodafonePaths = [
    'assets/images/fallbacks/vodafone_0.png',
    'assets/images/fallbacks/vodafone_1.jpg',
    'assets/images/fallbacks/vodafone_2.png',
    'assets/images/fallbacks/vodafone_3.png',
  ];

  static const List<String> turkTelekomPaths = [
    'assets/images/fallbacks/turk_telekom_0.png',
    'assets/images/fallbacks/turk_telekom_1.png',
    'assets/images/fallbacks/turk_telekom_2.png',
    'assets/images/fallbacks/turk_telekom_3.png',
  ];

  static String pickFromPaths(List<String> paths, String seed) {
    if (paths.isEmpty) {
      return defaultPath;
    }
    final index = seed.hashCode.abs() % paths.length;
    return paths[index];
  }

  static const String defaultPath = 'assets/images/fallbacks/default.png';

  /// Operatör adına göre deterministik fallback görsel döndürür.
  static String forOperator(String operatorName, {String? seed}) {
    final op = operatorName.trim().toLowerCase();
    final pickerSeed = seed ?? operatorName;

    if (op.contains('turkcell')) {
      return pickFromPaths(turkcellPaths, pickerSeed);
    }
    if (op.contains('vodafone')) {
      return pickFromPaths(vodafonePaths, pickerSeed);
    }
    if (op.contains('türk telekom') || op.contains('turk telekom')) {
      return pickFromPaths(turkTelekomPaths, pickerSeed);
    }
    if (op.contains('global')) {
      return 'assets/images/fallbacks/global.png';
    }

    return defaultPath;
  }

  /// Haber kartları için operatör + kategori bazlı fallback.
  static String forNews({
    required String operatorName,
    required String category,
    required String seed,
  }) {
    final op = operatorName.trim().toLowerCase();
    if (op.contains('turkcell')) {
      return pickFromPaths(turkcellPaths, seed);
    }
    if (op.contains('vodafone')) {
      return pickFromPaths(vodafonePaths, seed);
    }
    if (op.contains('türk telekom') || op.contains('turk telekom')) {
      return pickFromPaths(turkTelekomPaths, seed);
    }
    if (op.contains('global')) {
      return 'assets/images/fallbacks/global.png';
    }
    if (op.contains('5g') && op.contains('altyap')) {
      return 'assets/images/fallbacks/5g_altyapi.png';
    }

    final cat = category.trim().toLowerCase();
    if (cat.contains('kampanya') ||
        cat.contains('fiyat') ||
        cat.contains('fırsat') ||
        cat.contains('firsat')) {
      return 'assets/images/fallbacks/kampanya.png';
    }
    if (cat.contains('5g') || cat.contains('altyapı') || cat.contains('altyapi')) {
      return 'assets/images/fallbacks/5g_altyapi.png';
    }
    if (cat.contains('cihaz') || cat.contains('teknoloji')) {
      return 'assets/images/fallbacks/cihaz.png';
    }
    if (cat.contains('global')) {
      return 'assets/images/fallbacks/global.png';
    }

    return defaultPath;
  }

  static String? resolvedRemoteUrl(String? raw) {
    if (raw == null) {
      return null;
    }
    final value = raw.trim();
    if (value.isEmpty) {
      return null;
    }
    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return null;
    }
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      return null;
    }
    return value;
  }
}
