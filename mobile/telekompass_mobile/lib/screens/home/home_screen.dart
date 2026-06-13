// ─────────────────────────────────────────────────────────────────────────────
// home_screen.dart
// Uygulamannın ana dashboard ekranı. Servis çağrılarıyla haberler ve tarifeler
// çekilir; öne çıkan planlar, son haberler, operatip kartları ve hızlı erişim
// kartları liste halinde gösterilir. Alt sekmelere yönlendirme [onNavigateToTab]
// callback'ıyla [MainNavigationScreen]'e devredilir.
// ─────────────────────────────────────────────────────────────────────────────
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/index.dart';
import '../../providers/index.dart';
import '../../theme/index.dart';
import '../../widgets/index.dart';

/// [HomeScreen] — Uygulamannın ana ekranı.
/// [onNavigateToTab]: alt sekmeye geçiş için [MainNavigationScreen]'den alınan callback.
class HomeScreen extends ConsumerStatefulWidget {
  final ValueChanged<int> onNavigateToTab;

  const HomeScreen({super.key, required this.onNavigateToTab});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

/// [_HomeScreenState] — HomeScreen'in state sınıfı.
/// [_hasLoaded]: ilk yükleme tamamlandığında true olur; iskelton loader'dan çıkış için kullanılır.
class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _hasLoaded = false;

  @override
  void initState() {
    super.initState();
    // Widget ağacı oluştuktan hemen sonra, mevcut frame bitmeden önce
    // (_loadDashboard) mikrogörev olarak çalıştırılır; setState güvenlidır.
    Future.microtask(_loadDashboard);
  }

  Future<void> _loadDashboard() async {
    final planService = ref.read(planServiceProvider);
    final newsService = ref.read(newsServiceProvider);

    // Önce hafif haber isteği; ardından yüzlerce tarifeyi sayfalayan ağır istekler.
    // Aynı anda çok sayıda GET açılmasını ve haber zaman aşımını azaltır.
    await newsService.fetchNews();
    await planService.fetchOperators();
    await planService.fetchAllPlans();

    if (!mounted) {
      return;
    }

    setState(() {
      _hasLoaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final authService = ref.watch(authServiceProvider);
    final planService = ref.watch(planServiceProvider);
    final newsService = ref.watch(newsServiceProvider);

    final featuredPlans = _getFeaturedPlans(planService.plans);
    final latestNews = _getLatestNews(newsService.news);
    final hasContent = planService.operators.isNotEmpty ||
        featuredPlans.isNotEmpty ||
        latestNews.isNotEmpty;
    final isInitialLoading =
        !_hasLoaded && !hasContent && (planService.isLoading || newsService.isLoading);
    final errorMessages = [
      planService.errorMessage,
      newsService.errorMessage,
    ].whereType<String>().toList();

    if (isInitialLoading) {
      return const SafeArea(
        child: AppLoader(message: 'Ana sayfa hazırlanıyor...'),
      );
    }

    if (!hasContent && errorMessages.isNotEmpty) {
      return SafeArea(
        child: AppErrorWidget(
          title: 'Veriler alınamadı',
          message: errorMessages.join('\n'),
          onRetry: _loadDashboard,
        ),
      );
    }

    final displayName = _displayName(authService.currentUser);

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _loadDashboard,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.xxl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Merhaba, $displayName',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Bugün sana en uygun tarifeleri ve kampanyaları hızlıca gösterelim.',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: _loadDashboard,
                          tooltip: 'Yenile',
                          icon: const Icon(Icons.refresh),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _HeroBanner(
                      totalPlans: planService.plans.length,
                      onSeePlans: () => widget.onNavigateToTab(1),
                      onSeeNews: () => widget.onNavigateToTab(2),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final itemWidth = constraints.maxWidth > 700
                            ? (constraints.maxWidth - (AppSpacing.md * 2)) / 3
                            : (constraints.maxWidth - AppSpacing.md) / 2;

                        return Wrap(
                          spacing: AppSpacing.md,
                          runSpacing: AppSpacing.md,
                          children: [
                            SizedBox(
                              width: itemWidth,
                              child: _StatCard(
                                icon: Icons.receipt_long,
                                label: 'Toplam plan',
                                value: '${planService.plans.length}',
                              ),
                            ),
                            SizedBox(
                              width: itemWidth,
                              child: _StatCard(
                                icon: Icons.cell_tower,
                                label: 'Operatör',
                                value: '${planService.operators.length}',
                              ),
                            ),
                            SizedBox(
                              width: itemWidth,
                              child: _StatCard(
                                icon: Icons.campaign,
                                label: 'Yeni kampanya',
                                value: '${latestNews.length}',
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    if (errorMessages.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.lg),
                      _InlineMessage(message: errorMessages.first),
                    ],
                    const SizedBox(height: AppSpacing.xl),
                    _SectionHeader(
                      title: 'Hızlı erişim',
                      actionLabel: 'Planları aç',
                      onAction: () => widget.onNavigateToTab(1),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide = constraints.maxWidth > 700;

                        return Wrap(
                          spacing: AppSpacing.md,
                          runSpacing: AppSpacing.md,
                          children: [
                            SizedBox(
                              width: isWide
                                  ? (constraints.maxWidth - (AppSpacing.md * 2)) / 3
                                  : constraints.maxWidth,
                              child: _QuickActionCard(
                                icon: Icons.search,
                                title: 'Planları incele',
                                description:
                                    'Fiyat, internet ve operatöre göre filtrele.',
                                onTap: () => widget.onNavigateToTab(1),
                              ),
                            ),
                            SizedBox(
                              width: isWide
                                  ? (constraints.maxWidth - (AppSpacing.md * 2)) / 3
                                  : constraints.maxWidth,
                              child: _QuickActionCard(
                                icon: Icons.local_offer_outlined,
                                title: 'Kampanyalara bak',
                                description: 'Güncel haber ve fırsatları takip et.',
                                onTap: () => widget.onNavigateToTab(2),
                              ),
                            ),
                            SizedBox(
                              width: isWide
                                  ? (constraints.maxWidth - (AppSpacing.md * 2)) / 3
                                  : constraints.maxWidth,
                              child: _QuickActionCard(
                                icon: Icons.auto_awesome_outlined,
                                title: 'Tarife Öneri Al',
                                description:
                                    'Cayma bedeli dahil en karlı tarifeyi bul.',
                                onTap: () => widget.onNavigateToTab(3),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    _SectionHeader(
                      title: 'Operatörler',
                      actionLabel: planService.operators.isNotEmpty ? 'Planlar' : null,
                      onAction: planService.operators.isNotEmpty
                          ? () => widget.onNavigateToTab(1)
                          : null,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (planService.operators.isEmpty)
                      const _EmptySectionMessage(
                        message: 'Operatör bilgileri geldiğinde burada listelenecek.',
                      )
                    else
                      SizedBox(
                        height: 168,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: planService.operators.length,
                          separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
                          itemBuilder: (context, index) {
                            final operator = planService.operators[index];
                            return SizedBox(
                              width: 180,
                              child: OperatorCard(
                                name: operator.name,
                                logoUrl: operator.logoUrl,
                                onTap: () => widget.onNavigateToTab(1),
                              ),
                            );
                          },
                        ),
                      ),
                    const SizedBox(height: AppSpacing.xl),
                    _SectionHeader(
                      title: 'Öne çıkan planlar',
                      actionLabel: 'Tümünü gör',
                      onAction: () => widget.onNavigateToTab(1),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (featuredPlans.isEmpty)
                      const _EmptySectionMessage(
                        message: 'Planlar yüklendiğinde burada en uygun seçenekler görünecek.',
                      )
                    else
                      Column(
                        children: [
                          for (final plan in featuredPlans) ...[
                            PlanCard(
                              planName: plan.name,
                              price: plan.totalCost,
                              dataGb: plan.dataGb,
                              minutes: plan.minutes,
                              sms: plan.sms,
                              isUnlimitedData: plan.isUnlimitedData,
                              operatorName: plan.operatorName,
                              onTap: () => widget.onNavigateToTab(1),
                            ),
                            const SizedBox(height: AppSpacing.md),
                          ],
                        ],
                      ),
                    const SizedBox(height: AppSpacing.lg),
                    _SectionHeader(
                      title: 'Son haberler',
                      actionLabel: 'Haberler',
                      onAction: () => widget.onNavigateToTab(2),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (latestNews.isEmpty)
                      const _EmptySectionMessage(
                        message: 'Kampanya ve haberler geldiğinde burada özetlenecek.',
                      )
                    else
                      Column(
                        children: [
                          for (final item in latestNews)
                            NewsCard(
                              title: item.title,
                              description: item.body,
                              operatorName: item.operatorName,
                              createdAt: item.publishedAt,
                              onTap: () => widget.onNavigateToTab(2),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Öne çıkan planları en düşük fiyata göre sıralayarak ilk 3'ü döndürür.
  List<Plan> _getFeaturedPlans(List<Plan> plans) {
    final sorted = [...plans]
      ..sort((a, b) => a.totalCost.compareTo(b.totalCost));
    return sorted.take(3).toList();
  }

  /// Son haberleri en yeni tarihe göre sıralayarak ilk 3'ü döndürür.
  List<News> _getLatestNews(List<News> news) {
    final sorted = [...news]
      ..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    return sorted.take(3).toList();
  }

  /// Ekranda gösterilecek kullanıcı adını belirler.
  /// Öncelik sırası: tam ad → e-posta öneki → “Telekompass”.
  String _displayName(User? user) {
    if (user == null) {
      return 'Telekompass';
    }

    if (user.name.trim().isNotEmpty) {
      return user.name.trim();
    }

    return user.email.split('@').first;
  }
}

/// [_HeroBanner] — Ana ekrandaki büyük tanıtım banner'ı.
/// Toplam plan sayısını gösterir; Planlar ve Haberler sekmelerine
/// kısa yol butonları içerir.
class _HeroBanner extends StatelessWidget {
  final int totalPlans;
  final VoidCallback onSeePlans;
  final VoidCallback onSeeNews;

  const _HeroBanner({
    required this.totalPlans,
    required this.onSeePlans,
    required this.onSeeNews,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.secondary, AppColors.primary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(AppRadius.circle),
            ),
            child: const Text(
              'Telekompass öneriyor',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            '$totalPlans plan arasından sana en uygun seçeneği daha hızlı bul.',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Planları karşılaştır, kampanyaları takip et ve tek akış içinde karar ver.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.88),
                ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            children: [
              FilledButton.icon(
                onPressed: onSeePlans,
                icon: const Icon(Icons.receipt_long),
                label: const Text('Planları gör'),
              ),
              OutlinedButton.icon(
                onPressed: onSeeNews,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white),
                ),
                icon: const Icon(Icons.campaign),
                label: const Text('Haberler'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// [_StatCard] — Toplam plan sayısı, operatip sayısı veya kampanya
/// sayısı gibi tek bir istatistik değerini ikon + sayı + etiket şeklinde gösteren kart.
class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: colorScheme.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(icon, color: colorScheme.primary),
            ),
            const SizedBox(width: AppSpacing.md),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                Text(label, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// [_QuickActionCard] — Hızlı erişim kartı; ikon + başlık + açıklama ve
/// aşağı yayılım ok ikonu ile ilgili sekmeye yönlendirir.
class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      onTap: onTap,
      child: Ink(
        decoration: BoxDecoration(
          color: colorScheme.surface,
          border: Border.all(color: colorScheme.outline),
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(icon, color: colorScheme.primary),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      description,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurface.withValues(alpha: 0.72),
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(
                Icons.chevron_right,
                color: colorScheme.onSurface.withValues(alpha: 0.55),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// [_SectionHeader] — Bölüm başlığı ve isteğe bağlı "Tümünü gör" gibi
/// aksiyon butonu içeren satır.
class _SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _SectionHeader({
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}

/// [_InlineMessage] — Sayfanın içinde (tam ekran hata widget'ı yerine)
/// sarı tonunda uyarı / bilgi mesajı gösteren satır widget'ı.
/// Veriler kısmen yüklendiğinde hata iletisini burada göstermek tercih edilir.
class _InlineMessage extends StatelessWidget {
  final String message;

  const _InlineMessage({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: AppColors.warning),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(message, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

/// [_EmptySectionMessage] — Bir bölümdeki içerik henüz gelmediğinde
/// gri arka planlı yer tutucu metin gösteren widget.
class _EmptySectionMessage extends StatelessWidget {
  final String message;

  const _EmptySectionMessage({required this.message});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Text(
        message,
        style: Theme.of(context)
            .textTheme
            .bodyMedium
            ?.copyWith(color: colorScheme.onSurface.withValues(alpha: 0.6)),
      ),
    );
  }
}
