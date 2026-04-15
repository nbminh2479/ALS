/// Data model cho Profile — map trực tiếp từ bảng profiles trong Supabase.
class ProfileModel {
  final String id;
  final String role;
  final String? fullName;
  final String? avatarUrl;
  final String? bio;
  final bool isActive;
  final DateTime updatedAt;

  ProfileModel({
    required this.id,
    required this.role,
    this.fullName,
    this.avatarUrl,
    this.bio,
    this.isActive = true,
    required this.updatedAt,
  });

  factory ProfileModel.fromJson(Map<String, dynamic> json) {
    return ProfileModel(
      id: json['id'] as String,
      role: json['role'] as String,
      fullName: json['full_name'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      bio: json['bio'] as String?,
      isActive: json['is_active'] as bool? ?? true,
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'role': role,
      'full_name': fullName,
      'avatar_url': avatarUrl,
      'bio': bio,
      'is_active': isActive,
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}
