import 'package:flutter/foundation.dart';
import '../models/recommendation.dart';
import 'api_service.dart';

class RecommendationService extends ChangeNotifier {
  final ApiService apiService;

  List<RecommendationResult> _results = [];
  bool _isLoading = false;
  String? _errorMessage;
  RecommendationRequest? _lastRequest;

  RecommendationService({required this.apiService});

  List<RecommendationResult> get results => _results;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  RecommendationRequest? get lastRequest => _lastRequest;

  /// Avantajlı (is_advantageous == true) tarifleri başa koyarak sırala
  List<RecommendationResult> get sortedResults {
    final sorted = [..._results];
    sorted.sort((a, b) {
      if (a.isAdvantageousForSwitch && !b.isAdvantageousForSwitch) return -1;
      if (!a.isAdvantageousForSwitch && b.isAdvantageousForSwitch) return 1;
      return b.savingsVsCurrent.compareTo(a.savingsVsCurrent);
    });
    return sorted;
  }

  /// API'ye istek gönder
  Future<void> fetchRecommendations(RecommendationRequest request) async {
    _setLoading(true);
    _errorMessage = null;
    _lastRequest = request;

    try {
      _results = await apiService.getRecommendations(request: request);
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
    } finally {
      _setLoading(false);
    }
  }

  void clearResults() {
    _results = [];
    _errorMessage = null;
    _lastRequest = null;
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }
}
