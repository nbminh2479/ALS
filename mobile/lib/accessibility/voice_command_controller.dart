import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../core/services/voice_command_service.dart';
import '../gestures/volume_button_detector.dart';

/// Trạng thái của voice command controller.
enum VoiceCommandState {
  /// Đang chờ kích hoạt (idle).
  idle,

  /// Đang nghe (ghi âm từ mic).
  listening,

  /// Đang xử lý (gửi lên server, chờ phản hồi).
  processing,

  /// Có kết quả (thành công hoặc lỗi).
  completed,
}

/// Callback khi có kết quả điều hướng.
typedef OnNavigationResult = void Function(VoiceNavigationResult result);

/// Callback khi có kết quả bình luận.
typedef OnCommentResult = void Function(VoiceCommentResult result);

/// Controller quản lý toàn bộ luồng voice command:
///
/// 1. Lắng nghe Volume Down 1.5s → kích hoạt ghi âm
/// 2. Ghi âm → gửi lên server (hoặc dùng text fallback)
/// 3. Nhận kết quả JSON → thực thi hành động (navigate / comment)
///
/// Vì mic recording cần native plugin (record/flutter_sound) chưa có trong
/// pubspec, controller hỗ trợ 2 mode:
///   - **Text mode**: nhận text trực tiếp (dùng cho dev/test)
///   - **Audio mode**: nhận base64 PCM16 từ ngoài (khi có recorder plugin)
class VoiceCommandController extends ChangeNotifier {
  VoiceCommandController({
    this.onNavigationResult,
    this.onCommentResult,
    this.onError,
    this.onStateChanged,
  });

  final OnNavigationResult? onNavigationResult;
  final OnCommentResult? onCommentResult;
  final void Function(String message)? onError;
  final void Function(VoiceCommandState state)? onStateChanged;

  final VoiceCommandService _service = VoiceCommandService.instance;

  VolumeButtonDetector? _volumeDetector;
  VoiceCommandState _state = VoiceCommandState.idle;

  VoiceCommandState get state => _state;
  bool get isIdle => _state == VoiceCommandState.idle;
  bool get isListening => _state == VoiceCommandState.listening;
  bool get isProcessing => _state == VoiceCommandState.processing;

  // ─── Lifecycle ─────────────────────────────────────────────────────────────

  /// Khởi tạo detector và bắt đầu lắng nghe Volume Down.
  void startListeningForVolumeButton() {
    _volumeDetector?.dispose();
    _volumeDetector = VolumeButtonDetector(
      onActivated: _onVolumeButtonActivated,
    );
    _volumeDetector!.start();
    debugPrint('[VoiceCommandController] Volume button detector started');
  }

  /// Dừng mọi thứ.
  @override
  void dispose() {
    _volumeDetector?.dispose();
    _volumeDetector = null;
    super.dispose();
  }

  // ─── Volume button callback ────────────────────────────────────────────────

  void _onVolumeButtonActivated() {
    if (_state != VoiceCommandState.idle) {
      debugPrint(
        '[VoiceCommandController] Ignoring activation — state=$_state',
      );
      return;
    }

    _setState(VoiceCommandState.listening);

    // Thông báo cho người dùng (accessibility)
    SemanticsService.announce(
      'Đang lắng nghe lệnh giọng nói. Hãy nói lệnh của bạn.',
      TextDirection.ltr,
    );
  }

  // ─── Navigation commands ───────────────────────────────────────────────────

  /// Gửi lệnh điều hướng bằng text.
  Future<void> navigateWithText(String text) async {
    if (text.trim().isEmpty) return;
    _setState(VoiceCommandState.processing);

    try {
      final result = await _service.navigateWithText(text);
      debugPrint('[VoiceCommandController] Navigate result: $result');
      onNavigationResult?.call(result);
      _setState(VoiceCommandState.completed);
    } on RateLimitError catch (e) {
      _handleError(
        'Bạn gửi yêu cầu quá nhanh. Vui lòng đợi '
        '${(e.retryAfterMs / 1000).ceil()} giây.',
      );
    } catch (e) {
      _handleError('Không thể xử lý lệnh điều hướng: $e');
    } finally {
      // Reset về idle sau 500ms
      Future.delayed(const Duration(milliseconds: 500), () {
        if (_state == VoiceCommandState.completed) {
          _setState(VoiceCommandState.idle);
        }
      });
    }
  }

  /// Gửi lệnh điều hướng bằng audio (base64 PCM16).
  Future<void> navigateWithAudio(String base64Audio) async {
    _setState(VoiceCommandState.processing);

    try {
      final result = await _service.navigateWithAudio(base64Audio);
      debugPrint('[VoiceCommandController] Navigate result: $result');
      onNavigationResult?.call(result);
      _setState(VoiceCommandState.completed);
    } on RateLimitError catch (e) {
      _handleError(
        'Bạn gửi yêu cầu quá nhanh. Vui lòng đợi '
        '${(e.retryAfterMs / 1000).ceil()} giây.',
      );
    } catch (e) {
      _handleError('Không thể xử lý lệnh điều hướng: $e');
    } finally {
      Future.delayed(const Duration(milliseconds: 500), () {
        if (_state == VoiceCommandState.completed) {
          _setState(VoiceCommandState.idle);
        }
      });
    }
  }

  // ─── Comment commands ──────────────────────────────────────────────────────

  /// Gửi ý chính bình luận bằng text.
  Future<void> commentWithText(String text) async {
    if (text.trim().isEmpty) return;
    _setState(VoiceCommandState.processing);

    try {
      final result = await _service.commentWithText(text);
      debugPrint('[VoiceCommandController] Comment result: $result');
      onCommentResult?.call(result);
      _setState(VoiceCommandState.completed);
    } on RateLimitError catch (e) {
      _handleError(
        'Bạn gửi yêu cầu quá nhanh. Vui lòng đợi '
        '${(e.retryAfterMs / 1000).ceil()} giây.',
      );
    } catch (e) {
      _handleError('Không thể tạo bình luận: $e');
    } finally {
      Future.delayed(const Duration(milliseconds: 500), () {
        if (_state == VoiceCommandState.completed) {
          _setState(VoiceCommandState.idle);
        }
      });
    }
  }

  /// Gửi audio bình luận (base64 PCM16).
  Future<void> commentWithAudio(String base64Audio) async {
    _setState(VoiceCommandState.processing);

    try {
      final result = await _service.commentWithAudio(base64Audio);
      debugPrint('[VoiceCommandController] Comment result: $result');
      onCommentResult?.call(result);
      _setState(VoiceCommandState.completed);
    } on RateLimitError catch (e) {
      _handleError(
        'Bạn gửi yêu cầu quá nhanh. Vui lòng đợi '
        '${(e.retryAfterMs / 1000).ceil()} giây.',
      );
    } catch (e) {
      _handleError('Không thể tạo bình luận: $e');
    } finally {
      Future.delayed(const Duration(milliseconds: 500), () {
        if (_state == VoiceCommandState.completed) {
          _setState(VoiceCommandState.idle);
        }
      });
    }
  }

  // ─── Cancel ────────────────────────────────────────────────────────────────

  /// Hủy bỏ lệnh hiện tại và quay về trạng thái idle.
  void cancel() {
    _setState(VoiceCommandState.idle);
  }

  // ─── Private ───────────────────────────────────────────────────────────────

  void _setState(VoiceCommandState newState) {
    if (_state == newState) return;
    _state = newState;
    onStateChanged?.call(newState);
    notifyListeners();
  }

  void _handleError(String message) {
    debugPrint('[VoiceCommandController] Error: $message');
    onError?.call(message);
    _setState(VoiceCommandState.idle);
  }
}
