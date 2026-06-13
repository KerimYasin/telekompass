/// Fiyat eşiğinin ötesinde Ana / Özel tarife sınıflandırması (backend ile uyumlu).
class PlanCategoryRules {
  PlanCategoryRules._();

  static const double priceCategoryThreshold = 450.0;

  static String _fold(String name) {
    var s = name.toLowerCase();
    const tr = {
      'ç': 'c',
      'ğ': 'g',
      'ı': 'i',
      'ö': 'o',
      'ş': 's',
      'ü': 'u',
      'â': 'a',
      'î': 'i',
      'û': 'u',
    };
    for (final e in tr.entries) {
      s = s.replaceAll(e.key, e.value);
    }
    return s;
  }

  static bool isForceSpecialTariffPlan(String name) {
    final n = name.toLowerCase();
    return n.contains('superbox') || n.contains('turbobox');
  }

  static bool _matchesAny(String folded, List<RegExp> patterns) =>
      patterns.any((p) => p.hasMatch(folded));

  static final _forceMainExclude = [
    RegExp(r'firsat\s+emektar'),
    RegExp(r'firsat\s+1200'),
  ];

  static final _forceMainPatterns = [
    RegExp(r'mutlu\s+cocuk'),
    RegExp(r'akilli\s+cocuk\s+saati'),
    RegExp(r'rahat\s+efsane\s+mega'),
    RegExp(r'kazandiran\+'),
    RegExp(r'gnc\+\s*ekstra'),
    RegExp(r'prestij\s+firsat'),
    RegExp(r'rahat\s+ol\b'),
    RegExp(r'rahat\s+diji'),
    RegExp(r'rahat\s+super\s+bol'),
    RegExp(r'^firsat\s+\d+\s*gb\b'),
    RegExp(r'firsat\s+\d+\s*gb\s+(ultra|mega|ekstra|ozel|indirim)'),
    RegExp(r'^firsat\s+\d+\s*gb\s+ozel\b'),
    RegExp(r'5g\s+cepte\b'),
    RegExp(r'(5g\s+)?ilk\s+turkcellim'),
    RegExp(r'\bkacmaz\b'),
    RegExp(r'maksi\s+pro\b'),
    RegExp(r'^emek\s+\d+\s*gb\b'),
    RegExp(r'bol\s+star\b'),
    RegExp(
      r'dolu\s+(yildiz|pro|eko|mega|star|ultra|maksi|super|ekstra)\b',
    ),
    RegExp(r'^dolu\s+\d+\s*gb\b'),
  ];

  /// Fiyat <=450 olsa bile Ana Tarife sekmesinde gösterilir.
  static bool isForceMainTariffPlan(String name) {
    final n = _fold(name);
    if (_matchesAny(n, _forceMainExclude)) return false;
    return _matchesAny(n, _forceMainPatterns);
  }

  static bool isMainTariff(String name, double basePrice) {
    if (isForceSpecialTariffPlan(name)) return false;
    if (isForceMainTariffPlan(name)) return true;
    return basePrice > priceCategoryThreshold;
  }

  static bool isSpecialTariff(String name, double basePrice) {
    if (isForceSpecialTariffPlan(name)) return true;
    if (isForceMainTariffPlan(name)) return false;
    return basePrice <= priceCategoryThreshold;
  }
}
