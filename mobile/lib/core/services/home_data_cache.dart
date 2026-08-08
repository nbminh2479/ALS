import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/models/topic_model.dart';

/// Singleton Service quản lý bộ nhớ đệm RAM & Local Storage cho Trang chủ
class HomeDataCache {
  HomeDataCache._();
  static final HomeDataCache instance = HomeDataCache._();

  static const String _topicsKey = 'cache_home_topics';
  static const String _continueKey = 'cache_home_continue_listening';
  static const String _lessonsKey = 'cache_home_lessons';

  List<TopicModel>? _topics;
  Map<String, dynamic>? _continueListeningLesson;
  List<Map<String, dynamic>>? _personalizedLessons;

  bool get hasData =>
      (_topics != null && _topics!.isNotEmpty) ||
      (_personalizedLessons != null && _personalizedLessons!.isNotEmpty);

  List<TopicModel>? get topics => _topics;
  Map<String, dynamic>? get continueListeningLesson => _continueListeningLesson;
  List<Map<String, dynamic>>? get personalizedLessons => _personalizedLessons;

  /// Nạp ngầm dữ liệu từ bộ nhớ cục bộ (SharedPreferences) khi khởi chạy App
  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final topicsStr = prefs.getString(_topicsKey);
      if (topicsStr != null && topicsStr.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(topicsStr);
        _topics = decoded
            .map((e) => TopicModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }

      final continueStr = prefs.getString(_continueKey);
      if (continueStr != null && continueStr.isNotEmpty) {
        _continueListeningLesson =
            Map<String, dynamic>.from(jsonDecode(continueStr) as Map);
      }

      final lessonsStr = prefs.getString(_lessonsKey);
      if (lessonsStr != null && lessonsStr.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(lessonsStr);
        _personalizedLessons = decoded
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      }
    } catch (e) {
      debugPrint('[HomeDataCache] Error loading from disk cache: $e');
    }
  }

  /// Cập nhật bộ nhớ đệm RAM & lưu ngầm xuống đĩa cứng
  Future<void> update({
    List<TopicModel>? topics,
    Map<String, dynamic>? continueListeningLesson,
    List<Map<String, dynamic>>? personalizedLessons,
  }) async {
    if (topics != null) _topics = topics;
    _continueListeningLesson = continueListeningLesson;
    if (personalizedLessons != null) _personalizedLessons = personalizedLessons;

    try {
      final prefs = await SharedPreferences.getInstance();

      if (topics != null) {
        final topicsJson = topics.map((t) => t.toJson()).toList();
        await prefs.setString(_topicsKey, jsonEncode(topicsJson));
      }

      if (continueListeningLesson != null) {
        await prefs.setString(_continueKey, jsonEncode(continueListeningLesson));
      } else {
        await prefs.remove(_continueKey);
      }

      if (personalizedLessons != null) {
        await prefs.setString(_lessonsKey, jsonEncode(personalizedLessons));
      }
    } catch (e) {
      debugPrint('[HomeDataCache] Error saving disk cache: $e');
    }
  }

  /// Cập nhật nhanh riêng bài nghe dở vào bộ nhớ RAM & đĩa cứng
  Future<void> updateContinueListening(Map<String, dynamic>? lesson) async {
    _continueListeningLesson = lesson;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (lesson != null) {
        await prefs.setString(_continueKey, jsonEncode(lesson));
      } else {
        await prefs.remove(_continueKey);
      }
    } catch (e) {
      debugPrint('[HomeDataCache] Error saving continue listening cache: $e');
    }
  }
}
