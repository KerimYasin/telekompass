import 'package:equatable/equatable.dart';

class User extends Equatable {
  final String id;
  final String email;
  final String name;
  final String? fullName;
  final bool isActive;
  final DateTime createdAt;

  const User({
    required this.id,
    required this.email,
    required this.name,
    this.fullName,
    required this.isActive,
    required this.createdAt,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: '${json['id']}',
      email: json['email'] as String? ?? '',
      name: json['full_name'] as String? ??
          json['name'] as String? ??
          (json['email'] as String? ?? '').split('@').first,
      fullName: json['full_name'] as String?,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
    );
  }

  /// Token payload'ından (JWT claims) kısmi kullanıcı oluşturur.
  factory User.fromJwtClaims(Map<String, dynamic> claims, {String? email}) {
    return User(
      id: claims['sub']?.toString() ?? '',
      email: email ?? claims['email']?.toString() ?? '',
      name: claims['name']?.toString() ??
          email?.split('@').first ??
          'Kullanıcı',
      isActive: true,
      createdAt: DateTime.now(),
    );
  }

  User copyWith({
    String? id,
    String? email,
    String? name,
    String? fullName,
    bool? isActive,
    DateTime? createdAt,
  }) {
    return User(
      id: id ?? this.id,
      email: email ?? this.email,
      name: name ?? this.name,
      fullName: fullName ?? this.fullName,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'name': name,
        'full_name': fullName,
        'is_active': isActive,
        'created_at': createdAt.toIso8601String(),
      };

  @override
  List<Object?> get props => [id, email, name, fullName, isActive, createdAt];
}
