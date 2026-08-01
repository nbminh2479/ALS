/// Data model cho Quiz Question + Quiz Attempt.

class QuizQuestionModel {
  final String id;
  final String lessonId;
  final String questionText;
  final List<String> options;
  final int correctOptionIndex;
  final int orderIndex;
  final DateTime createdAt;

  QuizQuestionModel({
    required this.id,
    required this.lessonId,
    required this.questionText,
    required this.options,
    required this.correctOptionIndex,
    this.orderIndex = 0,
    required this.createdAt,
  });

  factory QuizQuestionModel.fromJson(Map<String, dynamic> json) {
    return QuizQuestionModel(
      id: json['id'] as String,
      lessonId: json['lesson_id'] as String,
      questionText: json['question_text'] as String,
      options: List<String>.from(json['options'] as List),
      correctOptionIndex: json['correct_option_index'] as int,
      orderIndex: json['order_index'] as int? ?? 0,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'lesson_id': lessonId,
      'question_text': questionText,
      'options': options,
      'correct_option_index': correctOptionIndex,
      'order_index': orderIndex,
    };
  }
}

class QuizAttemptModel {
  final String id;
  final String userId;
  final String questionId;
  final String lessonId;
  final int selectedOptionIndex;
  final bool isCorrect;
  final DateTime createdAt;

  QuizAttemptModel({
    required this.id,
    required this.userId,
    required this.questionId,
    required this.lessonId,
    required this.selectedOptionIndex,
    required this.isCorrect,
    required this.createdAt,
  });

  factory QuizAttemptModel.fromJson(Map<String, dynamic> json) {
    return QuizAttemptModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      questionId: json['question_id'] as String,
      lessonId: json['lesson_id'] as String,
      selectedOptionIndex: json['selected_option_index'] as int,
      isCorrect: json['is_correct'] as bool,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'question_id': questionId,
      'lesson_id': lessonId,
      'selected_option_index': selectedOptionIndex,
      'is_correct': isCorrect,
    };
  }
}
