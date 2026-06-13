/// Tarife fiyatı için 3 yıllık aylık ücret projeksiyonu.
///
/// Her yıl bir önceki yılın fiyatına [annualIncreaseRate] uygulanır
/// (bileşik artış). Örnek: 500 ₺, %40 → 700 ₺ → 980 ₺.
const double kDefaultAnnualPriceIncreaseRate = 0.40;

class YearlyPriceProjection {
  const YearlyPriceProjection({
    required this.year,
    required this.label,
    required this.monthlyPrice,
    this.previousMonthlyPrice,
    required this.isEstimate,
  });

  final int year;
  final String label;
  final double monthlyPrice;
  final double? previousMonthlyPrice;
  final bool isEstimate;
}

List<YearlyPriceProjection> computeThreeYearPriceProjection({
  required double currentMonthlyPrice,
  double annualIncreaseRate = kDefaultAnnualPriceIncreaseRate,
}) {
  if (currentMonthlyPrice <= 0) {
    return const [];
  }

  var price = currentMonthlyPrice.roundToDouble();
  final rows = <YearlyPriceProjection>[
    YearlyPriceProjection(
      year: 1,
      label: 'Güncel fiyat',
      monthlyPrice: price,
      isEstimate: false,
    ),
  ];

  for (var year = 2; year <= 3; year++) {
    final previous = price;
    price = (price * (1 + annualIncreaseRate)).roundToDouble();
    rows.add(
      YearlyPriceProjection(
        year: year,
        label: 'Tahmini',
        monthlyPrice: price,
        previousMonthlyPrice: previous,
        isEstimate: true,
      ),
    );
  }

  return rows;
}

/// 36 ay için tahmini toplam (her yıl 12 ay aynı aylık ücret varsayımı).
double computeThreeYearTotalCost(List<YearlyPriceProjection> projection) {
  return projection.fold<double>(
    0,
    (sum, row) => sum + row.monthlyPrice * 12,
  );
}

String formatProjectionPrice(double price) {
  return '₺${price.round()}';
}

/// Örn: ₺100 → ₺140 → ₺196
String formatProjectionPriceChain(List<YearlyPriceProjection> projection) {
  return projection.map((r) => formatProjectionPrice(r.monthlyPrice)).join(' → ');
}
