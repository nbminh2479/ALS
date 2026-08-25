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
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Không có tiêu đề',
      description: json['description']?.toString(),
      audioUrl: json['audio_url']?.toString() ?? '',
      durationSeconds: (json['duration_seconds'] as num?)?.toInt() ?? 0,
      topicId: json['topic_id']?.toString() ?? '',
      creatorId: json['creator_id']?.toString() ?? '',
      isApproved: json['is_approved'] as bool? ?? false,
      approvedBy: json['approved_by']?.toString(),
      approvedAt: json['approved_at'] != null
          ? DateTime.tryParse(json['approved_at'].toString())
          : null,
      isHidden: json['is_hidden'] as bool? ?? false,
      allowComments: json['allow_comments'] as bool? ?? true,
      allowSkipQuiz: (json['allow_skip_quiz'] as bool?) ??
          (json['auto_reply_config'] is Map
              ? ((json['auto_reply_config'] as Map)['allow_skip_quiz'] as bool? ?? false)
              : false),
      isCommunityOnly: json['is_community_only'] as bool? ?? false,
      isSeekDisabled: json['is_seek_disabled'] as bool? ?? false,
      listenCount: (json['listen_count'] as num?)?.toInt() ?? 0,
      avgRating: (json['avg_rating'] as num?)?.toDouble() ?? 0.0,
      ratingCount: (json['rating_count'] as num?)?.toInt() ?? 0,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      // Joined data from profiles/topics
      creatorName: json['profiles']?['full_name']?.toString(),
      creatorAvatarUrl: json['profiles']?['avatar_url']?.toString(),
      topicName: json['topics']?['name']?.toString(),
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
