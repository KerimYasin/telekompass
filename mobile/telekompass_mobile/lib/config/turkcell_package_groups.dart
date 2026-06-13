/// Turkcell paket grupları — resmi sitedeki "Paket Grupları" + ana tarife aileleri.
class TurkcellPackageGroup {
  const TurkcellPackageGroup({
    required this.id,
    required this.label,
    required this.patterns,
  });

  final String id;
  final String label;
  final List<RegExp> patterns;

  bool matchesPlanName(String name) {
    return patterns.any((p) => p.hasMatch(name));
  }

  /// Turkcell resmi grupları + CSV'de doğrulanmış anahtar kelimeler.
  static final List<TurkcellPackageGroup> all = [
    TurkcellPackageGroup(
      id: 'star',
      label: 'Star Paketler',
      patterns: [
        RegExp(r'\bstar\b', caseSensitive: false),
        RegExp(r'star\+', caseSensitive: false),
        RegExp(r'bol\s+star', caseSensitive: false),
        RegExp(r'dolu\s+star', caseSensitive: false),
        RegExp(r'rahat\s+(s[üu]per\s+)?star', caseSensitive: false),
        RegExp(r'kamu\s+star', caseSensitive: false),
        RegExp(r'alt[ıi]n\s+ya[şs]lar\s+star', caseSensitive: false),
      ],
    ),
    TurkcellPackageGroup(
      id: 'platinum',
      label: 'Platinum Paketler',
      patterns: [
        RegExp(r'platinum', caseSensitive: false),
        RegExp(r'prestij', caseSensitive: false),
      ],
    ),
    TurkcellPackageGroup(
      id: 'dev',
      label: 'Dev Paketler',
      patterns: [RegExp(r'dev devam', caseSensitive: false)],
    ),
    TurkcellPackageGroup(
      id: 'genc',
      label: 'Genç Paketler',
      patterns: [
        RegExp(r'\bgn[cç]\b', caseSensitive: false),
        RegExp(r'\bgenc\b', caseSensitive: false),
        RegExp(r'\bgen[cç]\b', caseSensitive: false),
        RegExp(r'freezone', caseSensitive: false),
        RegExp(r'kazand[ıi]ran\+', caseSensitive: false),
        RegExp(r'gn[cç]\+\s*ekstra', caseSensitive: false),
        RegExp(r'5g\s+cepte', caseSensitive: false),
        RegExp(r'(5g\s+)?[iı]lk\s+turkcellim', caseSensitive: false),
        RegExp(r'5g\s+ultra\s+gn[cç]', caseSensitive: false),
      ],
    ),
  ];

  /// Özel Tarife sekmesinde gösterilmeyen Turkcell paket grupları.
  static const _hiddenOnSpecialTab = {'cocuk', 'esneyen', 'dev'};

  /// Aktif sekmeye göre chip bar'da gösterilecek gruplar.
  static List<TurkcellPackageGroup> visibleForSpecialTab(bool isSpecialTab) {
    if (!isSpecialTab) return all;
    return all
        .where((g) => !_hiddenOnSpecialTab.contains(g.id))
        .toList(growable: false);
  }

  static bool isHiddenOnSpecialTab(String? id) {
    if (id == null) return false;
    return _hiddenOnSpecialTab.contains(id);
  }

  static TurkcellPackageGroup? byId(String? id) {
    if (id == null) return null;
    for (final g in all) {
      if (g.id == id) return g;
    }
    return null;
  }
}
