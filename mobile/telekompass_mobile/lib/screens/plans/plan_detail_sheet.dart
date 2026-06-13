import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/index.dart';
import '../../providers/index.dart';
import '../../theme/index.dart';
import '../../utils/index.dart';

// ─────────────────────────────────────────────────────────────────────────────
// plan_detail_sheet.dart
// Seçilen bir tarifeye ait tüm detayları (fiyat, özellikler, gizli maliyetler,
// 3 yıllık fiyat projeksiyonu) bottom sheet olarak gösteren ekran.
// ─────────────────────────────────────────────────────────────────────────────
// Tarife Detay — DraggableScrollableSheet
// ─────────────────────────────────────────────────────────────────────────────

/// [PlanDetailSheet] — Bir tarifeye tıklandığında aşağıdan kayan detay sayfası.
class PlanDetailSheet extends ConsumerWidget {
  final Plan plan;

  const PlanDetailSheet({super.key, required this.plan});

  // Operatip marka renkleri haritası.
  static const _operatorColors = {
    'Turkcell': Color(0xFFFFCC00),
    'Vodafone': Color(0xFFE60000),
    'Turk Telekom': Color(0xFF005DAA),
    'Türk Telekom': Color(0xFF005DAA),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = _operatorColors[plan.operatorName] ?? AppColors.primary;
    final isFavorite = ref.watch(
      favoritesProvider.select((ids) => ids.contains(plan.id)),
    );

    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.45,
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
                // ── Başlık + fiyat ──────────────────────────────────────
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Operatör rozeti
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(AppRadius.xs),
                            ),
                            child: Text(
                              plan.operatorName,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: accent,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            plan.name,
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            _planTypeLabel(plan.type),
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          formatPrice(plan.basePrice),
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        Text(
                          '/ay',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: AppColors.textSecondary),
                        ),
                        if (plan.firstMonthDiscount != null &&
                            plan.firstMonthDiscount! > 0) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.success.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(AppRadius.xs),
                            ),
                            child: Text(
                              '1. ay ${formatPrice(plan.firstMonthDiscount!)} indirim',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: AppColors.success,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // ── Özellik chips ────────────────────────────────────────
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    _FeatureChip(
                      icon: Icons.wifi,
                      label: formatPlanDataDetail(
                        isUnlimitedData: plan.isUnlimitedData,
                        dataGb: plan.dataGb,
                      ),
                      accent: AppColors.primary,
                    ),
                    _FeatureChip(
                      icon: Icons.phone_in_talk,
                      label: formatPlanMinutesDetail(plan.minutes),
                      accent: AppColors.info,
                    ),
                    _FeatureChip(
                      icon: Icons.sms,
                      label: formatPlanSmsDetail(plan.sms),
                      accent: AppColors.accent,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                const _SectionHeader(title: 'Tarife Detayları'),
                const SizedBox(height: AppSpacing.sm),
                _DetailRow(
                  label: 'Aylık ücret',
                  value: formatPrice(plan.basePrice),
                ),
                if (plan.firstMonthDiscount != null &&
                    plan.firstMonthDiscount! > 0)
                  _DetailRow(
                    label: 'İlk ay indirimi',
                    value: '- ${formatPrice(plan.firstMonthDiscount!)}',
                    valueColor: AppColors.success,
                  ),
                _DetailRow(
                  label: 'Sözleşme',
                  value: plan.contractMonths != null && plan.contractMonths! > 0
                      ? '${plan.contractMonths} ay taahhüt'
                      : 'Taahhütsüz',
                ),
                if (plan.setupFee > 0)
                  _DetailRow(
                    label: 'Kurulum ücreti',
                    value: formatPrice(plan.setupFee),
                    valueColor: AppColors.warning,
                  ),
                if (plan.cancellationFee > 0)
                  _DetailRow(
                    label: 'İptal ücreti',
                    value: formatPrice(plan.cancellationFee),
                    valueColor: AppColors.error,
                  ),
                if (plan.validUntil != null)
                  _DetailRow(
                    label: 'Kampanya bitiş',
                    value: formatDate(plan.validUntil!),
                  ),

                // ── Gizli maliyetler ─────────────────────────────────────
                const SizedBox(height: AppSpacing.lg),
                _SectionHeader(
                  title: 'Ek Ücretler',
                  badge: plan.hiddenCosts.isEmpty
                      ? null
                      : '${plan.hiddenCosts.length}',
                  badgeColor: AppColors.warning,
                ),
                const SizedBox(height: AppSpacing.sm),
                if (plan.hiddenCosts.isEmpty)
                  const _EmptyNote(
                    icon: Icons.check_circle_outline,
                    message: 'Bu tarife için kayıtlı ek ücret bulunmuyor.',
                    color: AppColors.success,
                  )
                else
                  ...plan.hiddenCosts.map(
                    (cost) => _HiddenCostTile(cost: cost),
                  ),

                // ── 3 yıllık fiyat projeksiyonu ───────────────────────────
                const SizedBox(height: AppSpacing.lg),
                _ThreeYearPriceProjection(
                  baseMonthlyPrice: plan.basePrice,
                  accent: accent,
                ),

                const SizedBox(height: AppSpacing.xl),

                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            ref.read(favoritesProvider.notifier).toggle(plan.id),
                        icon: Icon(
                          isFavorite ? Icons.favorite : Icons.favorite_border,
                          color: isFavorite ? AppColors.error : null,
                        ),
                        label: Text(
                          isFavorite ? 'Favorilerde' : 'Favorilere ekle',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Kapat'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _planTypeLabel(String type) {
    switch (type.toLowerCase()) {
      case 'postpaid':
        return 'Faturalı';
      case 'prepaid':
        return 'Faturasız';
      case 'business':
        return 'Kurumsal';
      default:
        return type;
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 3 yıllık fiyat projeksiyonu
// ─────────────────────────────────────────────────────────────────────────────

class _ThreeYearPriceProjection extends StatelessWidget {
  final double baseMonthlyPrice;
  final Color accent;

  const _ThreeYearPriceProjection({
    required this.baseMonthlyPrice,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final projection = computeThreeYearPriceProjection(
      currentMonthlyPrice: baseMonthlyPrice,
    );

    if (projection.isEmpty) {
      return const _EmptyNote(
        icon: Icons.calculate_outlined,
        message: 'Fiyat bilgisi olmadığı için projeksiyon hesaplanamıyor.',
        color: AppColors.textHint,
      );
    }

    final total = computeThreeYearTotalCost(projection);
    final priceChain = formatProjectionPriceChain(projection);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(title: '3 Yıllık Fiyat Projeksiyonu'),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Tahmini aylık ödemeler: $priceChain',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: accent.withValues(alpha: 0.22)),
          ),
          child: Column(
            children: [
              for (var i = 0; i < projection.length; i++) ...[
                if (i > 0) const Divider(height: AppSpacing.lg),
                _ProjectionRow(row: projection[i], accent: accent),
              ],
              const Divider(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '3 yıl toplam (tahmini)',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                  Text(
                    formatProjectionPrice(total),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProjectionRow extends StatelessWidget {
  final YearlyPriceProjection row;
  final Color accent;

  const _ProjectionRow({required this.row, required this.accent});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: row.isEstimate
                ? AppColors.textHint.withValues(alpha: 0.12)
                : accent.withValues(alpha: 0.18),
            shape: BoxShape.circle,
          ),
          child: Text(
            '${row.year}',
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: row.isEstimate ? AppColors.textSecondary : accent,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${row.year}. Yıl · ${row.label}',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (row.isEstimate && row.previousMonthlyPrice != null)
                Text(
                  '${formatProjectionPrice(row.previousMonthlyPrice!)} → '
                  '${formatProjectionPrice(row.monthlyPrice)}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.textHint,
                  ),
                ),
            ],
          ),
        ),
        Text(
          '${formatProjectionPrice(row.monthlyPrice)}/ay',
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: accent,
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Yardımcı widget'lar
// ─────────────────────────────────────────────────────────────────────────────

/// [_SectionHeader] — Bölüm başlığı ve isteğe bağlı sayısal rozet gösteren satır.
/// [badge]: rozette görünecek sayı (orn. ek ücret adetı); [badgeColor]: rozetin rengi.
class _SectionHeader extends StatelessWidget {
  final String title;
  final String? badge;
  final Color? badgeColor;

  const _SectionHeader({required this.title, this.badge, this.badgeColor});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        if (badge != null) ...[
          const SizedBox(width: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 2,
            ),
            decoration: BoxDecoration(
              color: (badgeColor ?? AppColors.primary).withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(AppRadius.circle),
            ),
            child: Text(
              badge!,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: badgeColor ?? AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
        ],
      ],
    );
  }
}

/// [_DetailRow] — Etiket + değer çiftini yatay düzende gösteren satır widget'ı.
/// [valueColor]: değer metnine uygulanan isteğe bağlı renk (hata, uyarı vb.).
class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _DetailRow({required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: AppColors.textSecondary),
            ),
          ),
          Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: valueColor,
                ),
          ),
        ],
      ),
    );
  }
}

/// [_HiddenCostTile] — Bir gizli / ek maliyeti (kurulum, iptal vb.) sarı tonunda
/// uyarı görünümüyle listeleyen kart widget'ı.
class _HiddenCostTile extends StatelessWidget {
  final HiddenCost cost;

  const _HiddenCostTile({required this.cost});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: AppColors.warning.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber_rounded,
              size: 18, color: AppColors.warning),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        cost.costType,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                    Text(
                      formatPrice(cost.amount),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.warning,
                          ),
                    ),
                  ],
                ),
                if (cost.description != null &&
                    cost.description!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    cost.description!,
                    style: Theme.of(context)
                        .textTheme
                        .labelSmall
                        ?.copyWith(color: AppColors.textSecondary),
                  ),
                ],
                const SizedBox(height: 2),
                Text(
                  cost.appliresWhen,
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(color: AppColors.textHint),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// [_FeatureChip] — İnternet, dakika veya SMS gibi bir tarife özelliğini
/// ikonlu etiket olarak gösteren chip widget'ı.
class _FeatureChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accent;

  const _FeatureChip({
    required this.icon,
    required this.label,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: accent.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: accent),
          const SizedBox(width: AppSpacing.xs),
          Text(
            label,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: accent, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// [_EmptyNote] — İçeriğin (haber, ek ücret vb.) boş olduğunda
/// tek satırlık ikon + metin açıklaması gösteren yardimci widget.
class _EmptyNote extends StatelessWidget {
  final IconData icon;
  final String message;
  final Color color;

  const _EmptyNote({
    required this.icon,
    required this.message,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            message,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
