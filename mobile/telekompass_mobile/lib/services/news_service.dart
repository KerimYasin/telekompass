import 'package:flutter/foundation.dart';
import '../models/index.dart';
import 'api_service.dart';

class NewsService extends ChangeNotifier {
  final ApiService apiService;

  NewsService({required this.apiService});

  /// Üst üste gelen fetchNews çağrılarını sıraya alır (ör. Ana sayfa + Haber sekmesi).
  Future<void> _mutationChain = Future<void>.value();

  Future<void> _enqueue(Future<void> Function() body) {
    final run = _mutationChain.then((_) => body());
    _mutationChain = run.catchError((Object _) {});
    return run;
  }

  Future<void> _doFetchPage({
    String? operator,
    String? kategori,
    required int page,
    required void Function(NewsPage page) onSuccess,
  }) async {
    final result = await apiService.getNews(
      operator: operator,
      kategori: kategori,
      page: page,
      pageSize: 20,
    );
    onSuccess(result);
  }

  // ── State ─────────────────────────────────────────────────────────────────

  List<News> _news = [];
  bool _isLoading = false;
  bool _isLoadingMore = false;
  String? _errorMessage;

  int _currentPage = 1;
  int _totalPages = 1;
  int _total = 0;
  bool _hasNext = false;

  String? _selectedOperator;
  String? _selectedKategori;

  // ── Getters ───────────────────────────────────────────────────────────────

  List<News> get news => _news;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  String? get errorMessage => _errorMessage;

  int get currentPage => _currentPage;
  int get totalPages => _totalPages;
  int get total => _total;
  bool get hasNext => _hasNext;

  String? get selectedOperator => _selectedOperator;
  String? get selectedKategori => _selectedKategori;

  // ── Public API ────────────────────────────────────────────────────────────

  /// İlk yükleme veya filtre değişikliği — listeyi sıfırlar.
  Future<void> fetchNews({String? operator, String? kategori}) {
    return _enqueue(() async {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      try {
        await _doFetchPage(
          operator: operator,
          kategori: kategori,
          page: 1,
          onSuccess: (result) {
            _news = result.items;
            _currentPage = result.page;
            _totalPages = result.totalPages;
            _total = result.total;
            _hasNext = result.hasNext;
          },
        );
      } catch (e) {
        _errorMessage = e.toString();
      } finally {
        _isLoading = false;
        notifyListeners();
      }
    });
  }

  /// Sonraki sayfayı mevcut listeye ekler (infinite scroll).
  Future<void> loadMore() async {
    await _mutationChain;
    if (_isLoadingMore || !_hasNext) return;

    _isLoadingMore = true;
    notifyListeners();

    try {
      await _doFetchPage(
        operator: _selectedOperator,
        kategori: _selectedKategori,
        page: _currentPage + 1,
        onSuccess: (result) {
          _news = [..._news, ...result.items];
          _currentPage = result.page;
          _totalPages = result.totalPages;
          _total = result.total;
          _hasNext = result.hasNext;
        },
      );
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  /// Operatör filtresini değiştirir ve listeyi yeniden yükler.
  Future<void> setOperator(String? operator) async {
    if (_selectedOperator == operator) return;
    _selectedOperator = operator;
    await fetchNews(operator: operator, kategori: _selectedKategori);
  }

  /// Kategori filtresini değiştirir ve listeyi yeniden yükler.
  Future<void> setKategori(String? kategori) async {
    if (_selectedKategori == kategori) return;
    _selectedKategori = kategori;
    await fetchNews(operator: _selectedOperator, kategori: kategori);
  }

  /// Pull-to-refresh: mevcut filtreler korunur, liste başa döner.
  Future<void> refresh() async {
    await fetchNews(operator: _selectedOperator, kategori: _selectedKategori);
  }

  /// Arama — client-side (yüklenmiş liste üzerinde).
  List<News> search(String query) {
    if (query.isEmpty) return _news;
    final q = query.toLowerCase();
    return _news.where((n) {
      return n.title.toLowerCase().contains(q) ||
          n.body.toLowerCase().contains(q) ||
          n.operatorName.toLowerCase().contains(q);
    }).toList();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  void clear() {
    _news = [];
    _currentPage = 1;
    _totalPages = 1;
    _total = 0;
    _hasNext = false;
    _selectedOperator = null;
    _selectedKategori = null;
    _errorMessage = null;
    notifyListeners();
  }
}
