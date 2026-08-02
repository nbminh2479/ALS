import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Service quản lý trạng thái Hướng dẫn sử dụng lần đầu (Onboarding).
class OnboardingService {
  static const String _keyHasCompletedOnboarding = 'has_completed_onboarding';

  /// Kiểm tra xem người dùng đã từng xem / hoàn thành hướng dẫn lần đầu chưa.
  static Future<bool> hasCompletedOnboarding() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyHasCompletedOnboarding) ?? false;
    } catch (e) {
      debugPrint('[OnboardingService] Error checking status: $e');
      return false;
    }
  }

  /// Đánh dấu đã hoàn thành hoặc bỏ qua hướng dẫn lần đầu.
  static Future<void> markCompleted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyHasCompletedOnboarding, true);
    } catch (e) {
      debugPrint('[OnboardingService] Error marking completion: $e');
    }
  }

  /// Đặt lại trạng thái (dùng cho mục đích kiểm thử / reset settings).
  static Future<void> reset() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyHasCompletedOnboarding);
    } catch (e) {
      debugPrint('[OnboardingService] Error resetting status: $e');
    }
  }
}
