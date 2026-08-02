/// Data model cho Lesson — map từ bảng lessons trong Supabase.
class LessonModel {
  final String id;
  final String title;
  final String? description;
  final String audioUrl;
  final int durationSeconds;
  final String topicId;
  final String creatorId;
  final bool isApproved;
  final String? approvedBy;
  final DateTime? approvedAt;
  final bool isHidden;
  final bool allowComments;
  final bool allowSkipQuiz;
  final bool isCommunityOnly;
  final bool isSeekDisabled;
  final int listenCount;
  final double avgRating;
  final int ratingCount;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Joined fields
  final String? creatorName;
  final String? creatorAvatarUrl;
  final String? topicName;

  LessonModel({
    required this.id,
    required this.title,
    this.description,
    required this.audioUrl,
    required this.durationSeconds,
    required this.topicId,
    required this.creatorId,
    this.isApproved = false,
    this.approvedBy,
    this.approvedAt,
    this.isHidden = false,
    this.allowComments = true,
    this.allowSkipQuiz = false,
    this.isCommunityOnly = false,
    this.isSeekDisabled = false,
    this.listenCount = 0,
    this.avgRating = 0.0,
    this.ratingCount = 0,
    required this.createdAt,
    required this.updatedAt,
    this.creatorName,
    this.creatorAvatarUrl,
    this.topicName,
  });

  factory LessonModel.fromJson(Map<String, dynamic> json) {
    return LessonModel(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String?,
      audioUrl: json['audio_url'] as String,
      durationSeconds: json['duration_seconds'] as int? ?? 0,
      topicId: json['topic_id']?.toString() ?? '',
      creatorId: json['creator_id'] as String,
      isApproved: json['is_approved'] as bool? ?? false,
      approvedBy: json['approved_by'] as String?,
      approvedAt: json['approved_at'] != null
          ? DateTime.parse(json['approved_at'] as String)
          : null,
      isHidden: json['is_hidden'] as bool? ?? false,
      allowComments: json['allow_comments'] as bool? ?? true,
      allowSkipQuiz: json['allow_skip_quiz'] as bool? ?? false,
      isCommunityOnly: json['is_community_only'] as bool? ?? false,
      isSeekDisabled: json['is_seek_disabled'] as bool? ?? false,
      listenCount: json['listen_count'] as int? ?? 0,
      avgRating: (json['avg_rating'] as num?)?.toDouble() ?? 0.0,
      ratingCount: json['rating_count'] as int? ?? 0,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      // Joined data from profiles/topics
      creatorName: json['profiles']?['full_name'] as String?,
      creatorAvatarUrl: json['profiles']?['avatar_url'] as String?,
      topicName: json['topics']?['name'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'description': description,
      'audio_url': audioUrl,
      'duration_seconds': durationSeconds,
      'topic_id': topicId,
      'creator_id': creatorId,
      'is_hidden': isHidden,
      'allow_comments': allowComments,
      'allow_skip_quiz': allowSkipQuiz,
    };
  }
}
