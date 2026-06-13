import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/index.dart';
import '../models/index.dart';

// ─── Comparison state ────────────────────────────────────────────────────────

/// Plan karşılaştırma: max 2 plan ID tutulur.
class PlanComparisonNotifier extends StateNotifier<Set<String>> {
  PlanComparisonNotifier() : super({});

  void toggle(String planId) {
    if (state.contains(planId)) {
      state = {...state}..remove(planId);
    } else if (state.length < 2) {
      state = {...state, planId};
    }
  }

  void clear() => state = {};
}

final planComparisonProvider =
    StateNotifierProvider<PlanComparisonNotifier, Set<String>>(
  (ref) => PlanComparisonNotifier(),
);

// API Service Provider
final apiServiceProvider = Provider<ApiService>((ref) {
  return ApiService();
});

// Auth Service Provider
final authServiceProvider = ChangeNotifierProvider<AuthService>((ref) {
  final apiService = ref.watch(apiServiceProvider);
  return AuthService(apiService: apiService);
});

// Plan Service Provider
final planServiceProvider = ChangeNotifierProvider<PlanService>((ref) {
  final apiService = ref.watch(apiServiceProvider);
  return PlanService(apiService: apiService);
});

// News Service Provider
final newsServiceProvider = ChangeNotifierProvider<NewsService>((ref) {
  final apiService = ref.watch(apiServiceProvider);
  return NewsService(apiService: apiService);
});

// Authentication State Provider
final authStateProvider = Provider<bool>((ref) {
  final authService = ref.watch(authServiceProvider);
  return authService.isLoggedIn;
});

// Current User Provider
final currentUserProvider = Provider<User?>((ref) {
  final authService = ref.watch(authServiceProvider);
  return authService.currentUser;
});

// Operators Provider
final operatorsProvider = FutureProvider<List<Operator>>((ref) async {
  final planService = ref.watch(planServiceProvider);
  await planService.fetchOperators();
  return planService.operators;
});

// Plans Provider — backend max 500/sayfa olduğu için tam liste `fetchAllPlans` ile çekilir.
final plansProvider = FutureProvider<List<Plan>>((ref) async {
  final planService = ref.watch(planServiceProvider);
  await planService.fetchAllPlans();
  return planService.plans;
});

// News Provider
final newsProvider = FutureProvider<List<News>>((ref) async {
  final newsService = ref.watch(newsServiceProvider);
  await newsService.fetchNews();
  return newsService.news;
});

/// Haber filtre chip'leri — meta istekleri seri (sunucu/tarayıcı eşzamanlılığını rahatlatır).
class NewsFilterMeta {
  final List<String> operators;
  final List<String> categories;

  const NewsFilterMeta({
    required this.operators,
    required this.categories,
  });
}

/// API + ETL ile uyumlu sabit operatör sırası.
const List<String> kCanonicalNewsOperators = [
  'Turkcell',
  'Vodafone',
  'Türk Telekom',
  'Global Operatörler',
  '5G/Altyapı',
];

/// Backend ile aynı kanonik kategori sırası.
const List<String> kCanonicalNewsCategories = [
  'Fiyat & Kampanya',
  'Altyapı & 5G',
  'Global Operatörler',
  'Cihaz & Teknoloji',
  'Regülasyon',
  'Şirket Haberleri',
  'Genel',
];

const Map<String, String> _newsOperatorAliases = {
  'Global': 'Global Operatörler',
  'T?rk Telekom': 'Türk Telekom',
};

const Map<String, String> _newsCategoryAliases = {
  'Altyap? & 5G': 'Altyapı & 5G',
};

String normalizeNewsOperatorName(String name) {
  final trimmed = name.trim();
  return _newsOperatorAliases[trimmed] ?? trimmed;
}

String normalizeNewsCategoryName(String name) {
  final trimmed = name.trim();
  if (_newsCategoryAliases.containsKey(trimmed)) {
    return _newsCategoryAliases[trimmed]!;
  }
  final lower = trimmed.toLowerCase();
  if (lower.contains('5g') && lower.contains('altyap')) {
    return 'Altyapı & 5G';
  }
  return trimmed;
}

List<String> mergeNewsFilterOperators(Iterable<String> fromApi) {
  final merged = <String>{};
  for (final raw in {...kCanonicalNewsOperators, ...fromApi}) {
    merged.add(normalizeNewsOperatorName(raw));
  }
  final out = <String>[];
  for (final name in kCanonicalNewsOperators) {
    if (merged.remove(name)) out.add(name);
  }
  final rest = merged.toList()..sort();
  out.addAll(rest);
  return out;
}

List<String> mergeNewsFilterCategories(Iterable<String> fromApi) {
  final normalized = fromApi.map(normalizeNewsCategoryName).toSet();
  final merged = {...kCanonicalNewsCategories, ...normalized};
  return [
    for (final category in kCanonicalNewsCategories)
      if (merged.contains(category)) category,
  ];
}

final newsFilterMetaProvider = FutureProvider<NewsFilterMeta>((ref) async {
  final api = ref.watch(apiServiceProvider);
  final operators = mergeNewsFilterOperators(await api.getNewsOperators());
  final categories = mergeNewsFilterCategories(await api.getNewsCategories());
  return NewsFilterMeta(operators: operators, categories: categories);
});

/// Tarife detayındaki "Son Haberler" bölümü için operatöre özel 3 haber.
final planRelatedNewsProvider =
    FutureProvider.family<List<News>, String>((ref, operatorName) async {
  if (operatorName.isEmpty) return [];
  final api = ref.watch(apiServiceProvider);
  final page = await api.getNews(operator: operatorName, pageSize: 3);
  return page.items;
});

// Recommendation Service Provider
final recommendationServiceProvider =
    ChangeNotifierProvider<RecommendationService>((ref) {
  final apiService = ref.watch(apiServiceProvider);
  return RecommendationService(apiService: apiService);
});
