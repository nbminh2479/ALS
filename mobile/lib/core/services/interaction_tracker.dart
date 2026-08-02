import 'package:flutter/foundation.dart';
import 'supabase_service.dart';

/// Service thu thập và tự động lưu dữ liệu tương tác người dùng vào Supabase.
/// Dữ liệu này được bảng `user_interaction_logs` lưu trữ làm tập dữ liệu (dataset)
/// để huấn luyện (training) mô hình AI gợi ý bài học (Decision Tree / Recommendation Algorithm).
class InteractionTracker {
  InteractionTracker._();
  static final InteractionTracker instance = InteractionTracker._();

  /// Đẩy 1 bản ghi tương tác người dùng vào bảng `user_interaction_logs`
  Future<void> trackInteraction({
    required String lessonId,
    required String interactionType,
    Map<String, dynamic>? interactionData,
    String? userId,
  }) async {
    try {
      final uid = userId ?? SupabaseService.currentUserId;
      if (uid == null || uid.isEmpty || lessonId.isEmpty) {
        debugPrint('[InteractionTracker] Skip tracking: missing userId or lessonId');
        return;
      }

      final payload = {
        'user_id': uid,
        'lesson_id': lessonId,
        'interaction_type': interactionType,
        'interaction_data': interactionData ?? {},
        'created_at': DateTime.now().toUtc().toIso8601String(),
      };

      await SupabaseService.client.from('user_interaction_logs').insert(payload);
      debugPrint('[InteractionTracker] Successfully logged "$interactionType" for lesson $lessonId');
    } catch (e) {
      debugPrint('[InteractionTracker] Error recording interaction: $e');
    }
  }

  /// 1. Log tương tác Nghe bài học (Listen duration & completion ratio)
  Future<void> logListen({
    required String lessonId,
    required int listenedSeconds,
    required double completionRatio,
    double playbackSpeed = 1.0,
    String? source,
  }) async {
    await trackInteraction(
      lessonId: lessonId,
      interactionType: 'listen',
      interactionData: {
        'listened_seconds': listenedSeconds,
        'completion_ratio': double.parse(completionRatio.toStringAsFixed(2)),
        'playback_speed': playbackSpeed,
        'source': source ?? 'audio_screen',
      },
    );
  }

  /// 2. Log tương tác Hoàn thành 100% bài học (Complete)
  Future<void> logComplete({
    required String lessonId,
    int? totalSeconds,
    int? earnedXp,
  }) async {
    await trackInteraction(
      lessonId: lessonId,
      interactionType: 'complete',
      interactionData: {
        'total_seconds': totalSeconds ?? 0,
        'earned_xp': earnedXp ?? 0,
      },
    );
  }

  /// 3. Log tương tác Thích / Thả Tim bài học (Like)
  Future<void> logLike({
    required String lessonId,
    required bool isLiked,
  }) async {
    await trackInteraction(
      lessonId: lessonId,
      interactionType: isLiked ? 'like' : 'unlike',
      interactionData: {
        'is_liked': isLiked,
      },
    );
  }

  /// 4. Log tương tác Thêm bài học vào Playlist (Add Playlist)
  Future<void> logAddPlaylist({
    required String lessonId,
    String? playlistId,
    String? playlistName,
  }) async {
    await trackInteraction(
      lessonId: lessonId,
      interactionType: 'add_playlist',
      interactionData: {
        'playlist_id': playlistId ?? '',
        'playlist_name': playlistName ?? '',
      },
    );
  }

  /// 5. Log tương tác Bấm chọn bài học gợi ý từ Trang Chủ (Recommendation / Search Click)
  Future<void> logRecommendationClick({
    required String lessonId,
    int? itemPosition,
    String? recommendationSection,
    String? searchQuery,
  }) async {
    await trackInteraction(
      lessonId: lessonId,
      interactionType: searchQuery != null ? 'search_click' : 'recommendation_click',
      interactionData: {
        if (itemPosition != null) 'position': itemPosition,
        if (recommendationSection != null) 'section': recommendationSection,
        if (searchQuery != null) 'search_query': searchQuery,
      },
    );
  }

  /// 6. Log tương tác Làm bài Trắc nghiệm Quiz (Quiz Pass / Fail)
  Future<void> logQuizResult({
    required String lessonId,
    required bool isPassed,
    required int scorePercent,
  }) async {
    await trackInteraction(
      lessonId: lessonId,
      interactionType: isPassed ? 'quiz_pass' : 'quiz_fail',
      interactionData: {
        'is_passed': isPassed,
        'score_percent': scorePercent,
      },
    );
  }
}
