import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Class quản lý cài đặt hệ thống (Tốc độ đọc TTS, Rung haptic, Bật/tắt giọng AI)
/// Đồng bộ trực tiếp giữa AI Voice Assistant và SettingsTab.
class SystemSettingsManager extends ChangeNotifier {
  SystemSettingsManager._();
  static final SystemSettingsManager instance = SystemSettingsManager._();

  static const String _prefSpeechRateKey = 'pref_ai_speech_rate';
  static const String _prefAiVoiceEnabledKey = 'pref_ai_voice_enabled';

  final FlutterTts _tts = FlutterTts()..setLanguage('vi-VN');

  double _speechRate = 1.0;
  bool _isAiVoiceEnabled = true;

  double get speechRate => _speechRate;
  bool get isAiVoiceEnabled => _isAiVoiceEnabled;
  double get effectiveSpeechRate => (0.5 * _speechRate).clamp(0.1, 1.0);

  /// Khởi tạo và nạp cài đặt từ SharedPreferences
  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _speechRate = prefs.getDouble(_prefSpeechRateKey) ?? 1.0;
      _isAiVoiceEnabled = prefs.getBool(_prefAiVoiceEnabledKey) ?? true;
      await _tts.setLanguage('vi-VN');
      await _tts.setSpeechRate(effectiveSpeechRate);
      notifyListeners();
    } catch (e) {
      debugPrint('[SystemSettingsManager] Init error: $e');
    }
  }

  /// Phát âm thanh giọng đọc TTS đồng bộ tốc độ và kiểm tra cài đặt Bật/Tắt
  Future<void> speak(String text) async {
    if (!_isAiVoiceEnabled || text.trim().isEmpty) return;
    try {
      await _tts.stop();
      await _tts.setLanguage('vi-VN');
      await _tts.setSpeechRate(effectiveSpeechRate);
      await _tts.speak(text);
    } catch (e) {
      debugPrint('[SystemSettingsManager] speak error: $e');
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }

  Future<void> stopTts() => stop();

  /// Đặt tốc độ đọc giọng AI (0.75x, 1.0x, 1.25x, 1.5x, 2.0x)
  Future<void> setSpeechRate(double rate) async {
    _speechRate = rate;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_prefSpeechRateKey, rate);
      await _tts.setLanguage('vi-VN');
      await _tts.setSpeechRate(effectiveSpeechRate);
      await HapticFeedback.mediumImpact();
      debugPrint('[SystemSettingsManager] Speech rate set to $rate (effective: $effectiveSpeechRate)');
    } catch (e) {
      debugPrint('[SystemSettingsManager] Save Speech Rate error: $e');
    }
  }

  /// Bật / Tắt giọng AI phản hồi
  Future<void> setAiVoiceEnabled(bool enabled) async {
    _isAiVoiceEnabled = enabled;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefAiVoiceEnabledKey, enabled);
      await HapticFeedback.mediumImpact();
    } catch (e) {
      debugPrint('[SystemSettingsManager] Save AI Voice Enabled error: $e');
    }
  }
}
