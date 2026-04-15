/// Data model cho Comment — map từ bảng comments (nested replies).
class CommentModel {
  final String id;
  final String lessonId;
  final String userId;
  final String? parentCommentId;
  final String content;
  final bool isDeleted;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Joined
  final String? userName;
  final String? userAvatarUrl;
  final List<CommentModel>? replies;

  CommentModel({
    required this.id,
    required this.lessonId,
    required this.userId,
    this.parentCommentId,
    required this.content,
    this.isDeleted = false,
    required this.createdAt,
    required this.updatedAt,
    this.userName,
    this.userAvatarUrl,
    this.replies,
  });

  factory CommentModel.fromJson(Map<String, dynamic> json) {
    return CommentModel(
      id: json['id'] as String,
      lessonId: json['lesson_id'] as String,
      userId: json['user_id'] as String,
      parentCommentId: json['parent_comment_id'] as String?,
      content: json['content'] as String,
      isDeleted: json['is_deleted'] as bool? ?? false,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      userName: json['profiles']?['full_name'] as String?,
      userAvatarUrl: json['profiles']?['avatar_url'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'lesson_id': lessonId,
      'user_id': userId,
      'parent_comment_id': parentCommentId,
      'content': content,
    };
  }
}
