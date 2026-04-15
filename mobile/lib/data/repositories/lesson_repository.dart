import '../models/lesson_model.dart';
import '../../core/services/supabase_service.dart';

/// Repository xử lý CRUD bài học từ Supabase.
class LessonRepository {
  /// Lấy danh sách bài học đã duyệt (cho user khiếm thị).
  Future<List<LessonModel>> getApprovedLessons({
    int page = 0,
    int pageSize = 20,
    String? topicId,
  }) async {
    var query = SupabaseService.from('lessons')
        .select('*, profiles!lessons_creator_id_fkey(full_name, avatar_url), topics(name)')
        .eq('is_approved', true)
        .eq('is_hidden', false);

    if (topicId != null) {
      query = query.eq('topic_id', topicId);
    }

    final response = await query
        .order('created_at', ascending: false)
        .range(page * pageSize, (page + 1) * pageSize - 1);

    return (response as List).map((e) => LessonModel.fromJson(e)).toList();
  }

  /// Lấy bài học chờ duyệt (cho content_reviewer).
  Future<List<LessonModel>> getPendingLessons() async {
    final response = await SupabaseService.from('lessons')
        .select('*, profiles!lessons_creator_id_fkey(full_name, avatar_url), topics(name)')
        .eq('is_approved', false)
        .order('created_at', ascending: false);

    return (response as List).map((e) => LessonModel.fromJson(e)).toList();
  }

  /// Lấy bài học theo creator (trang cá nhân).
  Future<List<LessonModel>> getLessonsByCreator(String creatorId) async {
    final response = await SupabaseService.from('lessons')
        .select('*, topics(name)')
        .eq('creator_id', creatorId)
        .eq('is_approved', true)
        .eq('is_hidden', false)
        .order('created_at', ascending: false);

    return (response as List).map((e) => LessonModel.fromJson(e)).toList();
  }

  /// Lấy chi tiết 1 bài học.
  Future<LessonModel?> getLessonById(String lessonId) async {
    final response = await SupabaseService.from('lessons')
        .select('*, profiles!lessons_creator_id_fkey(full_name, avatar_url), topics(name)')
        .eq('id', lessonId)
        .maybeSingle();

    if (response == null) return null;
    return LessonModel.fromJson(response);
  }
}
