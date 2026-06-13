// ─────────────────────────────────────────────────────────────────────────────
// news_screen.dart
// Telekom haberlerini listeleyen ana haber ekranı.
// Operator ve kategori filtresi, arama kutusu, sonsuz kaydırma (infinite scroll),
// manset + ızgara (grid) düzenı, detay bottom sheet ve görsel önbellek yönetimi.
// ─────────────────────────────────────────────────────────────────────────────
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shimmer/shimmer.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../cache/news_image_cache.dart';
import '../../models/index.dart';
import '../../providers/index.dart';
import '../../services/news_service.dart';
import '../../theme/index.dart';
import '../../utils/index.dart';
import '../../widgets/index.dart';

/// Haber kartı görselleri: `maxNrOfCacheObjects: 1000`, `stalePeriod: 7 gün`.
/// Android/iOS’te `HttpFileService` bağlantı zaman aşımı `lib/cache/news_image_cache_io.dart` içindedir.
final CacheManager customCacheManager = newsImageCacheManager;

/// Ağdan `imageUrl` ([CachedNetworkImage] + [customCacheManager]);
/// boş / geçersiz URL veya yükleme hatası → yerel fallback PNG.
class _NewsImage extends StatelessWidget {
  final News news;
  final double height;
  final BorderRadius borderRadius;

  const _NewsImage({
    required this.news,
    this.height = 180,
    this.borderRadius = const BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
  });

  static String? _resolvedRemoteUrl(String? raw) =>
      FallbackImageHelper.resolvedRemoteUrl(raw);

  static String _getFallbackImagePath(News news) {
    final title = news.title.trim();
    final seed = title.isNotEmpty ? title : news.id;
    return FallbackImageHelper.forNews(
      operatorName: news.operatorName,
      category: news.category,
      seed: seed,
    );
  }

  Widget _fallbackImage(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Image.asset(
      _getFallbackImagePath(news),
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          height: height,
          width: double.infinity,
          color: colorScheme.surfaceContainerHighest,
          alignment: Alignment.center,
          child: Icon(
            Icons.image_not_supported_outlined,
            size: 40,
            color: colorScheme.onSurface.withValues(alpha: 0.35),
          ),
        );
      },
    );
  }

  Widget _loadingPlaceholder(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Shimmer.fromColors(
      baseColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
      highlightColor: colorScheme.surfaceContainerHigh.withValues(alpha: 0.92),
      period: const Duration(milliseconds: 1100),
      child: Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest,
          borderRadius: borderRadius,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = _resolvedRemoteUrl(news.imageUrl);
    if (url == null) {
      return ClipRRect(
        borderRadius: borderRadius,
        child: _fallbackImage(context),
      );
    }

    return ClipRRect(
      borderRadius: borderRadius,
      child: CachedNetworkImage(
        imageUrl: url,
        cacheManager: customCacheManager,
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        fadeInDuration: const Duration(milliseconds: 220),
        fadeOutDuration: Duration.zero,
        progressIndicatorBuilder: (context, _, downloadProgress) {
          if (downloadProgress.progress != null &&
              downloadProgress.progress! >= 1.0) {
            return const SizedBox.shrink();
          }
          return _loadingPlaceholder(context);
        },
        errorWidget: (context, _, __) => _fallbackImage(context),
      ),
    );
  }
}

/// Özetin OpenAI ile mi yoksa orijinal dil / kural tabanlı mı üretildiğini gösterir.
class _OzetKaynakChip extends StatelessWidget {
  final bool ozetAi;

  const _OzetKaynakChip({required this.ozetAi});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final label = ozetAi ? 'Yapay zeka özeti' : 'Orijinal dilde özet';
    final icon = ozetAi ? Icons.auto_awesome : Icons.article_outlined;

    return Material(
      color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: colorScheme.primary.withValues(alpha: 0.9)),
            const SizedBox(width: 5),
            Text(
              label,
              style: textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurface.withValues(alpha: 0.75),
                fontWeight: FontWeight.w600,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Sunucudan meta gelmezse kategori chip'leri yine çalışsın (backend ile aynı kanonik liste).
const List<String> _kFallbackNewsCategories = kCanonicalNewsCategories;

const List<String> _kFallbackNewsOperators = kCanonicalNewsOperators;

/// Haber listesi geldikten sonra (`ready`) meta API’lerini yükler; ilk GET ile çakışmayı önler.
class _NewsMetaFilterSection extends ConsumerWidget {
  final bool ready;
  final String? selectedOperator;
  final String? selectedKategori;
  final ValueChanged<String?> onOperatorSelected;
  final ValueChanged<String?> onKategoriSelected;

  const _NewsMetaFilterSection({
    required this.ready,
    required this.selectedOperator,
    required this.selectedKategori,
    required this.onOperatorSelected,
    required this.onKategoriSelected,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final sectionTitleStyle = theme.textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w700,
      color: colorScheme.onSurface.withValues(alpha: 0.9),
    );
    final sectionHintStyle = theme.textTheme.bodySmall?.copyWith(
      color: colorScheme.onSurface.withValues(alpha: 0.5),
    );

    if (!ready) {
      return const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(height: 48),
          SizedBox(height: 8),
          SizedBox(height: 44),
        ],
      );
    }

    final metaAsync = ref.watch(newsFilterMetaProvider);

    Widget buildFilterColumn({
      required List<String> operators,
      required List<String> categories,
    }) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Operatör bölümü ─────────────────────────────────────────
            Row(
              children: [
                Icon(
                  Icons.sim_card_outlined,
                  size: 20,
                  color: colorScheme.primary.withValues(alpha: 0.95),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text('Operatör', style: sectionTitleStyle),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Haberi kaynağa göre süz',
                    style: sectionHintStyle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            _OperatorFilterBar(
              operators: operators,
              selected: selectedOperator,
              onSelected: onOperatorSelected,
              listPadding: EdgeInsets.zero,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Divider(
                height: 1,
                thickness: 1,
                color: colorScheme.outline.withValues(alpha: 0.35),
              ),
            ),
            // ── Kategori bölümü ─────────────────────────────────────────
            Row(
              children: [
                Icon(
                  Icons.topic_outlined,
                  size: 20,
                  color: colorScheme.primary.withValues(alpha: 0.95),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text('Kategori', style: sectionTitleStyle),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Konuya göre süz',
                    style: sectionHintStyle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            _KategoriFilterBar(
              categories: categories,
              selected: selectedKategori,
              onSelected: onKategoriSelected,
              listPadding: EdgeInsets.zero,
            ),
          ],
        ),
      );
    }

    return metaAsync.when(
      data: (meta) => buildFilterColumn(
        operators: meta.operators.isEmpty
            ? _kFallbackNewsOperators
            : mergeNewsFilterOperators(meta.operators),
        categories: meta.categories.isEmpty
            ? _kFallbackNewsCategories
            : mergeNewsFilterCategories(meta.categories),
      ),
      loading: () => const Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.sm,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 48),
            SizedBox(height: 8),
            SizedBox(height: 44),
          ],
        ),
      ),
      error: (_, __) => buildFilterColumn(
        operators: _kFallbackNewsOperators,
        categories: _kFallbackNewsCategories,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Ana ekran
// ─────────────────────────────────────────────────────────────────────────────

/// [NewsScreen] — Telekom haberlerini listeleyen ana ekran.
/// [ConsumerStatefulWidget] tabanlı; [newsServiceProvider] ile servisi izler.
/// İlk yükleme (fetchNews) mikrogörev olarak tetiklenir, böylece
/// şeklin oluşması beklenmeden istek atılır.
class NewsScreen extends ConsumerStatefulWidget {
  const NewsScreen({super.key});

  @override
  ConsumerState<NewsScreen> createState() => _NewsScreenState();
}

/// [_NewsScreenState] — NewsScreen'in state sınıfı.
/// Arama sorgusu, scroll dinleyicisi ve ilk yükleme bayrağı burada tutulur.
class _NewsScreenState extends ConsumerState<NewsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  // true: ilk fetchNews tamamlandı; meta filtre istekleri başlayabilir.
  bool _hasLoaded = false;
  // Arama kutusu metin değeri (küçük harfle).
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    Future.microtask(_initialLoad);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Haber listesini API'den ilk kez çeken metot.
  /// Tamamlandığında [_hasLoaded]'ı true yapar.
  Future<void> _initialLoad() async {
    await ref.read(newsServiceProvider).fetchNews();
    if (mounted) setState(() => _hasLoaded = true);
  }

  /// Scroll dinleyicisi; listenin sonuna 300px kaldığında
  /// [loadMore()] çağrılarak sonraki sayfa yüklenir.
  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final maxExtent = _scrollController.position.maxScrollExtent;
    final current = _scrollController.position.pixels;
    if (current >= maxExtent - 300) {
      ref.read(newsServiceProvider).loadMore();
    }
  }

  /// Yenile çekme (pull-to-refresh) gerçekleştiğinde:
  /// arama temizlenir, meta filtre cache'i geçersizleştirilir ve
  /// haberler yeniden çekilir.
  Future<void> _onRefresh() async {
    setState(() => _searchQuery = '');
    _searchController.clear();
    ref.invalidate(newsFilterMetaProvider);
    await ref.read(newsServiceProvider).refresh();
  }

  /// Seçilen operatör filtresini servise aktarır.
  void _onOperatorSelected(String? operator) {
    ref.read(newsServiceProvider).setOperator(operator);
  }

  /// Seçilen kategori filtresini servise aktarır.
  void _onKategoriSelected(String? kategori) {
    ref.read(newsServiceProvider).setKategori(kategori);
  }

  @override
  Widget build(BuildContext context) {
    final newsService = ref.watch(newsServiceProvider);

    final displayItems = newsService.search(_searchQuery)
      ..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));

    // _initialLoad bitene kadar tam ekran loader; haber geldikten sonra meta filtre istekleri başlar.
    final isInitialLoading = !_hasLoaded;

    if (isInitialLoading) {
      return const SafeArea(
        child: AppLoader(message: 'Haberler yükleniyor…'),
      );
    }

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _onRefresh,
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // ── Header ──────────────────────────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShaderMask(
                      shaderCallback: (bounds) => LinearGradient(
                        colors: [
                          Theme.of(context).colorScheme.primary,
                          Theme.of(context).colorScheme.onSurface,
                        ],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ).createShader(bounds),
                      blendMode: BlendMode.srcIn,
                      child: Text(
                        'Haberler ve duyurular',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Operatör ve telekom haberlerini tek ekranda takip edin.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface
                            .withValues(alpha: 0.55),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // ── Search ────────────────────────────────────────────
                    AppSearchField(
                      controller: _searchController,
                      hintText: 'Haber veya kampanya ara',
                      onChanged: (v) =>
                          setState(() => _searchQuery = v.trim().toLowerCase()),
                      onClear: () => setState(() => _searchQuery = ''),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ),
              ),
            ),

            // ── Operatör + kategori (ilk haber yüklendikten sonra — ayrı Consumer, istek çakışması yok)
            SliverToBoxAdapter(
              child: _NewsMetaFilterSection(
                ready: _hasLoaded,
                selectedOperator: newsService.selectedOperator,
                selectedKategori: newsService.selectedKategori,
                onOperatorSelected: _onOperatorSelected,
                onKategoriSelected: _onKategoriSelected,
              ),
            ),

            // ── Article count + error band ───────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      newsService.isLoading
                          ? 'Yükleniyor…'
                          : '${newsService.total} haber listeleniyor',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface
                            .withValues(alpha: 0.45),
                      ),
                    ),
                    if (newsService.errorMessage != null &&
                        newsService.news.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.error
                              .withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(
                            color: Theme.of(context).colorScheme.error
                                .withValues(alpha: 0.2),
                          ),
                        ),
                        child: Text(
                          newsService.errorMessage!,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // ── Error (empty list) ───────────────────────────────────────
            if (displayItems.isEmpty &&
                newsService.errorMessage != null &&
                !newsService.isLoading)
              SliverFillRemaining(
                child: AppErrorWidget(
                  title: 'Haber akışı yüklenemedi',
                  message: newsService.errorMessage!,
                  onRetry: _initialLoad,
                ),
              )

            // ── Empty state ──────────────────────────────────────────────
            else if (displayItems.isEmpty && !newsService.isLoading)
              SliverFillRemaining(
                child: AppEmptyState(
                  title: 'İçerik bulunamadı',
                  message: _searchQuery.isNotEmpty
                      ? 'Farklı bir arama terimi deneyin.'
                      : newsService.selectedKategori != null
                          ? '"${newsService.selectedKategori}" için henüz haber yok.'
                          : 'Seçili filtrelere uygun haber yok.',
                  icon: Icons.newspaper,
                  actionLabel: _searchQuery.isNotEmpty ? 'Aramayı temizle' : null,
                  onAction: _searchQuery.isNotEmpty
                      ? () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        }
                      : null,
                ),
              )

            // ── Manşet + dergi tarzı ızgara ───────────────────────────────
            else ...[
              if (displayItems.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      AppSpacing.sm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Manşet',
                          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: 0.55),
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                              ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _NewsItemEnterTransition(
                          staggerIndex: 0,
                          child: _HeroNewsCard(
                            news: displayItems.first,
                            onTap: () => _showDetail(displayItems.first),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (displayItems.length > 1)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.lg,
                  ),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 350,
                      mainAxisExtent: 280,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final item = displayItems[index + 1];
                        return _NewsItemEnterTransition(
                          staggerIndex: index + 1,
                          child: _GridNewsCard(
                            news: item,
                            onTap: () => _showDetail(item),
                          ),
                        );
                      },
                      childCount: displayItems.length - 1,
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.xl,
                  ),
                  child: _NewsFeedEndStatus(newsService: newsService),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showDetail(News item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _NewsDetailSheet(news: item),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Manşet + ızgara — ortak operatör vurgu rengi
// ─────────────────────────────────────────────────────────────────────────────

Color _newsOperatorAccent(String operatorName, ColorScheme colorScheme) {
  const accents = <String, Color>{
    'Turkcell': Color(0xFFFFCC00),
    'Vodafone': Color(0xFFE60000),
    'Türk Telekom': Color(0xFF005DAA),
    'Global Operatörler': Color(0xFF00695C),
    'Global': Color(0xFF00838F),
    '5G/Altyapı': Color(0xFF5E35B1),
  };
  return accents[operatorName] ?? colorScheme.primary;
}

String _formatNewsListDate(DateTime dt) {
  return '${dt.day.toString().padLeft(2, '0')}/'
      '${dt.month.toString().padLeft(2, '0')}/'
      '${dt.year}';
}

/// Hafif fade + alttan kayma; grid için kademeli gecikme (premium giriş).
class _NewsItemEnterTransition extends StatefulWidget {
  final Widget child;
  final int staggerIndex;

  const _NewsItemEnterTransition({
    required this.child,
    required this.staggerIndex,
  });

  @override
  State<_NewsItemEnterTransition> createState() =>
      _NewsItemEnterTransitionState();
}

class _NewsItemEnterTransitionState extends State<_NewsItemEnterTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _opacity = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.045),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    ));

    final ms = (42 * widget.staggerIndex).clamp(0, 320);
    Future<void>.delayed(Duration(milliseconds: ms), () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _slide,
        child: widget.child,
      ),
    );
  }
}

/// Listenin sonunda sonsuz kaydırma / tamamlandı durumu.
/// [_NewsFeedEndStatus] — Listenin sonunda görünür:
/// daha fazla haber yükleniyor ise [CircularProgressIndicator],
/// tüm haberler yüklendiyse “Tamümünde yüklendi” metni,
/// aksi halde boş satır.
class _NewsFeedEndStatus extends StatelessWidget {
  final NewsService newsService;

  const _NewsFeedEndStatus({required this.newsService});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    if (newsService.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (!newsService.hasNext) {
      return Center(
        child: Text(
          'Tüm haberler yüklendi',
          style: textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurface.withValues(alpha: 0.35),
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

/// Manşet — kart tavanı 320px; görsel 180px; altta başlık + kısa özet (max 2 satır).
/// [_HeroNewsCard] — En üst sırada tam genişlikte görünen manşet kartı.
/// Maksimum yükseklik 320px; görsel 180px, alt kısım başlık + özet.
/// Tiklendığında [onTap] ile detay bottom sheet açılır.
class _HeroNewsCard extends StatelessWidget {
  final News news;
  final VoidCallback onTap;

  const _HeroNewsCard({required this.news, required this.onTap});

  // Manşet kartının maksimum yüksekliği.
  static const double _kCardMaxHeight = 320;
  // Manşet görsel bölümünün yüksekliği.
  static const double _kImageHeight = 180;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final accent = _newsOperatorAccent(news.operatorName, colorScheme);
    final operatorLabel = _OperatorFilterBar._chipLabel(news.operatorName);
    final categoryLabel = _KategoriFilterBar._shortLabel(news.category);

    final shadowOpacity =
        theme.brightness == Brightness.dark ? 0.38 : 0.12;

    final cardRadius = BorderRadius.circular(AppRadius.lg);

    return SizedBox(
      height: _kCardMaxHeight,
      child: ConstrainedBox(
        constraints:
            const BoxConstraints(maxHeight: _kCardMaxHeight, maxWidth: double.infinity),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: cardRadius,
            boxShadow: [
              BoxShadow(
                color: colorScheme.shadow.withValues(alpha: shadowOpacity),
                blurRadius: 18,
                offset: const Offset(0, 6),
                spreadRadius: -2,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: cardRadius,
            child: Material(
              color: colorScheme.surface,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                borderRadius: cardRadius,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: _kImageHeight,
                      width: double.infinity,
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(AppRadius.lg),
                        ),
                        child: _NewsImage(
                          news: news,
                          height: _kImageHeight,
                          borderRadius: BorderRadius.zero,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: _HeroMetaChip(
                                    label: operatorLabel,
                                    foreground: accent,
                                    background:
                                        accent.withValues(alpha: 0.14),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: _HeroMetaChip(
                                    label: categoryLabel,
                                    foreground: colorScheme.onSurface
                                        .withValues(alpha: 0.85),
                                    background: colorScheme
                                        .surfaceContainerHighest
                                        .withValues(alpha: 0.65),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              news.title,
                              style: textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                height: 1.18,
                                fontSize: 18,
                                color: colorScheme.onSurface,
                                letterSpacing: -0.35,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: AppSpacing.xs + 2),
                            if (news.body.trim().isNotEmpty)
                              Expanded(
                                child: Align(
                                  alignment: Alignment.topLeft,
                                  child: Text(
                                    news.body,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurface
                                          .withValues(alpha: 0.64),
                                      height: 1.36,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                            else
                              Expanded(
                                child: Align(
                                  alignment: Alignment.topLeft,
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      _formatNewsListDate(news.publishedAt),
                                      style:
                                          textTheme.labelMedium?.copyWith(
                                        color: colorScheme.onSurface
                                            .withValues(alpha: 0.42),
                                        fontWeight: FontWeight.w500,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Manşet chip satırı — [Expanded] ile yatay taşma yok.
/// [_HeroMetaChip] — Manşet kartındaki operatip ve kategori chip'leri için
/// [Expanded] sarmalıyla yatay taşmayı önleyen etiket widget'ı.
class _HeroMetaChip extends StatelessWidget {
  final String label;
  final Color foreground;
  final Color background;

  const _HeroMetaChip({
    required this.label,
    required this.foreground,
    required this.background,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.labelMedium?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

/// Sabit 280×[~350] grid hücresi — görsel 140px, alt metin 140px bandı,
/// içte [Expanded]/[Spacer] yok (altta boşluk şişmesin).
/// [_GridNewsCard] — İzgara düzenınde gösterilen standart haber kartı.
/// Sabit 280px yükseklik: 140px görsel + 140px metin bandı.
class _GridNewsCard extends StatelessWidget {
  final News news;
  final VoidCallback onTap;

  const _GridNewsCard({required this.news, required this.onTap});

  // Izgara kartı toplam yüksekliği.
  static const double _kTileHeight = 280;
  // Izgara görsel yüksekliği.
  static const double _kImageHeight = 140;
  // Metin bandı yüksekliği (toplam - görsel).
  static const double _kTextBandHeight = _kTileHeight - _kImageHeight;

  static const double _corner = AppRadius.lg;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accent = _newsOperatorAccent(news.operatorName, colorScheme);
    final operatorLabel = _OperatorFilterBar._chipLabel(news.operatorName);
    final categoryLabel = _KategoriFilterBar._shortLabel(news.category);

    final cardRadius = BorderRadius.circular(_corner);
    final shadowOpacity =
        Theme.of(context).brightness == Brightness.dark ? 0.32 : 0.09;

    return SizedBox(
      height: _kTileHeight,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: cardRadius,
          boxShadow: [
            BoxShadow(
              color: colorScheme.shadow.withValues(alpha: shadowOpacity),
              blurRadius: 11,
              offset: const Offset(0, 4),
              spreadRadius: -1,
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: ClipRRect(
          borderRadius: cardRadius,
          child: Material(
            color: colorScheme.surfaceContainerLow,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              borderRadius: cardRadius,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: _kImageHeight,
                    width: double.infinity,
                    child: _NewsImage(
                      news: news,
                      height: _kImageHeight,
                      borderRadius: BorderRadius.zero,
                    ),
                  ),
                SizedBox(
                  height: _kTextBandHeight,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            _GridChipPill(
                              label: operatorLabel,
                              foreground: accent,
                              background: accent.withValues(alpha: 0.14),
                              textTheme: textTheme,
                            ),
                            _GridChipPill(
                              label: categoryLabel,
                              foreground: colorScheme.onSurface
                                  .withValues(alpha: 0.74),
                              background: colorScheme.surfaceContainerHighest
                                  .withValues(alpha: 0.62),
                              textTheme: textTheme,
                              dense: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          news.title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            height: 1.26,
                            color: colorScheme.onSurface,
                            letterSpacing: -0.22,
                          ),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// [_GridChipPill] — İzgara kartında operatör/kategori etiketlerini
/// kompakt hap biçiminde gösteren widget.
/// [dense] parametresi ile isteyen çıkışlı sıkıştırılabilir.
class _GridChipPill extends StatelessWidget {
  final String label;
  final Color foreground;
  final Color background;
  final TextTheme textTheme;
  final bool dense;

  const _GridChipPill({
    required this.label,
    required this.foreground,
    required this.background,
    required this.textTheme,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 7 : AppSpacing.sm,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        label,
        style: textTheme.labelSmall?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w700,
          fontSize: dense ? 10.5 : 11,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Operatör filtre çubuğu
// ─────────────────────────────────────────────────────────────────────────────

/// [_OperatorFilterBar] — Yatay kaydırılabilir operatör filtre çubuğu.
/// "Tümü" chip'i seçimi kaldırır; diğer chip'ler servise filtre aktarır.
class _OperatorFilterBar extends StatelessWidget {
  final List<String> operators;
  final String? selected;
  final ValueChanged<String?> onSelected;
  final EdgeInsetsGeometry listPadding;

  const _OperatorFilterBar({
    required this.operators,
    required this.selected,
    required this.onSelected,
    this.listPadding = const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
  });

  // Operatör marka renkleri haritası.
  static const _operatorColors = {
    'Turkcell': Color(0xFFFFCC00),
    'Vodafone': Color(0xFFE60000),
    'Türk Telekom': Color(0xFF005DAA),
    'Global Operatörler': Color(0xFF00695C),
    'Global': Color(0xFF00838F),
    '5G/Altyapı': Color(0xFF5E35B1),
  };

  /// Uzun etiketleri çubukta daha okunaklı göster (API değeri aynı kalır).
  static String _chipLabel(String operatorName) {
    final normalized = normalizeNewsOperatorName(operatorName);
    const shorts = <String, String>{
      'Global Operatörler': 'Global',
      '5G/Altyapı': '5G / Altyapı',
    };
    return shorts[normalized] ?? normalized;
  }

  @override
  Widget build(BuildContext context) {
    final allLabels = ['Tümü', ...operators];
    final colorScheme = Theme.of(context).colorScheme;

    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: listPadding,
        itemCount: allLabels.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, index) {
          final label = allLabels[index];
          final isAll = label == 'Tümü';
          final isActive = isAll ? selected == null : selected == label;
          final accent = isAll ? colorScheme.primary : (_operatorColors[label] ?? colorScheme.primary);

          return FilterChip(
            label: Text(isAll ? label : _chipLabel(label)),
            selected: isActive,
            onSelected: (_) => onSelected(isAll ? null : label),
            selectedColor: accent.withValues(alpha: 0.18),
            checkmarkColor: accent,
            labelStyle: TextStyle(
              color: isActive
                  ? accent
                  : colorScheme.onSurface.withValues(alpha: 0.6),
              fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
            ),
            side: BorderSide(
              color: isActive
                  ? accent
                  : colorScheme.outline.withValues(alpha: 0.5),
            ),
            backgroundColor: Colors.transparent,
            showCheckmark: false,
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Kategori filtre çubuğu
// ─────────────────────────────────────────────────────────────────────────────

/// [_KategoriFilterBar] — Kategori bazlı yatay filtre çubuğu.
/// Her kategori kendi ikonuyla gösterilir; "Tümü" filtreyi kaldırır.
class _KategoriFilterBar extends StatelessWidget {
  final List<String> categories;
  final String? selected;
  final ValueChanged<String?> onSelected;
  final EdgeInsetsGeometry listPadding;

  const _KategoriFilterBar({
    required this.categories,
    required this.selected,
    required this.onSelected,
    this.listPadding = const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
  });

  // Kategori → ikon haritası.
  static const _kategoriIcons = <String, IconData>{
    'Fiyat & Kampanya': Icons.local_offer_outlined,
    'Altyapı & 5G': Icons.cell_tower,
    'Global Operatörler': Icons.public,
    'Cihaz & Teknoloji': Icons.devices_outlined,
    'Regülasyon': Icons.policy_outlined,
    'Şirket Haberleri': Icons.business_outlined,
    'Genel': Icons.article_outlined,
  };

  // Uzun etiketleri daha kompakt göster — operatör satırıyla çakışmayan kısa isimler.
  static String _shortLabel(String label) {
    final normalized = normalizeNewsCategoryName(label);
    const shorts = <String, String>{
      'Fiyat & Kampanya': 'Kampanya',
      'Altyapı & 5G': 'Altyapı & 5G',
      'Global Operatörler': 'Uluslararası',
      'Cihaz & Teknoloji': 'Cihaz',
      'Regülasyon': 'Regülasyon',
      'Şirket Haberleri': 'Şirket',
    };
    return shorts[normalized] ?? normalized;
  }

  @override
  Widget build(BuildContext context) {
    final allLabels = ['Tümü', ...categories];
    final colorScheme = Theme.of(context).colorScheme;

    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: listPadding,
        itemCount: allLabels.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, index) {
          final label = allLabels[index];
          final isAll = label == 'Tümü';
          final isActive = isAll ? selected == null : selected == label;
          final icon = isAll ? Icons.apps : (_kategoriIcons[label] ?? Icons.label_outline);

          return FilterChip(
            avatar: Icon(
              icon,
              size: 14,
              color: isActive
                  ? colorScheme.primary
                  : colorScheme.onSurface.withValues(alpha: 0.5),
            ),
            label: Text(_shortLabel(label)),
            selected: isActive,
            onSelected: (_) => onSelected(isAll ? null : label),
            selectedColor: colorScheme.primary.withValues(alpha: 0.15),
            checkmarkColor: colorScheme.primary,
            labelStyle: TextStyle(
              fontSize: 12,
              color: isActive
                  ? colorScheme.primary
                  : colorScheme.onSurface.withValues(alpha: 0.6),
              fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
            ),
            side: BorderSide(
              color: isActive
                  ? colorScheme.primary
                  : colorScheme.outline.withValues(alpha: 0.45),
              width: isActive ? 1.5 : 1.0,
            ),
            backgroundColor: Colors.transparent,
            showCheckmark: false,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
            visualDensity: VisualDensity.compact,
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Detay bottom sheet
// ─────────────────────────────────────────────────────────────────────────────

/// [_NewsDetailSheet] — Seçilen haberin tüm detaylarını aşağıdan kayan
/// [DraggableScrollableSheet] ile gösteren bottom sheet.
/// Görsel, başlık, tarih, özet, kaynak çipi ve orijinal URL linki içerir.
class _NewsDetailSheet extends StatelessWidget {
  final News news;

  const _NewsDetailSheet({required this.news});

  // Operatör marka renkleri haritası.
  static const _operatorColors = {
    'Turkcell': Color(0xFFFFCC00),
    'Vodafone': Color(0xFFE60000),
    'Türk Telekom': Color(0xFF005DAA),
    'Global Operatörler': Color(0xFF00695C),
    'Global': Color(0xFF00838F),
    '5G/Altyapı': Color(0xFF5E35B1),
  };

  @override
  Widget build(BuildContext context) {
    final accent = _operatorColors[news.operatorName] ?? AppColors.primary;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final operatorChipLabel = _OperatorFilterBar._chipLabel(news.operatorName);

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return SafeArea(
          child: SingleChildScrollView(
            controller: scrollController,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _NewsImage(
                  news: news,
                  height: 220,
                  borderRadius: BorderRadius.zero,
                ),

                Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.lg + MediaQuery.of(context).viewInsets.bottom,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Operatör rozeti + EN badge ─────────────────────
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(AppRadius.xs),
                            ),
                            child: Text(
                              operatorChipLabel,
                              style: textTheme.labelMedium?.copyWith(
                                color: accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          // İngilizce kaynak → "EN" etiketi
                          if (news.isEnglish) ...[
                            const SizedBox(width: AppSpacing.xs),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm, vertical: 3),
                              decoration: BoxDecoration(
                                color: colorScheme.tertiary.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(AppRadius.xs),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.language,
                                      size: 12,
                                      color: colorScheme.tertiary),
                                  const SizedBox(width: 3),
                                  Text(
                                    'İngilizce',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: colorScheme.tertiary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _OzetKaynakChip(ozetAi: news.ozetAi),
                          Text(
                            news.category,
                            style: textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurface.withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // ── Başlık ────────────────────────────────────────
                      Text(
                        news.title,
                        style: textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // ── Tarih ─────────────────────────────────────────
                      Text(
                        _formatNewsListDate(news.publishedAt),
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.45),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // ── Divider ───────────────────────────────────────
                      Divider(
                        color: colorScheme.outline.withValues(alpha: 0.25),
                        height: 1,
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // ── Özet ──────────────────────────────────────────
                      Text(
                        news.body.trim().isEmpty
                            ? 'Bu haber için özet metni bulunmuyor.'
                            : news.body,
                        style: textTheme.bodyMedium?.copyWith(
                          height: 1.7,
                          color: colorScheme.onSurface.withValues(alpha: 0.85),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // ── "Read full article" butonu ─────────────────────
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: (news.url == null || news.url!.trim().isEmpty)
                              ? null
                              : () => _launchUrl(context, news.url),
                          icon: const Icon(Icons.open_in_new, size: 18),
                          label: const Text('Haberin tamamını oku'),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.md,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Haberin orijinal URL'ini platforma özgü tarayıcıda açar.
  /// URL boşsa veya hata olursa [SnackBar] ile bildirim gösterilir.
  Future<void> _launchUrl(BuildContext context, String? url) async {
    if (url == null || url.isEmpty) return;
    try {
      await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.platformDefault,
        webOnlyWindowName: '_blank',
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Bağlantı açılamadı: $e')),
        );
      }
    }
  }
}
