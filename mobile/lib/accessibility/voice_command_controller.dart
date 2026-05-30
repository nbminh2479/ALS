import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:record/record.dart';
import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

import '../core/services/voice_command_service.dart';
import 'gestures/volume_button_detector.dart';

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
  final AudioRecorder _audioRecorder = AudioRecorder();
  final FlutterTts _tts = FlutterTts()..setLanguage('vi-VN')..setSpeechRate(0.5);

  VolumeButtonDetector? _volumeDetector;
  VoiceCommandState _state = VoiceCommandState.idle;
  String? _recordFilePath;
  bool _isDisposed = false;
  
  StreamSubscription<Amplitude>? _amplitudeSubscription;
  int _silenceTicks = 0;
  bool _hasSpoken = false;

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
      onDeactivated: _onVolumeButtonDeactivated,
    );
    _volumeDetector!.start();
    debugPrint('[VoiceCommandController] Volume button detector started');
  }

  /// Dừng mọi thứ.
  @override
  void dispose() {
    _isDisposed = true;
    _amplitudeSubscription?.cancel();
    _volumeDetector?.dispose();
    _volumeDetector = null;
    _audioRecorder.dispose();
    super.dispose();
  }

  // ─── Volume button callback ────────────────────────────────────────────────
  Future<void> _onVolumeButtonActivated() async {
    if (_state != VoiceCommandState.idle) {
      debugPrint(
        '[VoiceCommandController] Ignoring activation — state=$_state',
      );
      return;
    }

    if (await _audioRecorder.hasPermission()) {
      _setState(VoiceCommandState.listening);
      _silenceTicks = 0;
      _hasSpoken = false;

      // Đọc thông báo bằng TTS
      await _tts.speak('Đã bật điều khiển bằng giọng nói. Mời bạn nói lệnh.');

      final dir = await getTemporaryDirectory();
      _recordFilePath = '${dir.path}/voice_cmd.wav';

      await _audioRecorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
        ),
        path: _recordFilePath!,
      );

      // Theo dõi âm lượng (VAD) để tự động dừng
      _amplitudeSubscription = _audioRecorder
          .onAmplitudeChanged(const Duration(milliseconds: 100))
          .listen((Amplitude amp) {
        // Amplitude.current thường dao động từ -160 (im lặng tuyệt đối) đến 0 (to nhất)
        final isSilent = amp.current < -35.0; // Ngưỡng nhận diện khoảng -35dB

        if (!isSilent) {
          _hasSpoken = true;
          _silenceTicks = 0;
        } else {
          _silenceTicks++;
        }

        // Tự động dừng:
        // 1. Đã nói rồi, và im lặng trong 1.5s (15 ticks)
        // 2. Hoặc mở lên mà không nói gì trong 5.0s (50 ticks)
        if ((_hasSpoken && _silenceTicks >= 15) || (!_hasSpoken && _silenceTicks >= 50)) {
          debugPrint('[VoiceCommandController] Auto stop due to silence (VAD).');
          _onVolumeButtonDeactivated();
        }
      });
    } else {
      _handleError('Ứng dụng cần quyền ghi âm để sử dụng tính năng này.');
    }
  }

  Future<void> _onVolumeButtonDeactivated() async {
    if (_state != VoiceCommandState.listening) return;
    
    _amplitudeSubscription?.cancel();
    _amplitudeSubscription = null;

    final path = await _audioRecorder.stop();
    if (path != null) {
      if (!_hasSpoken) {
        debugPrint('[VoiceCommandController] No speech detected, cancelling.');
        VolumeButtonDetector.resetAndroidRecordingState();
        _setState(VoiceCommandState.idle);
        return;
      }

      await _tts.speak('Đang xử lý...');

      // Đọc file và gửi lên server
      final file = File(path);
      final bytes = await file.readAsBytes();
      final base64Audio = base64Encode(bytes);
      
      // Xoá file tạm
      if (await file.exists()) {
        await file.delete();
      }

      // Giả sử luôn là navigate cho đơn giản (hoặc tuỳ context)
      await navigateWithAudio(base64Audio);
    } else {
      _setState(VoiceCommandState.idle);
    }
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
      final msg = 'Bạn thao tác quá nhanh và liên tục, vui lòng đợi một chút rồi thao tác lại.';
      await _tts.speak(msg);
      _handleError(msg);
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
      final msg = 'Bạn thao tác quá nhanh và liên tục, vui lòng đợi một chút rồi thao tác lại.';
      await _tts.speak(msg);
      _handleError(msg);
    } catch (e) {
      _handleError('Không thể xử lý lệnh điều hướng: $e');
    } finally {
      VolumeButtonDetector.resetAndroidRecordingState();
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
    if (_isDisposed) return;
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
