import 'dart:io';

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
  static const String _prefShowFloatingMicKey = 'pref_show_floating_mic';
  static const String _prefNotificationsEnabledKey = 'pref_notifications_enabled';

  final FlutterTts _tts = FlutterTts();
  bool _isTtsConfigured = false;
  int _speechSessionId = 0;

  double _speechRate = 1.0;
  bool _isAiVoiceEnabled = true;
  bool _showFloatingMic = true;
  bool _isNotificationsEnabled = true;

  bool _isSpeaking = false;

  double get speechRate => _speechRate;
  bool get isAiVoiceEnabled => _isAiVoiceEnabled;
  bool get showFloatingMic => _showFloatingMic;
  bool get isNotificationsEnabled => _isNotificationsEnabled;
  bool get isSpeaking => _isSpeaking;
  double get effectiveSpeechRate => (0.5 * _speechRate).clamp(0.1, 1.0);

  /// Cấu hình engine TTS và ngôn ngữ Tiếng Việt
  Future<void> _configureTts() async {
    try {
      if (Platform.isAndroid) {
        final dynamic engines = await _tts.getEngines;
        if (engines is List) {
          if (engines.contains('com.google.android.tts')) {
            await _tts.setEngine('com.google.android.tts');
            debugPrint('[SystemSettingsManager] Selected TTS Engine: com.google.android.tts');
          }
        }
      }
      try {
        await _tts.setLanguage('vi-VN');
      } catch (_) {
        try {
          await _tts.setLanguage('vi_VN');
        } catch (_) {
          await _tts.setLanguage('vi');
        }
      }
      await _tts.setSpeechRate(effectiveSpeechRate);
      await _tts.setVolume(1.0);
      try {
        await _tts.awaitSpeakCompletion(true);
      } catch (_) {}
      if (Platform.isIOS) {
        try {
          await _tts.setIosAudioCategory(
            IosTextToSpeechAudioCategory.playback,
            [
              IosTextToSpeechAudioCategoryOptions.defaultToSpeaker,
              IosTextToSpeechAudioCategoryOptions.allowBluetooth,
            ],
            IosTextToSpeechAudioMode.defaultMode,
          );
        } catch (_) {}
      }
      _isTtsConfigured = true;
    } catch (e) {
      debugPrint('[SystemSettingsManager] Configure TTS error: $e');
    }
  }

  /// Khởi tạo và nạp cài đặt từ SharedPreferences
  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _speechRate = prefs.getDouble(_prefSpeechRateKey) ?? 1.0;
      _isAiVoiceEnabled = prefs.getBool(_prefAiVoiceEnabledKey) ?? true;
      _showFloatingMic = prefs.getBool(_prefShowFloatingMicKey) ?? true;
      _isNotificationsEnabled = prefs.getBool(_prefNotificationsEnabledKey) ?? true;
      await _configureTts();
      notifyListeners();
    } catch (e) {
      debugPrint('[SystemSettingsManager] Init error: $e');
    }
  }

  /// Phát âm thanh giọng đọc TTS
  Future<void> speak(String text, {bool force = false}) async {
    if (text.trim().isEmpty) return;
    if (!_isAiVoiceEnabled && !force) return;
    final session = ++_speechSessionId;
    _isSpeaking = true;
    try {
      if (!_isTtsConfigured) {
        await _configureTts();
      }
      if (_speechSessionId != session) return;
      await _tts.stop();
      await Future.delayed(const Duration(milliseconds: 50));
      if (_speechSessionId != session) return;
      await _tts.setSpeechRate(effectiveSpeechRate);
      await _tts.speak(text);
    } catch (e) {
      debugPrint('[SystemSettingsManager] speak error: $e');
    } finally {
      if (_speechSessionId == session) {
        _isSpeaking = false;
      }
    }
  }

  /// Phát âm thanh giọng đọc TTS và CHỜ CHO ĐẾN KHI ĐỌC XONG HẲN CÂU mới hoàn thành
  Future<void> speakAndWait(String text, {Duration maxWait = const Duration(seconds: 4), bool force = false}) async {
    if (text.trim().isEmpty) return;
    if (!_isAiVoiceEnabled && !force) return;
    final session = ++_speechSessionId;
    _isSpeaking = true;
    try {
      if (!_isTtsConfigured) {
        await _configureTts();
      }
      if (_speechSessionId != session) return;
      await _tts.stop();
      await Future.delayed(const Duration(milliseconds: 50));
      if (_speechSessionId != session) return;
      await _tts.setSpeechRate(effectiveSpeechRate);
      await _tts.speak(text);

      final rateFactor = effectiveSpeechRate > 0 ? effectiveSpeechRate : 0.5;
      final msPerChar = (50 / rateFactor).round();
      final estimatedMs = (text.length * msPerChar).clamp(600, maxWait.inMilliseconds);

      int elapsed = 0;
      while (elapsed < estimatedMs) {
        if (_speechSessionId != session) {
          try { await _tts.stop(); } catch (_) {}
          return;
        }
        await Future.delayed(const Duration(milliseconds: 50));
        elapsed += 50;
      }
    } catch (e) {
      debugPrint('[SystemSettingsManager] speakAndWait error: $e');
    } finally {
      if (_speechSessionId == session) {
        _isSpeaking = false;
      }
    }
  }

  Future<void> stop() async {
    _speechSessionId++;
    _isSpeaking = false;
    try {
      await _tts.stop();
    } catch (_) {}
  }

  Future<void> stopTts() => stop();

  /// Đặt tốc độ đọc giọng AI (0.75x, 1.0x, 1.25x, 1.5x, 2.0x)
  Future<void> setSpeechRate(double rate) async {
    final clampedRate = rate.clamp(0.75, 2.0);
    _speechRate = clampedRate;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_prefSpeechRateKey, rate);
      if (!_isTtsConfigured) {
        await _configureTts();
      }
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
    if (!enabled) {
      await stop();
    }
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefAiVoiceEnabledKey, enabled);
      await HapticFeedback.mediumImpact();
    } catch (e) {
      debugPrint('[SystemSettingsManager] Save AI Voice Enabled error: $e');
    }
  }

  /// Bật / Tắt Nút Mic AI hình tròn ở giữa thanh điều hướng đáy
  Future<void> setShowFloatingMic(bool enabled) async {
    _showFloatingMic = enabled;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefShowFloatingMicKey, enabled);
      await HapticFeedback.mediumImpact();
    } catch (e) {
      debugPrint('[SystemSettingsManager] Save Show Floating Mic error: $e');
    }
  }

  /// Bật / Tắt Thông báo bài học & Lộ trình hệ thống
  Future<void> setNotificationsEnabled(bool enabled) async {
    _isNotificationsEnabled = enabled;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefNotificationsEnabledKey, enabled);
      await HapticFeedback.mediumImpact();
    } catch (e) {
      debugPrint('[SystemSettingsManager] Save Notifications Enabled error: $e');
    }
  }
}
