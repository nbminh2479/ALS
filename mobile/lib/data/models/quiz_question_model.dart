import 'dart:convert';

class QuizQuestionModel {
  const QuizQuestionModel({
    required this.id,
    required this.lessonId,
    required this.questionText,
    required this.options,
    required this.correctOptionIndex,
    this.timestampSeconds,
    this.orderIndex = 0,
  });

  factory QuizQuestionModel.fromJson(Map<String, dynamic> json) {
    List<String> parsedOptions = [];
    final rawOptions = json['options'];
    if (rawOptions is List) {
      parsedOptions = rawOptions.map((e) => e.toString()).toList();
    } else if (rawOptions is String) {
      try {
        final decoded = jsonDecode(rawOptions);
        if (decoded is List) {
          parsedOptions = decoded.map((e) => e.toString()).toList();
        } else {
          parsedOptions = [rawOptions];
        }
      } catch (_) {
        parsedOptions = [rawOptions];
      }
    }

    return QuizQuestionModel(
      id: json['id']?.toString() ?? '',
      lessonId: json['lesson_id']?.toString() ?? '',
      questionText: json['question_text']?.toString() ?? 'Câu hỏi kiểm tra',
      options: parsedOptions,
      correctOptionIndex: (json['correct_option_index'] as num?)?.toInt() ?? 0,
      timestampSeconds: (json['timestamp_seconds'] as num?)?.toInt(),
      orderIndex: (json['order_index'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;
  final String lessonId;
  final String questionText;
  final List<String> options;
  final int correctOptionIndex;
  final int? timestampSeconds;
  final int orderIndex;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'lesson_id': lessonId,
      'question_text': questionText,
      'options': options,
      'correct_option_index': correctOptionIndex,
      'timestamp_seconds': timestampSeconds,
      'order_index': orderIndex,
    };
  }
}
