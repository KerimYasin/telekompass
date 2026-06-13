import 'package:flutter/foundation.dart';
import '../models/index.dart';
import 'api_service.dart';

class PlanService extends ChangeNotifier {
  final ApiService apiService;

  List<Plan> _plans = [];
  List<Operator> _operators = [];
  bool _isLoading = false;
  String? _errorMessage;
  Map<String, dynamic>? _comparisonResult;

  PlanService({required this.apiService});

  // Getters
  List<Plan> get plans => _plans;
  List<Operator> get operators => _operators;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  Map<String, dynamic>? get comparisonResult => _comparisonResult;

  /// Fetch all operators
  Future<void> fetchOperators() async {
    _setLoading(true);
    try {
      _operators = await apiService.getOperators();
      _errorMessage = null;
      notifyListeners();
    } catch (e, st) {
      _errorMessage = e.toString();
      debugPrint('[PlanService] fetchOperators error: $e\n$st');
    } finally {
      _setLoading(false);
    }
  }

  /// Fetch plans with optional filters (single page).
  /// [operatorSlug]: backend `operator` sorgu parametresi — operatör **slug** (örn. `turkcell`).
  Future<void> fetchPlans({
    String? operatorSlug,
    double? minPrice,
    double? maxPrice,
    double? minData,
    int? page,
    int? pageSize,
    String? category,
  }) async {
    _setLoading(true);
    try {
      _plans = await apiService.getPlans(
        operator: operatorSlug,
        minPrice: minPrice,
        maxPrice: maxPrice,
        minData: minData,
        page: page,
        pageSize: pageSize,
        category: category,
      );
      _errorMessage = null;
      notifyListeners();
    } catch (e, st) {
      _errorMessage = e.toString();
      debugPrint('[PlanService] fetchPlans error: $e\n$st');
    } finally {
      _setLoading(false);
    }
  }

  /// Tüm planları otomatik sayfalama ile çeker (backend max 500/sayfa).
  /// 738 plan gibi büyük veri setleri için kullanılır.
  Future<void> fetchAllPlans({
    String? operatorSlug,
    double? minPrice,
    double? maxPrice,
    double? minData,
    String? category,
  }) async {
    _setLoading(true);
    const batchSize = 500;
    final all = <Plan>[];
    int currentPage = 1;

    try {
      while (true) {
        final batch = await apiService.getPlans(
          operator: operatorSlug,
          minPrice: minPrice,
          maxPrice: maxPrice,
          minData: minData,
          page: currentPage,
          pageSize: batchSize,
          category: category,
        );
        all.addAll(batch);
        if (batch.length < batchSize) break;
        currentPage++;
      }
      _plans = all;
      _errorMessage = null;
      notifyListeners();
    } catch (e, st) {
      _errorMessage = e.toString();
      debugPrint('[PlanService] fetchAllPlans error: $e\n$st');
      notifyListeners();
    } finally {
      _setLoading(false);
    }
  }

  /// Compare plans based on user requirements
  Future<void> comparePlans({
    required double dataGb,
    required int minutes,
    required int sms,
    required double maxPrice,
  }) async {
    _setLoading(true);
    try {
      _comparisonResult = await apiService.comparePlans(
        dataGb: dataGb,
        minutes: minutes,
        sms: sms,
        maxPrice: maxPrice,
      );
      _errorMessage = null;
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _setLoading(false);
    }
  }

  /// Filter plans locally
  List<Plan> filterPlans({
    double? minPrice,
    double? maxPrice,
    double? minData,
    int? minMinutes,
    int? minSms,
    String? operatorId,
  }) {
    return _plans.where((plan) {
      if (minPrice != null && plan.basePrice < minPrice) return false;
      if (maxPrice != null && plan.basePrice > maxPrice) return false;
      if (minData != null && plan.dataGb < minData) return false;
      if (minMinutes != null && plan.minutes < minMinutes) return false;
      if (minSms != null && plan.sms < minSms) return false;
      if (operatorId != null && plan.operatorId != operatorId) return false;
      return true;
    }).toList();
  }

  /// Get plan by ID
  Plan? getPlanById(String planId) {
    try {
      return _plans.firstWhere((plan) => plan.id == planId);
    } catch (e) {
      return null;
    }
  }

  /// Clear comparison result
  void clearComparison() {
    _comparisonResult = null;
    notifyListeners();
  }

  /// Set loading state
  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
