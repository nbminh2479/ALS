import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Phát hiện sự kiện giữ nút giảm âm lượng trong 1.5 giây.
///
/// Hỗ trợ cả 2 nền tảng:
/// 1. Android: Sử dụng MethodChannel từ MainActivity.kt để chặn hoàn toàn hệ thống
/// 2. iOS/Fallback: Sử dụng HardwareKeyboard với Timer 1.5 giây.
class VolumeButtonDetector {
  VolumeButtonDetector({required this.onActivated, this.onDeactivated});

  /// Callback khi phát hiện giữ Volume Down đủ 1.5 giây.
  final VoidCallback onActivated;
  
  /// Callback khi người dùng thả nút Volume Down ra sau khi đã kích hoạt.
  final VoidCallback? onDeactivated;

  static const int _holdDurationMs = 1500;
  static const MethodChannel _methodChannel = MethodChannel('com.als.als_mobile/volume_button');

  static Future<void> resetAndroidRecordingState() async {
    try {
      await _methodChannel.invokeMethod('resetRecordingState');
    } catch (e) {
      debugPrint('[VolumeButtonDetector] Error resetting state: $e');
    }
  }

  Timer? _holdTimer;
  bool _isVolumeDownPressed = false;
  bool _isListening = false;
  bool _hasActivated = false;

  static final List<VolumeButtonDetector> _instances = [];
  static bool _isGlobalMethodChannelSetup = false;

  static DateTime? _lastActivationTime;

  static void _setupGlobalMethodChannel() {
    if (_isGlobalMethodChannelSetup) return;
    _isGlobalMethodChannelSetup = true;

    _methodChannel.setMethodCallHandler((call) async {
      if (_instances.isEmpty) return;
      final current = _instances.last;

      if (call.method == 'onVoiceCommandActivated') {
        final now = DateTime.now();
        if (_lastActivationTime != null &&
            now.difference(_lastActivationTime!) < const Duration(milliseconds: 350)) {
          debugPrint('[VolumeButtonDetector] Rapid activation spam debounced');
          return;
        }
        _lastActivationTime = now;
        current._hasActivated = true;
        HapticFeedback.heavyImpact();
        current.onActivated();
      } else if (call.method == 'onVoiceCommandDeactivated') {
        if (current._hasActivated) {
          current._hasActivated = false;
          current.onDeactivated?.call();
        }
      }
    });
  }

  /// Bắt đầu lắng nghe sự kiện phím cứng.
  void start() {
    if (_isListening) return;
    _isListening = true;
    _hasActivated = false;
    _instances.add(this);
    HardwareKeyboard.instance.addHandler(_onKeyEvent);
    _setupGlobalMethodChannel();
    debugPrint('[VolumeButtonDetector] Started listening. Total instances: ${_instances.length}');
  }

  /// Dừng lắng nghe và giải phóng tài nguyên.
  void dispose() {
    if (!_isListening) return;
    _isListening = false;
    _instances.remove(this);
    HardwareKeyboard.instance.removeHandler(_onKeyEvent);
    
    if (_instances.isEmpty) {
      _methodChannel.setMethodCallHandler(null);
      _isGlobalMethodChannelSetup = false;
    }
    
    _cancelTimer();
    debugPrint('[VolumeButtonDetector] Disposed. Remaining instances: ${_instances.length}');
  }

  bool _onKeyEvent(KeyEvent event) {
    // Trên Android, MainActivity.kt xử lý toàn bộ volume button qua MethodChannel.
    // Dart fallback handler chỉ dùng cho iOS/other platforms.
    if (defaultTargetPlatform == TargetPlatform.android) {
      return false; // Không chặn — để native xử lý
    }

    // Phím Volume Down trên iOS (fallback)
    final isVolumeDown = event.logicalKey == LogicalKeyboardKey.audioVolumeDown;
    if (!isVolumeDown) return false;

    if (event is KeyDownEvent) {
      if (!_isVolumeDownPressed) {
        _isVolumeDownPressed = true;
        _hasActivated = false;
        _startHoldTimer();
      }
      // Chỉ chặn event khi đã kích hoạt voice command
      return _hasActivated;
    }

    if (event is KeyUpEvent) {
      _isVolumeDownPressed = false;
      _cancelTimer();
      final wasActivated = _hasActivated;
      if (_hasActivated) {
        _hasActivated = false;
        onDeactivated?.call();
      }
      // Nếu chưa kích hoạt → cho phép hệ thống giảm âm lượng bình thường
      return wasActivated;
    }

    if (event is KeyRepeatEvent) {
      return _hasActivated;
    }

    return false;
  }

  void _startHoldTimer() {
    _cancelTimer();
    _holdTimer = Timer(
      const Duration(milliseconds: _holdDurationMs),
      () {
        if (_isVolumeDownPressed) {
          debugPrint(
            '[VolumeButtonDetector] Volume Down held for ${_holdDurationMs}ms (Dart Fallback) — activating!',
          );
          HapticFeedback.heavyImpact();
          _hasActivated = true;
          onActivated();
        }
      },
    );
  }

  void _cancelTimer() {
    _holdTimer?.cancel();
    _holdTimer = null;
  }
}
