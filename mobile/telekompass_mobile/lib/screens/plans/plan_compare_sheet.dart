import 'package:flutter/material.dart';

import '../../models/index.dart';
import '../../theme/index.dart';
import '../../utils/index.dart';

// ─────────────────────────────────────────────────────────────────────────────
// ─────────────────────────────────────────────────────────────────────────────
// plan_compare_sheet.dart
// Yan yana iki tarifeyi karşılaştıran, aşağıdan açılan (modal bottom sheet) ekran.
// Fiyat, internet, dakika, SMS, sözleşme ve ek ücret satırlarını gösterir;
// kazananı puanı yüksek olan tarife olarak özet kısmında vurgular.
// ─────────────────────────────────────────────────────────────────────────────
// Yan yana karşılaştırma ekranı
// ─────────────────────────────────────────────────────────────────────────────

/// [PlanCompareSheet] — İki tarifeyi yan yana karşılaştıran bottom sheet widget'ı.
/// [planA] ve [planB] parametreleri karşılaştırılacak iki tarifeyi temsil eder.
/// Operatipe göre vurgu rengi [_operatorColors] haritasından seçilir.
class PlanCompareSheet extends StatelessWidget {
  final Plan planA;
  final Plan planB;

  const PlanCompareSheet({
    super.key,
    required this.planA,
    required this.planB,
  });

  // Her operatip için marka rengi; eşleşme olmadığında uygulama birincil rengi kullanılır.
  static const _operatorColors = {
    'Turkcell': Color(0xFFFFCC00),
    'Vodafone': Color(0xFFE60000),
    'Turk Telekom': Color(0xFF005DAA),
    'Türk Telekom': Color(0xFF005DAA),
  };

  @override
  Widget build(BuildContext context) {
    final accentA = _operatorColors[planA.operatorName] ?? AppColors.primary;
    final accentB = _operatorColors[planB.operatorName] ?? AppColors.secondary;

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollCtrl) {
        return SingleChildScrollView(
          controller: scrollCtrl,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tarife Karşılaştırması',
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpacing.lg),

                // ── Plan başlıkları ──────────────────────────────────────
                Row(
                  children: [
                    Expanded(
                      child: _PlanHeader(plan: planA, accent: accentA),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: _PlanHeader(plan: planB, accent: accentB),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // ── Karşılaştırma tablosu ────────────────────────────────
                _CompareTable(planA: planA, planB: planB),

                const SizedBox(height: AppSpacing.xl),

                // ── Kazanan özeti ────────────────────────────────────────
                _WinnerSummary(planA: planA, planB: planB),

                const SizedBox(height: AppSpacing.xl),

                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Kapat'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Plan başlık kutusu
// ─────────────────────────────────────────────────────────────────────────────

/// [_PlanHeader] — Karşılaştırma tablosunun üszündeki tek bir tarife başlık kutusu.
/// Operatip adı, tarife adı ve aylık fiyatı gösterir.
/// [accent]: oöperätorün marka rengini alır.
class _PlanHeader extends StatelessWidget {
  final Plan plan;
  final Color accent;

  const _PlanHeader({required this.plan, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: accent.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            plan.operatorName,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            plan.name,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.w600),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            formatPrice(plan.basePrice),
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                ),
          ),
          Text(
            '/ay',
            style: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Karşılaştırma tablosu
// ─────────────────────────────────────────────────────────────────────────────

/// [_CompareTable] — İki tarifeyi satır satır karşılaştıran tablo.
/// Her satır için hangi tarafin kazandığı [_Winner] enum'ıyla belirlenir.
class _CompareTable extends StatelessWidget {
  final Plan planA;
  final Plan planB;

  const _CompareTable({required this.planA, required this.planB});

  @override
  Widget build(BuildContext context) {
    final rows = <_Row>[
      _Row(
        label: 'Aylık ücret',
        a: formatPrice(planA.basePrice),
        b: formatPrice(planB.basePrice),
        winnerIf: _Winner.lower,
        numA: planA.basePrice,
        numB: planB.basePrice,
      ),
      _Row(
        label: 'Efektif fiyat',
        a: formatPrice(planA.effectivePrice),
        b: formatPrice(planB.effectivePrice),
        winnerIf: _Winner.lower,
        numA: planA.effectivePrice,
        numB: planB.effectivePrice,
      ),
      _Row(
        label: 'İnternet',
        a: formatPlanDataBadge(
          isUnlimitedData: planA.isUnlimitedData,
          dataGb: planA.dataGb,
        ),
        b: formatPlanDataBadge(
          isUnlimitedData: planB.isUnlimitedData,
          dataGb: planB.dataGb,
        ),
        winnerIf: _Winner.higher,
        numA: planA.isUnlimitedData ? double.infinity : planA.dataGb,
        numB: planB.isUnlimitedData ? double.infinity : planB.dataGb,
      ),
      _Row(
        label: 'Dakika',
        a: formatPlanMinutesBadge(planA.minutes),
        b: formatPlanMinutesBadge(planB.minutes),
        winnerIf: _Winner.higher,
        numA: isUnlimitedQuota(planA.minutes)
            ? double.infinity
            : planA.minutes.toDouble(),
        numB: isUnlimitedQuota(planB.minutes)
            ? double.infinity
            : planB.minutes.toDouble(),
      ),
      _Row(
        label: 'SMS',
        a: formatPlanSmsBadge(planA.sms),
        b: formatPlanSmsBadge(planB.sms),
        winnerIf: _Winner.higher,
        numA: isUnlimitedQuota(planA.sms)
            ? double.infinity
            : planA.sms.toDouble(),
        numB: isUnlimitedQuota(planB.sms)
            ? double.infinity
            : planB.sms.toDouble(),
      ),
      _Row(
        label: 'Sözleşme',
        a: planA.contractMonths != null && planA.contractMonths! > 0
            ? '${planA.contractMonths} ay'
            : 'Taahhütsüz',
        b: planB.contractMonths != null && planB.contractMonths! > 0
            ? '${planB.contractMonths} ay'
            : 'Taahhütsüz',
        winnerIf: _Winner.lower,
        numA: planA.contractMonths?.toDouble() ?? 0,
        numB: planB.contractMonths?.toDouble() ?? 0,
      ),
      _Row(
        label: 'Ek ücret sayısı',
        a: '${planA.hiddenCosts.length}',
        b: '${planB.hiddenCosts.length}',
        winnerIf: _Winner.lower,
        numA: planA.hiddenCosts.length.toDouble(),
        numB: planB.hiddenCosts.length.toDouble(),
      ),
      if (planA.setupFee > 0 || planB.setupFee > 0)
        _Row(
          label: 'Kurulum ücreti',
          a: formatPrice(planA.setupFee),
          b: formatPrice(planB.setupFee),
          winnerIf: _Winner.lower,
          numA: planA.setupFee,
          numB: planB.setupFee,
        ),
    ];

    return Column(
      children: rows.map((row) => _CompareRow(row: row)).toList(),
    );
  }
}

/// [_Winner] — Bir karşılaştırma satırında hangi yönün kazanacığını belirleyen enum.
/// [lower]: düşük değer kazanandır (fiyat, sözleşme süresi); [higher]: yüksek değer (GB, dakika).
enum _Winner { lower, higher, none }

/// [_Row] — Karşılaştırma tablosunun tek bir satırını temsil eden veri modeli.
/// Metin değerleri (a, b) gösterim için; sayısal değerler (numA, numB) kazanan hesabı içindir.
class _Row {
  final String label;
  final String a;
  final String b;
  final _Winner winnerIf;
  final double numA;
  final double numB;

  const _Row({
    required this.label,
    required this.a,
    required this.b,
    required this.winnerIf,
    required this.numA,
    required this.numB,
  });

  // A tarafının kazanması koşulunu hesaplar.
  bool get aWins {
    if (winnerIf == _Winner.none) return false;
    if (numA == numB) return false;
    return winnerIf == _Winner.lower ? numA < numB : numA > numB;
  }

  // B tarafının kazanması koşulunu hesaplar.
  bool get bWins {
    if (winnerIf == _Winner.none) return false;
    if (numA == numB) return false;
    return winnerIf == _Winner.lower ? numB < numA : numB > numA;
  }
}

/// [_CompareRow] — Tek bir karşılaştırma satırını (özellik adı + A değeri + B değeri) gösteren widget.
class _CompareRow extends StatelessWidget {
  final _Row row;

  const _CompareRow({required this.row});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          // Label
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Text(
                row.label,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: AppColors.textSecondary),
              ),
            ),
          ),
          // A
          Expanded(
            flex: 2,
            child: _CellValue(
              value: row.a,
              wins: row.aWins,
            ),
          ),
          // B
          Expanded(
            flex: 2,
            child: _CellValue(
              value: row.b,
              wins: row.bWins,
            ),
          ),
        ],
      ),
    );
  }
}

/// [_CellValue] — Karşılaştırma satırındaki tek bir hücreyi gösteren widget.
/// [wins] true ise yeşil arka plan ve tik ikonu ile kazanan olduğunu vurgular.
class _CellValue extends StatelessWidget {
  final String value;
  final bool wins;

  const _CellValue({required this.value, required this.wins});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: wins
            ? AppColors.success.withValues(alpha: 0.1)
            : Colors.transparent,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (wins) ...[
            const Icon(Icons.check_circle,
                size: 12, color: AppColors.success),
            const SizedBox(width: 2),
          ],
          Flexible(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight:
                        wins ? FontWeight.w700 : FontWeight.normal,
                    color: wins ? AppColors.success : null,
                  ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Kazanan özeti
// ─────────────────────────────────────────────────────────────────────────────

/// [_WinnerSummary] — Fiyat, veri, dakika, ek ücret ve taahhüt kriterlerini
/// ağırlıklı puanlayarak daha iyi olan tarifeyi özet bir kart halinde gösterir.
/// Puanlar eşitse “dengeli seçim” mesajı görüntülenir.
class _WinnerSummary extends StatelessWidget {
  final Plan planA;
  final Plan planB;

  const _WinnerSummary({required this.planA, required this.planB});

  @override
  Widget build(BuildContext context) {
    // Basit skor: fiyat (-), GB (+), dakika (+), ek ücret sayısı (-)
    double scoreA = 0;
    double scoreB = 0;

    // Fiyat (daha ucuz = +2)
    if (planA.effectivePrice < planB.effectivePrice) {
      scoreA += 2;
    } else if (planB.effectivePrice < planA.effectivePrice) {
      scoreB += 2;
    }
    // GB (daha fazla = +2)
    final gbA = planA.isUnlimitedData ? 9999.0 : planA.dataGb;
    final gbB = planB.isUnlimitedData ? 9999.0 : planB.dataGb;
    if (gbA > gbB) {
      scoreA += 2;
    } else if (gbB > gbA) {
      scoreB += 2;
    }
    // Dakika (+1)
    final mA = isUnlimitedQuota(planA.minutes) ? 9999 : planA.minutes;
    final mB = isUnlimitedQuota(planB.minutes) ? 9999 : planB.minutes;
    if (mA > mB) {
      scoreA += 1;
    } else if (mB > mA) {
      scoreB += 1;
    }
    // Ek ücret yok (+1)
    if (planA.hiddenCosts.length < planB.hiddenCosts.length) {
      scoreA += 1;
    } else if (planB.hiddenCosts.length < planA.hiddenCosts.length) {
      scoreB += 1;
    }
    // Taahhütsüz (+1)
    final cA = planA.contractMonths ?? 0;
    final cB = planB.contractMonths ?? 0;
    if (cA < cB) {
      scoreA += 1;
    } else if (cB < cA) {
      scoreB += 1;
    }

    if (scoreA == scoreB) {
      return const _SummaryCard(
        icon: Icons.balance,
        color: AppColors.info,
        title: 'Dengeli seçim',
        message:
            'Her iki tarife de benzer değer sunuyor. Önceliğinize göre seçim yapabilirsiniz.',
      );
    }

    final winner = scoreA > scoreB ? planA : planB;
    final loser = scoreA > scoreB ? planB : planA;
    final priceDiff = (loser.effectivePrice - winner.effectivePrice).abs();

    return _SummaryCard(
      icon: Icons.emoji_events,
      color: AppColors.accent,
      title: '${winner.name} öne çıkıyor',
      message: priceDiff > 0
          ? '${winner.operatorName} tarifesi aylık ${formatPrice(priceDiff)} daha uygun ve daha iyi değer sunuyor.'
          : '${winner.operatorName} tarifesi genel olarak daha iyi değer sunuyor.',
    );
  }
}

/// [_SummaryCard] — Karşılaştırma sonucu özetini (kazanan tarife veya
/// dengeli seçim) renkli arka planlı bir kart olarak sunan widget.
class _SummaryCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String message;

  const _SummaryCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  message,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
