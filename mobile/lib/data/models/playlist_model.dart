/// Data model cho Playlist — map từ bảng playlists trong Supabase.
class PlaylistModel {
  final String id;
  final String ownerId;
  final String name;
  final String? description;
  final bool isDefaultFavorite;
  final bool isPublic;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int? itemCount;

  PlaylistModel({
    required this.id,
    required this.ownerId,
    required this.name,
    this.description,
    this.isDefaultFavorite = false,
    this.isPublic = false,
    required this.createdAt,
    required this.updatedAt,
    this.itemCount,
  });

  factory PlaylistModel.fromJson(Map<String, dynamic> json) {
    return PlaylistModel(
      id: json['id'] as String,
      ownerId: json['owner_id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      isDefaultFavorite: json['is_default_favorite'] as bool? ?? false,
      isPublic: json['is_public'] as bool? ?? false,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'owner_id': ownerId,
      'name': name,
      'description': description,
      'is_public': isPublic,
    };
  }
}
