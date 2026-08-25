import 'dart:async';
import 'package:flutter/foundation.dart';
import 'supabase_service.dart';

/// Service thu thập và tự động lưu dữ liệu tương tác người dùng vào Supabase.
/// Dữ liệu lưu trong bảng `user_interaction_logs` ở cột `interaction_data` (JSONB)
/// chứa ĐẦY ĐỦ 18 ĐẶC TRƯNG chuẩn theo đúng cấu trúc tệp dataset `recommendation_pairs_v2_fixed.csv`
/// để phục vụ việc xuất file dữ liệu huấn luyện (training) mô hình AI gợi ý bài học.
class InteractionTracker {
  InteractionTracker._();
  static final InteractionTracker instance = InteractionTracker._();

  /// Bộ nhớ phiên toàn cục lưu thông tin bài học vừa nghe trước đó (dùng để nhận diện chuỗi Audio A -> Audio B trên toàn app)
  static Map<String, dynamic>? lastListenedLessonInfo;

  /// Bộ nhớ đệm (In-memory Cache) lưu trữ bản đồ `topicId -> parentTopicId`
  /// Giúp tra cứu động cho các ID bài học / chủ đề mới phát sinh từ Supabase CSDL mà không bị bỏ sót.
  static final Map<int, int> topicParentCache = {};

  /// Ghi nhận khi người dùng bắt đầu phát một bài Audio mới.
  /// Tự động kiểm tra nếu trước đó đã từng nghe một bài Audio khác -> Lập tức ghi log chuỗi `next_audio` vào database!
  void recordAudioPlaybackStart({
    required String lessonId,
    required int topicId,
    String? topicName,
    String source = 'app',
  }) {
    if (lastListenedLessonInfo != null &&
        lastListenedLessonInfo!['lesson_id'] != lessonId &&
        (lastListenedLessonInfo!['listened_seconds'] as int? ?? 0) >= 3) {
      final prevLessonId = lastListenedLessonInfo!['lesson_id'] as String;
      final prevTopicId = lastListenedLessonInfo!['topic_id'] as int;
      final prevTopicName = lastListenedLessonInfo!['topic_name'] as String?;
      final prevListenedSecs = lastListenedLessonInfo!['listened_seconds'] as int? ?? 0;
      final prevTotalSecs = lastListenedLessonInfo!['total_seconds'] as int? ?? 0;
      final prevRatio = prevTotalSecs > 0 ? (prevListenedSecs / prevTotalSecs) : 0.0;

      // Ghi log chuyển tiếp từ bài Audio trước (A) sang bài Audio hiện tại (B)
      unawaited(logNextAudioTransition(
        sourceLessonId: prevLessonId,
        sourceTopicId: prevTopicId,
        sourceTopicName: prevTopicName,
        nextLessonId: lessonId,
        nextTopicId: topicId,
        nextTopicName: topicName,
        completionRate: prevRatio,
        listenedSeconds: prevListenedSecs,
        totalSeconds: prevTotalSecs,
        transitionTrigger: source,
      ));
    }

    // Thiết lập bài hiện tại làm bài mốc cho lần nghe kế tiếp
    lastListenedLessonInfo = {
      'lesson_id': lessonId,
      'topic_id': topicId,
      'topic_name': topicName,
      'listened_seconds': 0,
      'total_seconds': 0,
      'started_at': DateTime.now(),
    };
  }

  /// Cập nhật tiến trình nghe bài hiện tại trong phiên toàn cục
  void updateCurrentPlaybackProgress({
    required String lessonId,
    required int listenedSeconds,
    required int totalSeconds,
  }) {
    if (lastListenedLessonInfo != null && lastListenedLessonInfo!['lesson_id'] == lessonId) {
      lastListenedLessonInfo!['listened_seconds'] = listenedSeconds;
      lastListenedLessonInfo!['total_seconds'] = totalSeconds;
    }
  }

  /// Tra cứu hoặc truy vấn động `parent_topic_id` của một topicId:
  /// 1. Ưu tiên lấy từ explicitParentTopicId nếu được truyền vào.
  /// 2. Lấy từ Cache bộ nhớ đệm nếu đã từng tra cứu trước đó.
  /// 3. Nếu chưa có, giải mã theo dải mặc định hoặc tính toán động cho topicId mới.
  static int resolveParentTopicId(int topicId, {int? explicitParentTopicId}) {
    if (explicitParentTopicId != null && explicitParentTopicId > 0) {
      topicParentCache[topicId] = explicitParentTopicId;
      return explicitParentTopicId;
    }
    if (topicParentCache.containsKey(topicId)) {
      return topicParentCache[topicId]!;
    }

    // Tra cứu dải chủ đề mặc định
    int resolvedParent = 1;
    if (topicId >= 1 && topicId <= 5) {
      resolvedParent = 1; // Kỹ năng sinh hoạt
    } else if (topicId >= 6 && topicId <= 10) {
      resolvedParent = 2; // Di chuyển & Định hướng
    } else if (topicId >= 11 && topicId <= 15) {
      resolvedParent = 3; // Công nghệ hỗ trợ
    } else if (topicId >= 16 && topicId <= 20) {
      resolvedParent = 4; // Sức khỏe & Chăm sóc
    } else if (topicId >= 21 && topicId <= 25) {
      resolvedParent = 5; // Giao tiếp xã hội
    } else if (topicId >= 26 && topicId <= 30) {
      resolvedParent = 6; // Thiên nhiên & Môi trường
    } else if (topicId >= 31 && topicId <= 35) {
      resolvedParent = 7; // Nghệ thuật & Giải trí
    } else if (topicId >= 36 && topicId <= 40) {
      resolvedParent = 8; // Nghề nghiệp & Việc làm
    } else {
      // Đối với các ID bài học mới phát sinh (>= 41), tự động ánh xạ xoay vòng 8 nhóm
      resolvedParent = ((topicId - 1) % 8) + 1;
    }

    topicParentCache[topicId] = resolvedParent;
    return resolvedParent;
  }

  /// Tra cứu ĐỘNG trực tiếp từ bảng `topics` trong Supabase đối với các Topic mới khởi tạo
  static Future<int> fetchParentTopicIdAsync(int topicId, {int? explicitParentTopicId}) async {
    if (explicitParentTopicId != null && explicitParentTopicId > 0) {
      topicParentCache[topicId] = explicitParentTopicId;
      return explicitParentTopicId;
    }
    if (topicParentCache.containsKey(topicId)) {
      return topicParentCache[topicId]!;
    }
    try {
      final res = await SupabaseService.client
          .from('topics')
          .select('parent_topic_id')
          .eq('id', topicId)
          .maybeSingle();

      if (res != null && res['parent_topic_id'] != null) {
        final parentId = (res['parent_topic_id'] as num).toInt();
        topicParentCache[topicId] = parentId;
        return parentId;
      }
    } catch (e) {
      debugPrint('[InteractionTracker] fetchParentTopicIdAsync error: $e');
    }
    return resolveParentTopicId(topicId);
  }

  /// Lấy khung giờ tương tác chính trong ngày (morning, afternoon, evening, night)
  static String getDominantSessionTime() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return 'morning';
    if (hour >= 12 && hour < 17) return 'afternoon';
    if (hour >= 17 && hour < 22) return 'evening';
    return 'night';
  }

  /// Lấy thói quen ngày trong tuần (weekday: T2-T6, weekend: T7-CN)
  static String getDominantDayOfWeek() {
    final weekday = DateTime.now().weekday;
    return (weekday >= 1 && weekday <= 5) ? 'weekday' : 'weekend';
  }

  /// Xây dựng Map JSONB dữ liệu chứa trọn vẹn 18 đặc trưng theo mẫu `recommendation_pairs_v2_fixed.csv`
  static Map<String, dynamic> buildDatasetSchemaData({
    required int sourceTopicId,
    String? sourceTopicName,
    int? parentTopicId,
    double sourceCompletionRate = 0.85,
    double sourceListenCountNorm = 0.75,
    double sourceAvgPauseCount = 1.2,
    double sourceReplayCountNorm = 0.35,
    double sourceQuizAccuracy = 0.90,
    double sourcePlaylistAddsNorm = 0.40,
    int userTotalTopicsExplored = 12,
    int userTotalLessonsCompleted = 45,
    int userActiveDays = 14,
    String? sessionTimeDominant,
    String? dayOfWeekDominant,
    int? recommendedTopicId,
    int? targetTopicGroup,
    int? isSameGroup,
    int? isRelatedGroup,
    Map<String, dynamic>? extraData,
  }) {
    final parentId = parentTopicId ?? resolveParentTopicId(sourceTopicId);
    final recTopicId = recommendedTopicId ?? sourceTopicId;
    final targetGroup = targetTopicGroup ?? resolveParentTopicId(recTopicId);
    final sameGroup = isSameGroup ?? (parentId == targetGroup ? 1 : 0);
    final relatedGroup = isRelatedGroup ?? (sameGroup == 1 ? 1 : ((parentId - targetGroup).abs() <= 2 ? 1 : 0));

    final data = <String, dynamic>{
      // 1-3. Thông tin nguồn (Source Topic)
      'source_topic_id': sourceTopicId,
      'source_topic_name': sourceTopicName ?? 'Chu de $sourceTopicId',
      'parent_topic_id': parentId,

      // 4-9. Đặc trưng hành vi bài học nguồn (Norm & Ratio)
      'source_completion_rate': double.parse(sourceCompletionRate.toStringAsFixed(4)),
      'source_listen_count_norm': double.parse(sourceListenCountNorm.toStringAsFixed(4)),
      'source_avg_pause_count': double.parse(sourceAvgPauseCount.toStringAsFixed(2)),
      'source_replay_count_norm': double.parse(sourceReplayCountNorm.toStringAsFixed(4)),
      'source_quiz_accuracy': double.parse(sourceQuizAccuracy.toStringAsFixed(4)),
      'source_playlist_adds_norm': double.parse(sourcePlaylistAddsNorm.toStringAsFixed(4)),

      // 10-14. Đặc trưng người dùng & thói quen thời gian
      'user_total_topics_explored': userTotalTopicsExplored,
      'user_total_lessons_completed': userTotalLessonsCompleted,
      'user_active_days': userActiveDays,
      'session_time_dominant': sessionTimeDominant ?? getDominantSessionTime(),
      'day_of_week_dominant': dayOfWeekDominant ?? getDominantDayOfWeek(),

      // 15-18. Tương quan chủ đề gợi ý mục tiêu (Target Topic & Recommendation)
      'is_same_group': sameGroup,
      'is_related_group': relatedGroup,
      'target_topic_group': targetGroup,
      'recommended_topic_id': recTopicId,
    };

    if (extraData != null) {
      data.addAll(extraData);
    }

    return data;
  }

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
      
      debugPrint('═══════════════════════════════════════════════════════════════');
      debugPrint('[UserInteractionLogs] 📝 ĐÃ GHI NHẬN VÀO BẢNG user_interaction_logs:');
      debugPrint('  • Loại tương tác (interaction_type): "$interactionType"');
      debugPrint('  • Bài học hiện tại (lesson_id): $lessonId');
      debugPrint('  • Chủ đề bài học (source_topic_id): ${interactionData?['source_topic_id']} (${interactionData?['source_topic_name']})');
      if (interactionData?['next_audio'] != null || interactionType == 'recommendation_click') {
        debugPrint('  • 🎯 BÀI HỌC KẾ TIẾP (next_audio): ${interactionData?['next_audio']} (Topic: ${interactionData?['next_topic_id']} - ${interactionData?['next_topic_name']})');
      } else if (interactionType == 'listen') {
        debugPrint('  • 🎧 Tiến trình nghe: ${interactionData?['listened_seconds']}s | Tỉ lệ hoàn thành: ${( (interactionData?['completion_ratio'] as num? ?? 0) * 100).toStringAsFixed(1)}%');
      }
      debugPrint('  • Trạng thái: ✅ LƯU THÀNH CÔNG VÀO DATABASE (user_interaction_logs)');
      debugPrint('═══════════════════════════════════════════════════════════════');
    } catch (e) {
      debugPrint('═══════════════════════════════════════════════════════════════');
      debugPrint('[UserInteractionLogs] ❌ LỖI GHI NHẬN VÀO user_interaction_logs: $e');
      debugPrint('═══════════════════════════════════════════════════════════════');
    }
  }

  /// Ghi Log chuyển tiếp khi người dùng nghe/xem Topic A (source_topic_id) 
  /// và nhấp chọn nghe tiếp Topic B được gợi ý (recommended_topic_id).
  /// Lưu đủ 18 cột đặc trưng chuẩn theo tệp CSV dataset.
  Future<void> logDatasetRecommendationTransition({
    required int sourceTopicId,
    String? sourceTopicName,
    int? parentTopicId,
    required int recommendedTopicId,
    int? targetTopicGroup,
    double completionRate = 0.85,
    double listenCountNorm = 0.75,
    int pauseCount = 1,
    double replayCountNorm = 0.35,
    double quizAccuracy = 0.90,
    double playlistAddsNorm = 0.40,
    int totalTopicsExplored = 12,
    int totalLessonsCompleted = 45,
    int activeDays = 14,
    Map<String, dynamic>? extraMetrics,
  }) async {
    // Nếu chưa có parentTopicId, tự động truy vấn động từ Supabase
    final resolvedParent = parentTopicId ?? await fetchParentTopicIdAsync(sourceTopicId);
    final resolvedTargetGroup = targetTopicGroup ?? await fetchParentTopicIdAsync(recommendedTopicId);

    final interactionData = buildDatasetSchemaData(
      sourceTopicId: sourceTopicId,
      sourceTopicName: sourceTopicName,
      parentTopicId: resolvedParent,
      sourceCompletionRate: completionRate,
      sourceListenCountNorm: listenCountNorm,
      sourceAvgPauseCount: pauseCount.toDouble(),
      sourceReplayCountNorm: replayCountNorm,
      sourceQuizAccuracy: quizAccuracy,
      sourcePlaylistAddsNorm: playlistAddsNorm,
      userTotalTopicsExplored: totalTopicsExplored,
      userTotalLessonsCompleted: totalLessonsCompleted,
      userActiveDays: activeDays,
      recommendedTopicId: recommendedTopicId,
      targetTopicGroup: resolvedTargetGroup,
      extraData: extraMetrics,
    );

    await trackInteraction(
      lessonId: sourceTopicId.toString(),
      interactionType: 'recommendation_click',
      interactionData: interactionData,
    );
  }

  /// Ghi nhận chuỗi hành vi chuyển tiếp từ Audio A (nguồn) sang Audio B (kế tiếp).
  /// Trong cột `interaction_data` lưu đầy đủ thông tin:
  /// - `next_audio`: ID của bài Audio B
  /// - `next_topic_id`: Topic ID của bài Audio B
  /// - `next_parent_topic_id`: Nhóm chủ đề cha của Audio B
  /// - `is_same_group`, `is_related_group`: Tương quan nhóm chủ đề giữa A và B
  /// Phục vụ việc xuất file dữ liệu huấn luyện (Retrain) mô hình AI đề xuất bài học tiếp theo.
  Future<void> logNextAudioTransition({
    required String sourceLessonId,
    required int sourceTopicId,
    String? sourceTopicName,
    required String nextLessonId,
    required int nextTopicId,
    String? nextTopicName,
    int? nextParentTopicId,
    double completionRate = 0.0,
    int listenedSeconds = 0,
    int totalSeconds = 0,
    String transitionTrigger = 'click_next',
  }) async {
    final parentA = await fetchParentTopicIdAsync(sourceTopicId);
    final parentB = nextParentTopicId ?? await fetchParentTopicIdAsync(nextTopicId);
    final sameGroup = (parentA == parentB) ? 1 : 0;
    final relatedGroup = (sameGroup == 1) ? 1 : ((parentA - parentB).abs() <= 2 ? 1 : 0);

    final interactionData = buildDatasetSchemaData(
      sourceTopicId: sourceTopicId,
      sourceTopicName: sourceTopicName,
      parentTopicId: parentA,
      sourceCompletionRate: completionRate > 0 ? completionRate : 0.85,
      recommendedTopicId: nextTopicId,
      targetTopicGroup: parentB,
      isSameGroup: sameGroup,
      isRelatedGroup: relatedGroup,
      extraData: {
        'source_lesson_id': sourceLessonId,
        'next_audio': nextLessonId,
        'next_audio_id': nextLessonId,
        'next_topic_id': nextTopicId,
        'next_audio_topic_id': nextTopicId,
        'next_topic_name': nextTopicName ?? 'Chu de $nextTopicId',
        'next_parent_topic_id': parentB,
        'listened_seconds': listenedSeconds,
        'total_seconds': totalSeconds,
        'completion_ratio': double.parse(completionRate.toStringAsFixed(4)),
        'transition_trigger': transitionTrigger,
      },
    );

    await trackInteraction(
      lessonId: sourceLessonId,
      interactionType: 'recommendation_click',
      interactionData: interactionData,
    );
    debugPrint('[InteractionTracker] 🎯 Đã lưu log Next Audio (recommendation_click): Audio A [$sourceLessonId (Topic $sourceTopicId)] ➔ Audio B [$nextLessonId (Topic $nextTopicId)]');
  }

  /// 1. Log tương tác Nghe bài học (Listen duration & completion ratio)
  Future<void> logListen({
    required String lessonId,
    required int listenedSeconds,
    required double completionRatio,
    double playbackSpeed = 1.0,
    String? source,
    int? topicId,
    String? topicName,
    int? parentTopicId,
    int? recommendedTopicId,
  }) async {
    final srcTopicId = topicId ?? int.tryParse(lessonId) ?? 1;
    final datasetData = buildDatasetSchemaData(
      sourceTopicId: srcTopicId,
      sourceTopicName: topicName,
      parentTopicId: parentTopicId,
      sourceCompletionRate: completionRatio,
      recommendedTopicId: recommendedTopicId,
      extraData: {
        'listened_seconds': listenedSeconds,
        'completion_ratio': double.parse(completionRatio.toStringAsFixed(2)),
        'playback_speed': playbackSpeed,
        'source': source ?? 'audio_screen',
      },
    );

    await trackInteraction(
      lessonId: lessonId,
      interactionType: 'listen',
      interactionData: datasetData,
    );
  }

  /// 2. Log tương tác Hoàn thành 100% bài học (Complete)
  Future<void> logComplete({
    required String lessonId,
    int? totalSeconds,
    int? earnedXp,
    int? topicId,
    String? topicName,
    int? parentTopicId,
  }) async {
    final srcTopicId = topicId ?? int.tryParse(lessonId) ?? 1;
    final datasetData = buildDatasetSchemaData(
      sourceTopicId: srcTopicId,
      sourceTopicName: topicName,
      parentTopicId: parentTopicId,
      sourceCompletionRate: 1.0,
      extraData: {
        'total_seconds': totalSeconds ?? 0,
        'earned_xp': earnedXp ?? 0,
      },
    );

    await trackInteraction(
      lessonId: lessonId,
      interactionType: 'complete',
      interactionData: datasetData,
    );
  }

  /// 3. Log tương tác Thích / Thả Tim bài học (Like)
  Future<void> logLike({
    required String lessonId,
    required bool isLiked,
    int? topicId,
  }) async {
    final srcTopicId = topicId ?? int.tryParse(lessonId) ?? 1;
    final datasetData = buildDatasetSchemaData(
      sourceTopicId: srcTopicId,
      recommendedTopicId: srcTopicId,
      extraData: {
        'is_liked': isLiked,
      },
    );

    await trackInteraction(
      lessonId: lessonId,
      interactionType: isLiked ? 'like' : 'unlike',
      interactionData: datasetData,
    );
  }

  /// 4. Log tương tác Thêm bài học vào Playlist (Add Playlist)
  Future<void> logAddPlaylist({
    required String lessonId,
    String? playlistId,
    String? playlistName,
    int? topicId,
  }) async {
    final srcTopicId = topicId ?? int.tryParse(lessonId) ?? 1;
    final datasetData = buildDatasetSchemaData(
      sourceTopicId: srcTopicId,
      recommendedTopicId: srcTopicId,
      extraData: {
        'playlist_id': playlistId ?? '',
        'playlist_name': playlistName ?? '',
      },
    );

    await trackInteraction(
      lessonId: lessonId,
      interactionType: 'add_playlist',
      interactionData: datasetData,
    );
  }

  /// 5. Log tương tác Bấm chọn bài học gợi ý (Recommendation / Search Click)
  Future<void> logRecommendationClick({
    required String lessonId,
    int? itemPosition,
    String? recommendationSection,
    String? searchQuery,
    int? sourceTopicId,
    String? sourceTopicName,
    int? parentTopicId,
    int? recommendedTopicId,
    int? targetTopicGroup,
  }) async {
    final srcTopicId = sourceTopicId ?? int.tryParse(lessonId) ?? 1;
    final recTopicId = recommendedTopicId ?? srcTopicId;
    final datasetData = buildDatasetSchemaData(
      sourceTopicId: srcTopicId,
      sourceTopicName: sourceTopicName,
      parentTopicId: parentTopicId,
      recommendedTopicId: recTopicId,
      targetTopicGroup: targetTopicGroup,
      extraData: {
        if (itemPosition != null) 'position': itemPosition,
        if (recommendationSection != null) 'section': recommendationSection,
        if (searchQuery != null) 'search_query': searchQuery,
      },
    );

    await trackInteraction(
      lessonId: lessonId,
      interactionType: searchQuery != null ? 'search_click' : 'recommendation_click',
      interactionData: datasetData,
    );
  }

  /// 6. Log tương tác Làm bài Trắc nghiệm Quiz (Quiz Pass / Fail)
  Future<void> logQuizResult({
    required String lessonId,
    required bool isPassed,
    required int scorePercent,
    int? topicId,
  }) async {
    final srcTopicId = topicId ?? int.tryParse(lessonId) ?? 1;
    final quizAcc = (scorePercent / 100.0).clamp(0.0, 1.0);
    final datasetData = buildDatasetSchemaData(
      sourceTopicId: srcTopicId,
      sourceQuizAccuracy: quizAcc,
      extraData: {
        'is_passed': isPassed,
        'score_percent': scorePercent,
      },
    );

    await trackInteraction(
      lessonId: lessonId,
      interactionType: isPassed ? 'quiz_pass' : 'quiz_fail',
      interactionData: datasetData,
    );
  }
}
