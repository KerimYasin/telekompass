// ─────────────────────────────────────────────────────────────────────────────
// plan_list_screen.dart
// Tüm operatör tarifelerini listeleyen, arama/filtre/sıralama işlemleri yapan
// ve en fazla 2 tarifeyi yan yana karşılaştırmak için seçme imkânı sunan ekran.
// Filtre: operatör, kategori (ana/özel tarife), şüpheli fiyat gizleme.
// Sıralama: fiyat (artan/azalan), GB, dakika, isim.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/plan_feature_groups.dart';
import '../../config/special_tariff_groups.dart';
import '../../config/turkcell_package_groups.dart';
import '../../models/index.dart';
import '../../providers/index.dart';
import '../../services/index.dart';
import '../../theme/index.dart';
import '../../utils/index.dart';
import '../../widgets/index.dart';
import 'plan_detail_sheet.dart';
import 'plan_compare_sheet.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Tarife Listesi Ekranı
// ─────────────────────────────────────────────────────────────────────────────

/// [PlanListScreen] — Tarife listesi ekranı.
/// [ConsumerStatefulWidget] tabanlı; plan servisini ve karşılaştırma state'ıni izler.
class PlanListScreen extends ConsumerStatefulWidget {
  const PlanListScreen({super.key});

  @override
  ConsumerState<PlanListScreen> createState() => _PlanListScreenState();
}

/// [_PlanListScreenState] — PlanListScreen'in state sınıfı.
/// Kategori sekmesi Riverpod'da; arama/operatör/sıralama planListFilterProvider'da.
class _PlanListScreenState extends ConsumerState<PlanListScreen> {
  final TextEditingController _searchController = TextEditingController();

  // İlk veri yüklendiğinde true olur; iskelet loader’dan çıkış için kullanılır.
  bool _hasLoaded = false;

  static const _categoryTabs = PlanTariffCategory.values;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadPlans);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }


  /// Operatörleri ve seçili kategoriye göre planları API'den çeker.
  Future<void> _loadPlans() async {
    final ps = ref.read(planServiceProvider);
    final category = ref.read(planTariffCategoryProvider);
    await ps.fetchOperators();
    await ps.fetchAllPlans(category: category.apiValue);
    if (mounted) setState(() => _hasLoaded = true);
  }

  Future<void> _onCategorySelected(PlanTariffCategory category) async {
    if (ref.read(planTariffCategoryProvider) == category) return;
    ref.read(planTariffCategoryProvider.notifier).state = category;
    // Tab değişince ilgili grup filtrelerini sıfırla
    ref.read(planFeatureGroupProvider.notifier).state = null;
    ref.read(specialTariffGroupProvider.notifier).state = null;
    if (category == PlanTariffCategory.special &&
        TurkcellPackageGroup.isHiddenOnSpecialTab(
          ref.read(turkcellPackageGroupProvider),
        )) {
      ref.read(turkcellPackageGroupProvider.notifier).state = null;
    }
    final ps = ref.read(planServiceProvider);
    await ps.fetchAllPlans(category: category.apiValue);
  }

  /// Liste yenilendiğinde aramayı temizler, filtreleri sıfırlar ve karşılaştırma
  /// seçimini iptal ederek planları yeniden yükler.
  Future<void> _onRefresh() async {
    _searchController.clear();
    ref.read(planListFilterProvider.notifier).reset();
    ref.read(planTariffCategoryProvider.notifier).state =
        PlanTariffCategory.main;
    ref.read(turkcellPackageGroupProvider.notifier).state = null;
    ref.read(planFeatureGroupProvider.notifier).state = null;
    ref.read(specialTariffGroupProvider.notifier).state = null;
    ref.read(planComparisonProvider.notifier).clear();
    await _loadPlans();
  }

  @override
  Widget build(BuildContext context) {
    final planService = ref.watch(planServiceProvider);
    final comparisonIds = ref.watch(planComparisonProvider);
    final favoriteIds = ref.watch(favoritesProvider);
    final activeCategory = ref.watch(planTariffCategoryProvider);
    final filters = ref.watch(planListFilterProvider);
    final filtered = ref.watch(displayedPlansProvider);
    final selectedOp = findOperatorById(
      planService.operators,
      filters.selectedOperatorId,
    );
    final showTurkcellGroups = isTurkcellOperator(selectedOp);
    final turkcellGroupId = ref.watch(turkcellPackageGroupProvider);
    final featureGroupId = ref.watch(planFeatureGroupProvider);
    final specialGroupId = ref.watch(specialTariffGroupProvider);
    final isSpecialTab = activeCategory == PlanTariffCategory.special;
    final isInitialLoading =
        !_hasLoaded && planService.plans.isEmpty && planService.isLoading;

    if (isInitialLoading) {
      return const SafeArea(
        child: AppLoader(message: 'Tarifeler yükleniyor...'),
      );
    }

    if (planService.plans.isEmpty &&
        planService.errorMessage != null &&
        !planService.isLoading) {
      return SafeArea(
        child: AppErrorWidget(
          title: 'Tarifeler alınamadı',
          message: planService.errorMessage!,
          onRetry: _loadPlans,
        ),
      );
    }

    return SafeArea(
      child: Stack(
        children: [
          RefreshIndicator(
            onRefresh: _onRefresh,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                // ── Başlık + Arama ───────────────────────────────────────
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
                        Text(
                          'Tarifeler',
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Operatörlerin güncel tarifelerini karşılaştır, en iyisini seç.',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        AppSearchField(
                          controller: _searchController,
                          hintText: 'Tarife veya operatör ara',
                          onChanged: (v) => ref
                              .read(planListFilterProvider.notifier)
                              .setSearchQuery(v),
                          onClear: () {
                            ref
                                .read(planListFilterProvider.notifier)
                                .clearSearch();
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _CategoryTabBar(
                          categories: _categoryTabs,
                          selected: activeCategory,
                          onSelected: _onCategorySelected,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                    ),
                  ),
                ),

                // ── Operatör chip bar ────────────────────────────────────
                SliverToBoxAdapter(
                  child: _OperatorChipBar(
                    operators: planService.operators,
                    selectedId: filters.selectedOperatorId,
                    onSelected: (id) {
                      ref
                          .read(planListFilterProvider.notifier)
                          .setOperator(id);
                      final op = findOperatorById(planService.operators, id);
                      if (isTurkcellOperator(op)) {
                        ref.read(planFeatureGroupProvider.notifier).state =
                            null;
                      } else {
                        ref.read(turkcellPackageGroupProvider.notifier).state =
                            null;
                      }
                    },
                  ),
                ),

                if (showTurkcellGroups)
                  SliverToBoxAdapter(
                    child: _TurkcellPackageGroupBar(
                      isSpecialTab: isSpecialTab,
                      selectedGroupId: turkcellGroupId,
                      onSelected: (groupId) {
                        ref.read(turkcellPackageGroupProvider.notifier).state =
                            groupId;
                      },
                    ),
                  ),

                if (!showTurkcellGroups && !isSpecialTab)
                  SliverToBoxAdapter(
                    child: _PlanFeatureGroupBar(
                      selectedGroupId: featureGroupId,
                      onSelected: (groupId) {
                        ref.read(planFeatureGroupProvider.notifier).state =
                            groupId;
                      },
                    ),
                  ),

                if (!showTurkcellGroups && isSpecialTab)
                  SliverToBoxAdapter(
                    child: _SpecialTariffGroupBar(
                      selectedGroupId: specialGroupId,
                      onSelected: (groupId) {
                        ref.read(specialTariffGroupProvider.notifier).state =
                            groupId;
                      },
                    ),
                  ),

                // ── Sıralama + sonuç sayısı ──────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.lg,
                      AppSpacing.sm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              ...PlanListSortOption.values.map((opt) {
                                return Padding(
                                  padding: const EdgeInsets.only(
                                      right: AppSpacing.sm),
                                  child: ChoiceChip(
                                    label: Text(opt.label),
                                    selected: filters.sort == opt,
                                    onSelected: (_) => ref
                                        .read(planListFilterProvider.notifier)
                                        .setSort(opt),
                                  ),
                                );
                              }),
                              FilterChip(
                                avatar: Icon(
                                  Icons.warning_amber_rounded,
                                  size: 14,
                                  color: filters.hideAnomalies
                                      ? AppColors.warning
                                      : AppColors.textSecondary,
                                ),
                                label: const Text('Hatalı fiyatları gizle'),
                                selected: filters.hideAnomalies,
                                onSelected: (v) => ref
                                    .read(planListFilterProvider.notifier)
                                    .setHideAnomalies(v),
                                selectedColor:
                                    AppColors.warning.withValues(alpha: 0.15),
                                checkmarkColor: AppColors.warning,
                                labelStyle: TextStyle(
                                  color: filters.hideAnomalies
                                      ? AppColors.warning
                                      : AppColors.textSecondary,
                                  fontWeight: filters.hideAnomalies
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                                side: BorderSide(
                                  color: filters.hideAnomalies
                                      ? AppColors.warning
                                      : AppColors.border,
                                ),
                                backgroundColor: Colors.transparent,
                                showCheckmark: false,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                planService.isLoading
                                    ? 'Yükleniyor...'
                                    : '${filtered.length} tarife',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            if (_hasActiveFilters(
                              filters,
                              activeCategory,
                              turkcellGroupId,
                              featureGroupId,
                              specialGroupId,
                            ))
                              TextButton(
                                onPressed: () => _clearFilters(activeCategory),
                                child: const Text('Filtreleri temizle'),
                              ),
                            if (comparisonIds.isNotEmpty)
                              TextButton(
                                onPressed: () => ref
                                    .read(planComparisonProvider.notifier)
                                    .clear(),
                                child: const Text('Seçimi sıfırla'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Plan listesi ─────────────────────────────────────────
                if (filtered.isEmpty && !planService.isLoading)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: AppEmptyState(
                      title: 'Eşleşen tarife yok',
                      message: _emptyStateMessage(
                        activeCategory: activeCategory,
                        turkcellGroupId: turkcellGroupId,
                        featureGroupId: featureGroupId,
                        specialGroupId: specialGroupId,
                        operatorSelected: selectedOp != null,
                      ),
                      icon: Icons.search_off,
                      actionLabel: _hasActiveFilters(
                        filters,
                        activeCategory,
                        turkcellGroupId,
                        featureGroupId,
                        specialGroupId,
                      )
                          ? 'Filtreleri temizle'
                          : null,
                      onAction: _hasActiveFilters(
                        filters,
                        activeCategory,
                        turkcellGroupId,
                        featureGroupId,
                        specialGroupId,
                      )
                          ? () => _clearFilters(activeCategory)
                          : null,
                    ),
                  )
                else
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      // Extra bottom padding for the comparison FAB
                      comparisonIds.length == 2
                          ? AppSpacing.xxl + 56
                          : AppSpacing.xxl,
                    ),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final plan = filtered[index];
                          final isSelected = comparisonIds.contains(plan.id);
                          final isFavorite = favoriteIds.contains(plan.id);
                          return _PlanListTile(
                            plan: plan,
                            isSelectedForComparison: isSelected,
                            isFavorite: isFavorite,
                            onTap: () => _showDetail(plan),
                            onCompareToggle: () => ref
                                .read(planComparisonProvider.notifier)
                                .toggle(plan.id),
                            onFavoriteToggle: () => ref
                                .read(favoritesProvider.notifier)
                                .toggle(plan.id),
                            canAddToComparison:
                                comparisonIds.length < 2 || isSelected,
                          );
                        },
                        childCount: filtered.length,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // ── Karşılaştır FAB ──────────────────────────────────────────
          if (comparisonIds.length == 2)
            Positioned(
              bottom: AppSpacing.xl,
              left: AppSpacing.lg,
              right: AppSpacing.lg,
              child: _CompareFab(
                planService: planService,
                comparisonIds: comparisonIds,
                onCompare: _showComparison,
              ),
            ),
        ],
      ),
    );
  }

  bool _hasActiveFilters(
    PlanListFilterState filters,
    PlanTariffCategory category,
    String? turkcellGroupId,
    String? featureGroupId,
    String? specialGroupId,
  ) {
    return filters.hasActiveFilters ||
        category != PlanTariffCategory.main ||
        turkcellGroupId != null ||
        featureGroupId != null ||
        specialGroupId != null;
  }

  void _clearFilters(PlanTariffCategory currentCategory) {
    _searchController.clear();
    ref.read(planListFilterProvider.notifier).reset();
    ref.read(turkcellPackageGroupProvider.notifier).state = null;
    ref.read(planFeatureGroupProvider.notifier).state = null;
    ref.read(specialTariffGroupProvider.notifier).state = null;
    if (currentCategory != PlanTariffCategory.main) {
      _onCategorySelected(PlanTariffCategory.main);
    }
  }

  String _emptyStateMessage({
    required PlanTariffCategory activeCategory,
    required String? turkcellGroupId,
    required String? featureGroupId,
    required String? specialGroupId,
    required bool operatorSelected,
  }) {
    final parts = <String>[];
    if (operatorSelected) {
      parts.add('Seçili operatör ve filtrelerle eşleşen tarife yok.');
    } else if (activeCategory == PlanTariffCategory.main) {
      parts.add(
        '${Plan.priceCategoryThreshold.toInt()} ₺ üzeri ana tarife bulunamadı.',
      );
    } else {
      parts.add(
        '${Plan.priceCategoryThreshold.toInt()} ₺ ve altı özel tarife bulunamadı.',
      );
    }
    if (turkcellGroupId != null || featureGroupId != null || specialGroupId != null) {
      parts.add('Farklı bir paket grubu deneyin veya filtreleri temizleyin.');
    }
    return parts.join(' ');
  }

  void _showDetail(Plan plan) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => PlanDetailSheet(plan: plan),
    );
  }

  void _showComparison(Plan a, Plan b) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => PlanCompareSheet(planA: a, planB: b),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Tarife kategorisi sekmeleri (Ana Tarife / Özel Tarifeler)
// ─────────────────────────────────────────────────────────────────────────────

class _CategoryTabBar extends StatelessWidget {
  final List<PlanTariffCategory> categories;
  final PlanTariffCategory selected;
  final ValueChanged<PlanTariffCategory> onSelected;

  const _CategoryTabBar({
    required this.categories,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: categories.map((category) {
        final isSelected = category == selected;
        return Expanded(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => onSelected(category),
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      category.label,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      height: 2,
                      width: isSelected ? 32 : 0,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Tarife özellik grubu chip bar (tüm operatörler)
// ─────────────────────────────────────────────────────────────────────────────

class _PlanFeatureGroupBar extends StatelessWidget {
  final String? selectedGroupId;
  final ValueChanged<String?> onSelected;

  const _PlanFeatureGroupBar({
    required this.selectedGroupId,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tarife Grupları',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: FilterChip(
                    label: const Text('Tümü'),
                    selected: selectedGroupId == null,
                    onSelected: (_) => onSelected(null),
                    selectedColor: AppColors.primary.withValues(alpha: 0.22),
                    checkmarkColor: AppColors.primary,
                    labelStyle: TextStyle(
                      color: selectedGroupId == null
                          ? AppColors.primary
                          : AppColors.textSecondary,
                      fontWeight: selectedGroupId == null
                          ? FontWeight.w700
                          : FontWeight.normal,
                    ),
                    side: BorderSide(
                      color: selectedGroupId == null
                          ? AppColors.primary
                          : AppColors.border,
                    ),
                    backgroundColor: Colors.transparent,
                    showCheckmark: false,
                  ),
                ),
                ...PlanFeatureGroup.all.map((group) {
                  final isActive = selectedGroupId == group.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: FilterChip(
                      label: Text(group.label),
                      selected: isActive,
                      onSelected: (_) =>
                          onSelected(isActive ? null : group.id),
                      selectedColor: AppColors.primary.withValues(alpha: 0.22),
                      checkmarkColor: AppColors.primary,
                      labelStyle: TextStyle(
                        color: isActive
                            ? AppColors.primary
                            : AppColors.textSecondary,
                        fontWeight:
                            isActive ? FontWeight.w700 : FontWeight.normal,
                      ),
                      side: BorderSide(
                        color: isActive ? AppColors.primary : AppColors.border,
                      ),
                      backgroundColor: Colors.transparent,
                      showCheckmark: false,
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Özel Tarife grubu chip bar (Özel Tarifeler sekmesinde, Turkcell hariç)
// ─────────────────────────────────────────────────────────────────────────────

class _SpecialTariffGroupBar extends StatelessWidget {
  final String? selectedGroupId;
  final ValueChanged<String?> onSelected;

  const _SpecialTariffGroupBar({
    required this.selectedGroupId,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tarife Grupları',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: FilterChip(
                    label: const Text('Tümü'),
                    selected: selectedGroupId == null,
                    onSelected: (_) => onSelected(null),
                    selectedColor: AppColors.primary.withValues(alpha: 0.22),
                    checkmarkColor: AppColors.primary,
                    labelStyle: TextStyle(
                      color: selectedGroupId == null
                          ? AppColors.primary
                          : AppColors.textSecondary,
                      fontWeight: selectedGroupId == null
                          ? FontWeight.w700
                          : FontWeight.normal,
                    ),
                    side: BorderSide(
                      color: selectedGroupId == null
                          ? AppColors.primary
                          : AppColors.border,
                    ),
                    backgroundColor: Colors.transparent,
                    showCheckmark: false,
                  ),
                ),
                ...SpecialTariffGroup.all.map((group) {
                  final isActive = selectedGroupId == group.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: FilterChip(
                      label: Text(group.label),
                      selected: isActive,
                      onSelected: (_) =>
                          onSelected(isActive ? null : group.id),
                      selectedColor: AppColors.primary.withValues(alpha: 0.22),
                      checkmarkColor: AppColors.primary,
                      labelStyle: TextStyle(
                        color: isActive
                            ? AppColors.primary
                            : AppColors.textSecondary,
                        fontWeight:
                            isActive ? FontWeight.w700 : FontWeight.normal,
                      ),
                      side: BorderSide(
                        color: isActive ? AppColors.primary : AppColors.border,
                      ),
                      backgroundColor: Colors.transparent,
                      showCheckmark: false,
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Turkcell paket grubu chip bar (operatör seçilince görünür)
// ─────────────────────────────────────────────────────────────────────────────

class _TurkcellPackageGroupBar extends StatelessWidget {
  final bool isSpecialTab;
  final String? selectedGroupId;
  final ValueChanged<String?> onSelected;

  const _TurkcellPackageGroupBar({
    required this.isSpecialTab,
    required this.selectedGroupId,
    required this.onSelected,
  });

  static const _turkcellAccent = Color(0xFFFFCC00);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Paket Grupları',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: FilterChip(
                    label: const Text('Tümü'),
                    selected: selectedGroupId == null,
                    onSelected: (_) => onSelected(null),
                    selectedColor: _turkcellAccent.withValues(alpha: 0.22),
                    checkmarkColor: _turkcellAccent,
                    labelStyle: TextStyle(
                      color: selectedGroupId == null
                          ? _turkcellAccent
                          : AppColors.textSecondary,
                      fontWeight: selectedGroupId == null
                          ? FontWeight.w700
                          : FontWeight.normal,
                    ),
                    side: BorderSide(
                      color: selectedGroupId == null
                          ? _turkcellAccent
                          : AppColors.border,
                    ),
                    backgroundColor: Colors.transparent,
                    showCheckmark: false,
                  ),
                ),
                ...TurkcellPackageGroup.visibleForSpecialTab(isSpecialTab)
                    .map((group) {
                  final isActive = selectedGroupId == group.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: FilterChip(
                      label: Text(group.label),
                      selected: isActive,
                      onSelected: (_) =>
                          onSelected(isActive ? null : group.id),
                      selectedColor: _turkcellAccent.withValues(alpha: 0.22),
                      checkmarkColor: _turkcellAccent,
                      labelStyle: TextStyle(
                        color: isActive
                            ? _turkcellAccent
                            : AppColors.textSecondary,
                        fontWeight:
                            isActive ? FontWeight.w700 : FontWeight.normal,
                      ),
                      side: BorderSide(
                        color:
                            isActive ? _turkcellAccent : AppColors.border,
                      ),
                      backgroundColor: Colors.transparent,
                      showCheckmark: false,
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Operatör chip filtre barı
// ─────────────────────────────────────────────────────────────────────────────

/// [_OperatorChipBar] — Yatay kayydırılabilir operatip filtre chip satırı.
/// "Tümü" chip'i seçildiğinde operatör filtresi kaldırılır.
class _OperatorChipBar extends StatelessWidget {
  final List<Operator> operators;
  final String? selectedId;
  final ValueChanged<String?> onSelected;

  const _OperatorChipBar({
    required this.operators,
    required this.selectedId,
    required this.onSelected,
  });

  static const _operatorColors = {
    'Turkcell': Color(0xFFFFCC00),
    'Vodafone': Color(0xFFE60000),
    'Turk Telekom': Color(0xFF005DAA),
    'Türk Telekom': Color(0xFF005DAA),
  };

  @override
  Widget build(BuildContext context) {
    if (operators.isEmpty) return const SizedBox(height: 48);

    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        children: [
          // "Tümü" chip
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: FilterChip(
              label: const Text('Tümü'),
              selected: selectedId == null,
              onSelected: (_) => onSelected(null),
              selectedColor: AppColors.primary.withValues(alpha: 0.18),
              checkmarkColor: AppColors.primary,
              labelStyle: TextStyle(
                color: selectedId == null
                    ? AppColors.primary
                    : AppColors.textSecondary,
                fontWeight: selectedId == null
                    ? FontWeight.w600
                    : FontWeight.normal,
              ),
              side: BorderSide(
                color: selectedId == null ? AppColors.primary : AppColors.border,
              ),
              backgroundColor: Colors.transparent,
              showCheckmark: false,
            ),
          ),
          ...operators.map((op) {
            final isActive = selectedId == op.id;
            final accent = _operatorColors[op.name] ?? AppColors.primary;
            return Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: FilterChip(
                label: Text(op.name),
                selected: isActive,
                onSelected: (_) => onSelected(isActive ? null : op.id),
                selectedColor: accent.withValues(alpha: 0.18),
                checkmarkColor: accent,
                labelStyle: TextStyle(
                  color: isActive ? accent : AppColors.textSecondary,
                  fontWeight:
                      isActive ? FontWeight.w600 : FontWeight.normal,
                ),
                side: BorderSide(
                  color: isActive ? accent : AppColors.border,
                ),
                backgroundColor: Colors.transparent,
                showCheckmark: false,
              ),
            );
          }),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Plan liste kartı
// ─────────────────────────────────────────────────────────────────────────────

/// [_PlanListTile] — Liste öğesi olarak tek bir tarifeyi gösteren kart.
/// Operatip rozeti, fiyat, özellik ikonları (GB/dk/SMS), taahhüt ve ek ücret badge'leri
/// içerir. Karşılaştırma toggle’u ile seçildiğinde kartın kenar rengi değişir.
class _PlanListTile extends StatelessWidget {
  final Plan plan;
  final bool isSelectedForComparison;
  final bool isFavorite;
  final bool canAddToComparison;
  final VoidCallback onTap;
  final VoidCallback onCompareToggle;
  final VoidCallback onFavoriteToggle;

  const _PlanListTile({
    required this.plan,
    required this.isSelectedForComparison,
    required this.isFavorite,
    required this.canAddToComparison,
    required this.onTap,
    required this.onCompareToggle,
    required this.onFavoriteToggle,
  });

  static const _operatorColors = {
    'Turkcell': Color(0xFFFFCC00),
    'Vodafone': Color(0xFFE60000),
    'Turk Telekom': Color(0xFF005DAA),
    'Türk Telekom': Color(0xFF005DAA),
  };

  @override
  Widget build(BuildContext context) {
    final accent = _operatorColors[plan.operatorName] ?? AppColors.primary;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: isSelectedForComparison ? AppColors.primary : AppColors.border,
          width: isSelectedForComparison ? 2 : 1,
        ),
        color: isSelectedForComparison
            ? AppColors.primary.withValues(alpha: 0.04)
            : Theme.of(context).cardColor,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Üst satır: rozet + fiyat + karşılaştırma butonu ─────
              Row(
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
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: accent,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  const Spacer(),
                  // Fiyat
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatPrice(plan.effectivePrice),
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      if (plan.firstMonthDiscount != null &&
                          plan.firstMonthDiscount! > 0)
                        Text(
                          'Liste: ${formatPrice(plan.basePrice)}',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: AppColors.textHint,
                                decoration: TextDecoration.lineThrough,
                              ),
                        ),
                    ],
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Tooltip(
                    message: isFavorite
                        ? 'Favorilerden çıkar'
                        : 'Favorilere ekle',
                    child: InkWell(
                      onTap: onFavoriteToggle,
                      borderRadius: BorderRadius.circular(AppRadius.circle),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xs),
                        child: Icon(
                          isFavorite ? Icons.favorite : Icons.favorite_border,
                          size: 22,
                          color: isFavorite
                              ? AppColors.error
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  // Karşılaştırma toggle
                  Tooltip(
                    message: isSelectedForComparison
                        ? 'Karşılaştırmadan çıkar'
                        : canAddToComparison
                            ? 'Karşılaştırmaya ekle'
                            : 'Maks. 2 tarife seçilebilir',
                    child: InkWell(
                      onTap: canAddToComparison ? onCompareToggle : null,
                      borderRadius: BorderRadius.circular(AppRadius.circle),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xs),
                        child: Icon(
                          isSelectedForComparison
                              ? Icons.check_circle
                              : Icons.add_circle_outline,
                          size: 22,
                          color: isSelectedForComparison
                              ? AppColors.primary
                              : canAddToComparison
                                  ? AppColors.textSecondary
                                  : AppColors.textHint,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              // ── Plan adı ─────────────────────────────────────────────
              Text(
                plan.name,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.sm),

              // ── Özellikler satırı ────────────────────────────────────
              Row(
                children: [
                  _MiniFeature(
                    icon: Icons.wifi,
                    label: formatPlanDataBadge(
                      isUnlimitedData: plan.isUnlimitedData,
                      dataGb: plan.dataGb,
                    ),
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  _MiniFeature(
                    icon: Icons.phone_in_talk,
                    label: formatPlanMinutesBadge(plan.minutes),
                    color: AppColors.info,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  _MiniFeature(
                    icon: Icons.sms,
                    label: formatPlanSmsBadge(plan.sms),
                    color: AppColors.accent,
                  ),
                  const Spacer(),
                  // Taahhüt / ek ücret / anormal fiyat badge'leri
                  if (plan.contractMonths != null && plan.contractMonths! > 0)
                    _MiniTag(
                      label: '${plan.contractMonths}ay',
                      color: AppColors.textHint,
                    ),
                  if (plan.hiddenCosts.isNotEmpty) ...[
                    const SizedBox(width: 4),
                    _MiniTag(
                      label: '${plan.hiddenCosts.length} ek ücret',
                      color: AppColors.warning,
                    ),
                  ],
                  if (plan.hasPriceAnomaly) ...[
                    const SizedBox(width: 4),
                    Tooltip(
                      message: 'Bu fiyat değeri hatalı görünüyor',
                      child: _MiniTag(
                        label: '⚠ şüpheli fiyat',
                        color: AppColors.error,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// [_MiniFeature] — İnternet/dakika/SMS değerlerini küçük ikonlu etiket olarak gösteren widget.
class _MiniFeature extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _MiniFeature({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 2),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

/// [_MiniTag] — Taahhüt süresi, ek ücret sayısı veya şüpheli fiyat uyarısı
/// gibi küçük bilgi etiketlerini gösteren widget.
class _MiniTag extends StatelessWidget {
  final String label;
  final Color color;

  const _MiniTag({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
      child: Text(
        label,
        style: Theme.of(context)
            .textTheme
            .labelSmall
            ?.copyWith(color: color),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Karşılaştır FAB
// ─────────────────────────────────────────────────────────────────────────────

/// [_CompareFab] — 2 tarife seçildiğinde ekranın altında beliren
/// “A vs B Karşılaştır” yazarı içeren çıkışlsız düğme (FAB).
/// Butona basınca [onCompare] callback'ı tetiklenir ve karşılaştırma sheet'ı açılır.
class _CompareFab extends StatelessWidget {
  final PlanService planService;
  final Set<String> comparisonIds;
  final void Function(Plan a, Plan b) onCompare;

  const _CompareFab({
    required this.planService,
    required this.comparisonIds,
    required this.onCompare,
  });

  @override
  Widget build(BuildContext context) {
    final ids = comparisonIds.toList();
    final planA = planService.getPlanById(ids[0]);
    final planB = planService.getPlanById(ids[1]);

    if (planA == null || planB == null) return const SizedBox.shrink();

    return Material(
      elevation: 8,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      color: AppColors.primary,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap: () => onCompare(planA, planB),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.compare_arrows, color: Colors.white),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  '${planA.name} vs ${planB.name}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              const Icon(Icons.arrow_forward, color: Colors.white, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}
