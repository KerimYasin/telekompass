/// Operatörden bağımsız tarife özellik grupları (Paket Adı kalıpları).
class PlanFeatureGroup {
  const PlanFeatureGroup({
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

  static final List<PlanFeatureGroup> all = [
    PlanFeatureGroup(
      id: 'sinirsiz_sosyal',
      label: 'Sınırsız Sosyal',
      patterns: [RegExp(r'sosyal', caseSensitive: false)],
    ),
    PlanFeatureGroup(
      id: 'prime_netflix',
      label: 'Prime / Netflix',
      patterns: [
        RegExp(r'prime', caseSensitive: false),
        RegExp(r'netflix', caseSensitive: false),
      ],
    ),
    PlanFeatureGroup(
      id: 'cep_magnet',
      label: 'Cep Magnet / Magnet',
      patterns: [RegExp(r'magnet', caseSensitive: false)],
    ),
    PlanFeatureGroup(
      id: 'yurt_disi',
      label: 'Yurt Dışı / Global',
      patterns: [
        RegExp(r'yurt\s*d[ıi]ş', caseSensitive: false),
        RegExp(r'\bglobal\b', caseSensitive: false),
        RegExp(r'suudi', caseSensitive: false),
        RegExp(r'avantaj\s+turist', caseSensitive: false),
        RegExp(r'tourist', caseSensitive: false),
        RegExp(r'avrupa\s+gezgin', caseSensitive: false),
        RegExp(r'alo\s+avrupa', caseSensitive: false),
        RegExp(r'ekonomik\s+avrupa', caseSensitive: false),
      ],
    ),
  ];

  static PlanFeatureGroup? byId(String? id) {
    if (id == null) return null;
    for (final g in all) {
      if (g.id == id) return g;
    }
    return null;
  }
}
