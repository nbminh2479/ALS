import 'package:flutter/foundation.dart';
import '../models/quiz_question_model.dart';
import '../../core/services/supabase_service.dart';

class QuizRepository {
  /// Lấy danh sách tất cả các câu hỏi kiểm tra đính kèm bài học.
  Future<List<QuizQuestionModel>> getQuizQuestionsForLesson(String lessonId) async {
    try {
      final response = await SupabaseService.from('quiz_questions')
          .select('*')
          .eq('lesson_id', lessonId)
          .order('order_index', ascending: true);

      return (response as List)
          .map((e) => QuizQuestionModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (error) {
      debugPrint('Error fetching quiz questions for lesson $lessonId: $error');
      return [];
    }
  }

  /// Ghi nhận kết quả làm câu hỏi trắc nghiệm của người dùng vào CSDL Supabase.
  Future<bool> submitQuizAttempt({
    required String questionId,
    required String lessonId,
    required int selectedOptionIndex,
    required bool isCorrect,
  }) async {
    try {
      final userId = SupabaseService.currentUserId;
      if (userId == null) return false;

      await SupabaseService.from('quiz_attempts').insert({
        'user_id': userId,
        'question_id': questionId,
        'lesson_id': lessonId,
        'selected_option_index': selectedOptionIndex,
        'is_correct': isCorrect,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      return true;
    } catch (error) {
      debugPrint('Error submitting quiz attempt: $error');
      return false;
    }
  }
}
