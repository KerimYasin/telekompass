// ─────────────────────────────────────────────────────────────────────────────
// recommendations_screen.dart
// ProfileFormScreen'den gelen isteğe göre API'nin döndürdüğü tarife
// önerilerini listeleyen sonuç ekranı.
// Tarifeler "Senin için en karlısı" (yeşil vurgulu) ve standart (nötr)
// olmak üzere iki görsel formatta sunulur.
// ─────────────────────────────────────────────────────────────────────────────
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/recommendation.dart';
import '../../providers/service_provider.dart';
import '../../theme/index.dart';
import '../../utils/format_helper.dart';

/// [RecommendationsScreen] — Öneri sonuçlarını gösteren ekran.
/// Riverpod [ConsumerWidget]; [recommendationServiceProvider] üzerinden
/// sıralanmış sonuçları ve son isteği okur.
class RecommendationsScreen extends ConsumerWidget {
  const RecommendationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(recommendationServiceProvider);
    final results = service.sortedResults;
    final request = service.lastRequest;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 130,
            pinned: true,
            backgroundColor: AppColors.secondary,
            leading: IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.arrow_back, color: Colors.white),
            ),
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.fromLTRB(56, 0, 20, 16),
              title: const Text(
                'Sana Özel Tarifeler',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.secondary, AppColors.primary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
          ),
          if (service.isLoading)
            const SliverFillRemaining(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: AppSpacing.md),
                    Text('Tarifeler analiz ediliyor...'),
                  ],
                ),
              ),
            )
          else if (service.errorMessage != null)
            SliverFillRemaining(
              child: _ErrorState(
                message: service.errorMessage!,
                onRetry: () {
                  if (request != null) {
                    service.fetchRecommendations(request);
                  }
                },
              ),
            )
          else if (results.isEmpty)
            const SliverFillRemaining(
              child: _EmptyState(),
            )
          else ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  0,
                ),
                child: _SummaryBanner(
                  request: request!,
                  advantageousCount:
                      results.where((r) => r.isAdvantageousForSwitch).length,
                  totalCount: results.length,
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.all(AppSpacing.md),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final result = results[index];
                    return Padding(
                      padding:
                          const EdgeInsets.only(bottom: AppSpacing.md),
                      child: result.isAdvantageousForSwitch
                          ? _AdvantageousCard(result: result)
                          : _StandardCard(result: result),
                    );
                  },
                  childCount: results.length,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Özet Banner ─────────────────────────────────────────────────────────────

/// [_SummaryBanner] — Analiz sonucu özeti kartı.
/// Kullanıcının girdiği parametreleri (operatör, müşteri tipi, fatura, cayma)
/// chip listesi hâlinde ve karlı tarife sayısını yeşil rozet olarak gösterir.
class _SummaryBanner extends StatelessWidget {
  final RecommendationRequest request;
  final int advantageousCount;
  final int totalCount;

  const _SummaryBanner({
    required this.request,
    required this.advantageousCount,
    required this.totalCount,
  });

  @override
  Widget build(BuildContext context) {
    final audienceLabel =
        TargetAudience.fromValue(request.targetAudience).label;

    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: colorScheme.outline.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.analytics_outlined,
                color: AppColors.primary,
                size: 20,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Analiz Özeti',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              _SummaryChip(
                icon: Icons.person_outline,
                label: '$audienceLabel • ${request.isNewCustomer ? "Yeni müşteri" : "Mevcut müşteri"}',
              ),
              _SummaryChip(
                icon: Icons.receipt_long,
                label:
                    'Fatura: ₺${request.currentMonthlyBill.toStringAsFixed(0)}/ay',
              ),
              _SummaryChip(
                icon: Icons.event,
                label: '${request.monthsRemainingInContract} ay kaldı',
              ),
              if (request.estimatedCancellationFee > 0)
                _SummaryChip(
                  icon: Icons.warning_amber_outlined,
                  label:
                      'Cayma: ₺${request.estimatedCancellationFee.toStringAsFixed(0)}',
                  color: AppColors.warning,
                ),
              if (request.isUsageFilterActive) ...[
                if (request.minDataGb != null)
                  _SummaryChip(
                    icon: Icons.wifi,
                    label: 'Min ${request.minDataGb!.toStringAsFixed(0)} GB',
                    color: AppColors.primary,
                  ),
                if (request.minMinutes != null)
                  _SummaryChip(
                    icon: Icons.phone_outlined,
                    label: 'Min ${request.minMinutes} DK',
                    color: AppColors.primary,
                  ),
                if (request.minSms != null)
                  _SummaryChip(
                    icon: Icons.sms_outlined,
                    label: 'Min ${request.minSms} SMS',
                    color: AppColors.primary,
                  ),
              ],
            ],
          ),
          if (advantageousCount > 0) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppRadius.circle),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    size: 14,
                    color: AppColors.success,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '$advantageousCount / $totalCount tarife sana kâr ettiriyor!',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.success,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// [_SummaryChip] — Özet banner içindeki tek bir bilgi satırını
/// (ikon + metin) göstergesi olarak sunan yardımcı widget.
class _SummaryChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _SummaryChip({
    required this.icon,
    required this.label,
    this.color = AppColors.textSecondary,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: color,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

// ─── Avantajlı Tarife Kartı (Yeşil vurgulu) ───────────────────────────────────

/// [_AdvantageousCard] — Cayma bedeli dahil geçiş yapmanın karlı olduğu
/// tarifeyi yeşil gradyan ve tasarruf banner'ıyla vurgulayan kart.
class _AdvantageousCard extends StatelessWidget {
  final RecommendationResult result;

  const _AdvantageousCard({required this.result});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        gradient: const LinearGradient(
          colors: [Color(0xFFE8F5E9), Color(0xFFF1F8E9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: AppColors.success, width: 2),
        boxShadow: [
          BoxShadow(
            color: AppColors.success.withValues(alpha: 0.15),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Başlık badge
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.success,
                    borderRadius: BorderRadius.circular(AppRadius.circle),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.star, size: 12, color: Colors.white),
                      SizedBox(width: 4),
                      Text(
                        'Senin İçin En Karlısı',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                _OperatorBadge(name: result.operatorName),
              ],
            ),
            const SizedBox(height: AppSpacing.md),

            // Tarife adı ve fiyat
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    result.name,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1B5E20),
                        ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '₺${result.monthlyPrice.toStringAsFixed(0)}',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            color: AppColors.success,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const Text(
                      '/ay',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF388E3C),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),

            // Özellikler
            _FeatureRow(
              isUnlimitedData: result.isUnlimitedData,
              dataGb: result.dataGb,
              minutes: result.minutes,
              sms: result.sms,
            ),
            const SizedBox(height: AppSpacing.md),

            // Tasarruf banner
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(
                  color: AppColors.success.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.savings_outlined,
                    color: AppColors.success,
                    size: 20,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        style: const TextStyle(
                          color: Color(0xFF1B5E20),
                          fontSize: 13,
                        ),
                        children: [
                          const TextSpan(text: 'Geçiş yapsan '),
                          TextSpan(
                            text:
                                '₺${result.savingsVsCurrent.toStringAsFixed(0)}',
                            style: const TextStyle(
                              color: AppColors.success,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const TextSpan(
                            text: ' tasarruf edersin\n(cayma bedeli dahil)',
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (result.totalCostWithCancellation > 0) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Toplam maliyet (cayma dahil): ₺${result.totalCostWithCancellation.toStringAsFixed(0)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF388E3C),
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ─── Standart Tarife Kartı ────────────────────────────────────────────────────

/// [_StandardCard] — Şu an geçiş yapmanın avantajlı olmadığı tarifeleri
/// nötr tonlarda gösteren standart kart. Cayma bedeli uyarısı içerir.
class _StandardCard extends StatelessWidget {
  final RecommendationResult result;

  const _StandardCard({required this.result});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: colorScheme.outline.withValues(alpha: 0.4)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    result.name,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                  ),
                ),
                _OperatorBadge(name: result.operatorName),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '₺${result.monthlyPrice.toStringAsFixed(0)}',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                Text(
                  ' /ay',
                  style: TextStyle(
                    fontSize: 13,
                    color: colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            _FeatureRow(
              isUnlimitedData: result.isUnlimitedData,
              dataGb: result.dataGb,
              minutes: result.minutes,
              sms: result.sms,
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 14,
                  color: colorScheme.onSurface.withValues(alpha: 0.5),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Cayma bedeli göz önüne alındığında şu an geçiş yapmak avantajlı değil.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Paylaşılan Alt Bileşenler ────────────────────────────────────────────────

/// [_FeatureRow] — Internet (GB), dakika ve SMS değerlerini
/// yan yana etiket olarak gösteren satır widget'ı.
class _FeatureRow extends StatelessWidget {
  final bool isUnlimitedData;
  final double dataGb;
  final int minutes;
  final int sms;

  const _FeatureRow({
    required this.isUnlimitedData,
    required this.dataGb,
    required this.minutes,
    required this.sms,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: [
        _FeatureTag(
          icon: Icons.wifi,
          label: formatPlanDataBadge(
            isUnlimitedData: isUnlimitedData,
            dataGb: dataGb,
          ),
        ),
        _FeatureTag(
          icon: Icons.phone,
          label: formatPlanMinutesBadge(minutes),
        ),
        _FeatureTag(
          icon: Icons.sms_outlined,
          label: formatPlanSmsBadge(sms),
        ),
      ],
    );
  }
}

/// [_FeatureTag] — Tek bir özelliği (GB, dakika, SMS) ikon + metin
/// şeklinde gösteren küçük etiket widget'ı.
class _FeatureTag extends StatelessWidget {
  final IconData icon;
  final String label;

  const _FeatureTag({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.primary),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// [_OperatorBadge] — Operatör adını marka renginde rozet şeklinde
/// gösteren widget. Turkcell sarı, Vodafone kırmızı, Türk Telekom mavi.
class _OperatorBadge extends StatelessWidget {
  final String name;

  const _OperatorBadge({required this.name});

  Color _colorForOperator(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('turkcell')) return const Color(0xFFFFCC00);
    if (lower.contains('vodafone')) return const Color(0xFFE60000);
    if (lower.contains('türk telekom') || lower.contains('turk telekom')) {
      return const Color(0xFF003087);
    }
    return AppColors.primary;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: _colorForOperator(name).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.circle),
        border: Border.all(
          color: _colorForOperator(name).withValues(alpha: 0.4),
        ),
      ),
      child: Text(
        name,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: _colorForOperator(name) == const Color(0xFFFFCC00)
              ? const Color(0xFF7A5F00)
              : _colorForOperator(name),
        ),
      ),
    );
  }
}

// ─── Boş / Hata Durumları ─────────────────────────────────────────────────────

/// [_EmptyState] — Kriterlere uyan tarife bulunamadığında
/// tam ekran boş durum mesajı gösteren widget.
class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.xl),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.search_off_outlined,
              size: 56,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Uygun tarife bulunamadı',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Girdiğin kriterlere uyan bir tarife bulunamadı. Bilgileri değiştirerek tekrar deneyebilirsin.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                ),
          ),
        ],
      ),
    );
  }
}

/// [_ErrorState] — API bağlantı hatası oluştuğunda hata mesajı ve
/// "Tekrar Dene" butonu gösteren tam ekran hata widget'ı.
class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.xl),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.cloud_off_outlined,
              size: 56,
              color: AppColors.error,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Bağlantı Hatası',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Tekrar Dene'),
          ),
        ],
      ),
    );
  }
}
