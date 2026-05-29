import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Phát hiện sự kiện giữ nút giảm âm lượng trong 1.5 giây.
///
/// Sử dụng [HardwareKeyboard] để lắng nghe Volume Down key events.
/// Khi phát hiện người dùng giữ nút đủ lâu, gọi [onActivated].
///
/// Cách dùng:
/// ```dart
/// final detector = VolumeButtonDetector(onActivated: _startVoiceCommand);
/// detector.start();
/// // ...
/// detector.dispose();
/// ```
class VolumeButtonDetector {
  VolumeButtonDetector({required this.onActivated});

  /// Callback khi phát hiện giữ Volume Down đủ 1.5 giây.
  final VoidCallback onActivated;

  /// Thời gian cần giữ (milliseconds).
  static const int _holdDurationMs = 1500;

  Timer? _holdTimer;
  bool _isVolumeDownPressed = false;
  bool _isListening = false;

  /// Bắt đầu lắng nghe sự kiện phím cứng.
  void start() {
    if (_isListening) return;
    _isListening = true;
    HardwareKeyboard.instance.addHandler(_onKeyEvent);
    debugPrint('[VolumeButtonDetector] Started listening for Volume Down hold');
  }

  /// Dừng lắng nghe và giải phóng tài nguyên.
  void dispose() {
    _isListening = false;
    HardwareKeyboard.instance.removeHandler(_onKeyEvent);
    _cancelTimer();
    debugPrint('[VolumeButtonDetector] Disposed');
  }

  bool _onKeyEvent(KeyEvent event) {
    // Phím Volume Down trên Android/iOS
    final isVolumeDown = event.logicalKey == LogicalKeyboardKey.audioVolumeDown;
    if (!isVolumeDown) return false;

    if (event is KeyDownEvent) {
      if (!_isVolumeDownPressed) {
        _isVolumeDownPressed = true;
        _startHoldTimer();
      }
      // Chặn hệ thống xử lý Volume Down (không giảm âm lượng thiết bị)
      return true;
    }

    if (event is KeyUpEvent) {
      _isVolumeDownPressed = false;
      _cancelTimer();
      return true;
    }

    // KeyRepeatEvent — bỏ qua nhưng vẫn chặn
    if (event is KeyRepeatEvent) {
      return true;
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
            '[VolumeButtonDetector] Volume Down held for ${_holdDurationMs}ms — activating!',
          );
          // Phản hồi haptic để người dùng biết đã kích hoạt
          HapticFeedback.heavyImpact();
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
