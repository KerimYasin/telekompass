import 'package:equatable/equatable.dart';

/// Sayfalanmış haber sonucu — API zarfının `data` kısmını temsil eder.
class NewsPage {
  final List<News> items;
  final int page;
  final int pageSize;
  final int total;
  final int totalPages;
  final bool hasNext;
  final bool hasPrev;

  const NewsPage({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.total,
    required this.totalPages,
    required this.hasNext,
    required this.hasPrev,
  });

  factory NewsPage.fromJson(Map<String, dynamic> json) {
    final pagination = json['pagination'] as Map<String, dynamic>;
    return NewsPage(
      items: (json['items'] as List)
          .map((e) => News.fromJson(e as Map<String, dynamic>))
          .toList(),
      page: pagination['page'] as int? ?? 1,
      pageSize: pagination['page_size'] as int? ?? 20,
      total: pagination['total'] as int? ?? 0,
      totalPages: pagination['total_pages'] as int? ?? 1,
      hasNext: pagination['has_next'] as bool? ?? false,
      hasPrev: pagination['has_prev'] as bool? ?? false,
    );
  }
}

class News extends Equatable {
  final String id;
  final String operatorId;
  final String operatorName;
  final String title;
  final String? titleOriginal;
  final String body;
  final String? url;
  final String? imageUrl;
  final String category;
  final DateTime publishedAt;
  final String originalLang;
  /// API `ozet_ai`: OpenAI ile çeviri/özet; false ise kural/sumy fallback.
  final bool ozetAi;

  const News({
    required this.id,
    required this.operatorId,
    required this.operatorName,
    required this.title,
    this.titleOriginal,
    required this.body,
    this.url,
    this.imageUrl,
    required this.category,
    required this.publishedAt,
    this.originalLang = 'tr',
    this.ozetAi = false,
  });

  /// Haber kaynağı dili İngilizce ise true döner.
  bool get isEnglish => originalLang == 'en';

  /// Eski kod uyumluluğu için — isEnglish ile eşdeğer.
  bool get isTranslated => isEnglish;

  factory News.fromJson(Map<String, dynamic> json) {
    return News(
      id: '${json['id']}',
      operatorId: json['operator_id'] != null ? '${json['operator_id']}' : '',
      operatorName:
          json['operator_name'] as String? ??
          json['operator_adi'] as String? ??
          'Bilinmiyor',
      title: _stripHtml(
        json['title'] as String? ?? json['haber_basligi'] as String? ?? '',
      ),
      titleOriginal: _stripHtml(
        json['title_original'] as String? ?? json['haber_basligi'] as String? ?? '',
      ),
      body:
          json['ozet_metin'] as String? ??
          json['summary'] as String? ??
          json['body'] as String? ??
          '',
      url:
          json['source_url'] as String? ??
          json['kaynak_link'] as String? ??
          json['url'] as String?,
      imageUrl: json['image_url'] as String? ?? json['gorsel_url'] as String?,
      category: json['kategori'] as String? ?? json['category'] as String? ?? 'Genel',
      publishedAt: (json['published_at'] ?? json['yayin_tarihi']) != null
          ? DateTime.parse('${json['published_at'] ?? json['yayin_tarihi']}')
          : DateTime.now(),
      originalLang: json['orijinal_dil'] as String? ?? 'tr',
      ozetAi: _jsonBool(json['ozet_ai']),
    );
  }

  static bool _jsonBool(dynamic v) {
    if (v == true || v == 1) return true;
    if (v == false || v == 0) return false;
    if (v is String) {
      final s = v.toLowerCase();
      return s == 'true' || s == '1';
    }
    return false;
  }

  static String _stripHtml(String text) {
    if (text.isEmpty) return text;
    return text
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll(RegExp(r'&amp;'), '&')
        .replaceAll(RegExp(r'&lt;'), '<')
        .replaceAll(RegExp(r'&gt;'), '>')
        .replaceAll(RegExp(r'&quot;'), '"')
        .replaceAll(RegExp(r'&#39;'), "'")
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'operator_id': operatorId,
    'title': title,
    'body': body,
    'url': url,
    'image_url': imageUrl,
    'category': category,
    'published_at': publishedAt.toIso8601String(),
    'ozet_ai': ozetAi,
  };

  @override
  List<Object?> get props => [
    id,
    operatorId,
    title,
    body,
    url,
    imageUrl,
    category,
    publishedAt,
    originalLang,
    ozetAi,
  ];
}
