/// Özel Tarife sekmesine özgü tarife grupları — CSV'de doğrulanmış anahtar kelimeler.
class SpecialTariffGroup {
  const SpecialTariffGroup({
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

  static final List<SpecialTariffGroup> all = [
    SpecialTariffGroup(
      id: 'meb',
      label: 'MEB Tarifesi',
      patterns: [RegExp(r'\bMEB\b')],
    ),
    SpecialTariffGroup(
      id: 'hit_ezber_lider',
      label: 'Hit / Ezber Bozan / Yeni Lider',
      patterns: [
        RegExp(r'\bhit\b', caseSensitive: false),
        RegExp(r'ezber\s+bozan', caseSensitive: false),
        RegExp(r'yeni\s+lider', caseSensitive: false),
      ],
    ),
    SpecialTariffGroup(
      id: 'turbobox',
      label: 'Turbobox / TurboBox Go',
      patterns: [RegExp(r'turbobox', caseSensitive: false)],
    ),
    SpecialTariffGroup(
      id: 'enerji_selfy',
      label: 'Enerji / Selfy 1artı1',
      patterns: [
        RegExp(r'\benerji\b', caseSensitive: false),
        RegExp(r'\bselfy\b', caseSensitive: false),
      ],
    ),
  ];

  static SpecialTariffGroup? byId(String? id) {
    if (id == null) return null;
    for (final g in all) {
      if (g.id == id) return g;
    }
    return null;
  }
}
