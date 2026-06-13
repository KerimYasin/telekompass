import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/plan_feature_groups.dart';
import '../config/special_tariff_groups.dart';
import '../config/turkcell_package_groups.dart';
import '../models/index.dart';
import 'service_provider.dart';

/// Fiyat odaklı tarife kategorileri (backend `category` query param ile uyumlu).
enum PlanTariffCategory {
  main('ana_tarife', 'Ana Tarife'),
  special('ozel_tarife', 'Özel Tarifeler');

  const PlanTariffCategory(this.apiValue, this.label);

  /// GET /api/v1/plans?category=...
  final String apiValue;
  final String label;

  bool matchesPlan(Plan plan) {
    return switch (this) {
      PlanTariffCategory.main => plan.isMainTariff,
      PlanTariffCategory.special => plan.isSpecialTariff,
    };
  }
}

/// Aktif sekme: Ana Tarife (>450₺) veya Özel Tarifeler (<=450₺).
final planTariffCategoryProvider =
    StateProvider<PlanTariffCategory>((ref) => PlanTariffCategory.main);

/// Sıralama seçenekleri — PlanListScreen chip bar.
enum PlanListSortOption {
  priceAsc('En ucuz'),
  priceDesc('En pahalı'),
  dataDesc('En çok GB'),
  minutesDesc('En çok dakika'),
  nameAsc('İsme göre');

  const PlanListSortOption(this.label);
  final String label;
}

/// Arama, operatör, sıralama ve anomali filtresi state'i.
class PlanListFilterState {
  final String searchQuery;
  final String? selectedOperatorId;
  final PlanListSortOption sort;
  final bool hideAnomalies;

  const PlanListFilterState({
    this.searchQuery = '',
    this.selectedOperatorId,
    this.sort = PlanListSortOption.priceAsc,
    this.hideAnomalies = true,
  });

  PlanListFilterState copyWith({
    String? searchQuery,
    String? selectedOperatorId,
    bool clearOperator = false,
    PlanListSortOption? sort,
    bool? hideAnomalies,
  }) {
    return PlanListFilterState(
      searchQuery: searchQuery ?? this.searchQuery,
      selectedOperatorId:
          clearOperator ? null : (selectedOperatorId ?? this.selectedOperatorId),
      sort: sort ?? this.sort,
      hideAnomalies: hideAnomalies ?? this.hideAnomalies,
    );
  }

  bool get hasActiveFilters =>
      searchQuery.isNotEmpty ||
      selectedOperatorId != null ||
      sort != PlanListSortOption.priceAsc ||
      !hideAnomalies;
}

class PlanListFilterNotifier extends StateNotifier<PlanListFilterState> {
  PlanListFilterNotifier() : super(const PlanListFilterState());

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query.trim().toLowerCase());
  }

  void clearSearch() => state = state.copyWith(searchQuery: '');

  void setOperator(String? operatorId) {
    state = state.copyWith(
      selectedOperatorId: operatorId,
      clearOperator: operatorId == null,
    );
  }

  void setSort(PlanListSortOption sort) => state = state.copyWith(sort: sort);

  void setHideAnomalies(bool value) =>
      state = state.copyWith(hideAnomalies: value);

  void reset() => state = const PlanListFilterState();
}

final planListFilterProvider =
    StateNotifierProvider<PlanListFilterNotifier, PlanListFilterState>(
  (ref) => PlanListFilterNotifier(),
);

/// Turkcell seçiliyken aktif paket grubu (null = tüm Turkcell tarifeleri).
final turkcellPackageGroupProvider = StateProvider<String?>((ref) => null);

/// Operatörden bağımsız tarife özellik grubu — Ana Tarife sekmesi (null = tüm tarifeler).
final planFeatureGroupProvider = StateProvider<String?>((ref) => null);

/// Özel Tarife sekmesine özgü tarife grubu filtresi (null = tüm özel tarifeler).
final specialTariffGroupProvider = StateProvider<String?>((ref) => null);

bool isTurkcellOperator(Operator? operator) {
  if (operator == null) return false;
  final slug = operator.slug.toLowerCase();
  final name = operator.name.toLowerCase();
  return slug == 'turkcell' || name.contains('turkcell');
}

bool isTurkcellPlan(Plan plan) {
  final name = plan.operatorName.toLowerCase();
  return name.contains('turkcell');
}

bool planMatchesOperator(Plan plan, Operator operator) {
  if (plan.operatorId == operator.id) return true;
  final opName = operator.name.toLowerCase();
  final planOp = plan.operatorName.toLowerCase();
  return planOp == opName || planOp.contains(opName);
}

Operator? findOperatorById(List<Operator> operators, String? id) {
  if (id == null) return null;
  for (final op in operators) {
    if (op.id == id) return op;
  }
  return null;
}

List<Plan> applyPlanListFilters({
  required List<Plan> plans,
  required PlanTariffCategory category,
  required PlanListFilterState filters,
  Operator? selectedOperator,
  TurkcellPackageGroup? turkcellGroup,
  PlanFeatureGroup? featureGroup,
  SpecialTariffGroup? specialTariffGroup,
}) {
  final q = filters.searchQuery;
  final turkcellOperatorSelected = isTurkcellOperator(selectedOperator);
  final isSpecialTab = category == PlanTariffCategory.special;
  // Turkcell seçiliyken Paket Grupları; özel tarife sekmesinde Özel Tarife Grupları;
  // diğer durumlarda Ana Tarife Grupları.
  final effectiveFeatureGroup =
      (turkcellOperatorSelected || isSpecialTab) ? null : featureGroup;
  final effectiveSpecialGroup =
      (turkcellOperatorSelected || !isSpecialTab) ? null : specialTariffGroup;
  final filtered = plans.where((p) {
    if (p.isBlacklistedPlan) return false;
    final matchSearch = q.isEmpty ||
        p.name.toLowerCase().contains(q) ||
        p.operatorName.toLowerCase().contains(q) ||
        p.type.toLowerCase().contains(q);
    final matchOp = selectedOperator == null ||
        planMatchesOperator(p, selectedOperator);
    final matchCategory = category.matchesPlan(p);
    final matchAnomaly = !filters.hideAnomalies || !p.hasPriceAnomaly;
    final matchTurkcellGroup = turkcellGroup == null ||
        (isTurkcellPlan(p) && turkcellGroup.matchesPlanName(p.name));
    final matchFeatureGroup = effectiveFeatureGroup == null ||
        effectiveFeatureGroup.matchesPlanName(p.name);
    final matchSpecialGroup = effectiveSpecialGroup == null ||
        effectiveSpecialGroup.matchesPlanName(p.name);
    return matchSearch &&
        matchOp &&
        matchCategory &&
        matchAnomaly &&
        matchTurkcellGroup &&
        matchFeatureGroup &&
        matchSpecialGroup;
  }).toList();

  switch (filters.sort) {
    case PlanListSortOption.priceAsc:
      filtered.sort((a, b) => a.effectivePrice.compareTo(b.effectivePrice));
    case PlanListSortOption.priceDesc:
      filtered.sort((a, b) => b.effectivePrice.compareTo(a.effectivePrice));
    case PlanListSortOption.dataDesc:
      filtered.sort((a, b) => b.dataGb.compareTo(a.dataGb));
    case PlanListSortOption.minutesDesc:
      filtered.sort((a, b) => b.minutes.compareTo(a.minutes));
    case PlanListSortOption.nameAsc:
      filtered.sort((a, b) => a.name.compareTo(b.name));
  }
  return filtered;
}

/// PlanListScreen için filtrelenmiş/sıralanmış liste.
final displayedPlansProvider = Provider<List<Plan>>((ref) {
  final planService = ref.watch(planServiceProvider);
  final plans = planService.plans;
  final category = ref.watch(planTariffCategoryProvider);
  final filters = ref.watch(planListFilterProvider);
  final groupId = ref.watch(turkcellPackageGroupProvider);
  final featureGroupId = ref.watch(planFeatureGroupProvider);
  final specialGroupId = ref.watch(specialTariffGroupProvider);
  final selectedOp =
      findOperatorById(planService.operators, filters.selectedOperatorId);
  final turkcellGroup = isTurkcellOperator(selectedOp)
      ? TurkcellPackageGroup.byId(groupId)
      : null;
  final featureGroup = PlanFeatureGroup.byId(featureGroupId);
  final specialGroup = SpecialTariffGroup.byId(specialGroupId);
  return applyPlanListFilters(
    plans: plans,
    category: category,
    filters: filters,
    selectedOperator: selectedOp,
    turkcellGroup: turkcellGroup,
    featureGroup: featureGroup,
    specialTariffGroup: specialGroup,
  );
});
