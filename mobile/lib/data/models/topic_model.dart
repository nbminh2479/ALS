/// Data model cho Topic — map từ bảng topics trong Supabase.
class TopicModel {
  final String id;
  final String name;
  final String? description;
  final String? iconUrl;
  final String? parentTopicId;
  final DateTime createdAt;

  TopicModel({
    required this.id,
    required this.name,
    this.description,
    this.iconUrl,
    this.parentTopicId,
    required this.createdAt,
  });

  factory TopicModel.fromJson(Map<String, dynamic> json) {
    return TopicModel(
      id: json['id']?.toString() ?? '',
      name: json['name'] as String,
      description: json['description'] as String?,
      iconUrl: json['icon_url'] as String?,
      parentTopicId: json['parent_topic_id']?.toString(),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'description': description,
      'icon_url': iconUrl,
      'parent_topic_id': parentTopicId,
    };
  }
}
