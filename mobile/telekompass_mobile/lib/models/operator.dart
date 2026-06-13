import 'package:equatable/equatable.dart';

class Operator extends Equatable {
  final String id;
  final String slug;
  final String name;
  final String? logoUrl;
  final bool isActive;
  final DateTime? lastScrapedAt;

  const Operator({
    required this.id,
    required this.slug,
    required this.name,
    this.logoUrl,
    required this.isActive,
    this.lastScrapedAt,
  });

  factory Operator.fromJson(Map<String, dynamic> json) {
    return Operator(
      id: '${json['id']}',
      slug: json['slug'] as String? ?? '',
      name: json['name'] as String? ?? '',
      logoUrl: json['logo_url'] as String?,
      isActive: json['is_active'] as bool? ?? true,
      lastScrapedAt: json['last_scraped_at'] != null
          ? DateTime.parse(json['last_scraped_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'slug': slug,
    'name': name,
    'logo_url': logoUrl,
    'is_active': isActive,
    'last_scraped_at': lastScrapedAt?.toIso8601String(),
  };

  @override
  List<Object?> get props => [id, slug, name, logoUrl, isActive, lastScrapedAt];
}
