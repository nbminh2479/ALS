import 'dart:async';

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../core/services/voice_command_service.dart';
import 'app_context_collector.dart';
import 'gestures/volume_button_detector.dart';
import 'system_settings_manager.dart';
import 'voice_action_executor.dart';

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

/// Callback khi có kết quả AI Voice Assistant.
typedef OnAssistantResult = void Function(VoiceAssistantResult result);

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
    this.onAssistantResult,
    this.onError,
    this.onStateChanged,
    this.context,
  });

  final OnNavigationResult? onNavigationResult;
  final OnCommentResult? onCommentResult;
  final OnAssistantResult? onAssistantResult;
  final void Function(String message)? onError;
  final void Function(VoiceCommandState state)? onStateChanged;
  final String? context;

  final VoiceCommandService _service = VoiceCommandService.instance;
  final AudioRecorder _audioRecorder = AudioRecorder();

  VolumeButtonDetector? _volumeDetector;
  VoiceCommandState _state = VoiceCommandState.idle;
  String? _recordFilePath;
  bool _isDisposed = false;
  
  StreamSubscription<Amplitude>? _amplitudeSubscription;
  DateTime? _recordingStartTime;
  Timer? _safetyTimer;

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
    _service.warmup(); // Kích hoạt hâm nóng server Next.js ở background
    debugPrint('[VoiceCommandController] Volume button detector started');
  }

  /// Tạm dừng lắng nghe phím âm lượng để nhường quyền cho các màn hình khác
  void stopListeningForVolumeButton() {
    _volumeDetector?.dispose();
    _volumeDetector = null;
    debugPrint('[VoiceCommandController] Volume button detector stopped');
  }

  /// Kích hoạt/dừng thu âm bằng tay (dùng cho Nút AI Mic cảm ứng trên màn hình)
  Future<void> toggleRecording() async {
    if (_state == VoiceCommandState.idle) {
      await _onVolumeButtonActivated();
    } else if (_state == VoiceCommandState.listening) {
      await _onVolumeButtonDeactivated();
    }
  }

  /// Dừng mọi thứ.
  @override
  void dispose() {
    _isDisposed = true;
    _safetyTimer?.cancel();
    _amplitudeSubscription?.cancel();
    _volumeDetector?.dispose();
    _volumeDetector = null;
    _audioRecorder.dispose();
    super.dispose();
  }

  /// Callback toàn cục được gọi mỗi khi AI Voice bắt đầu lắng nghe
  static VoidCallback? onVoiceActivated;

  // ─── Volume button callback ────────────────────────────────────────────────
  Future<void> _onVolumeButtonActivated() async {
    if (_state != VoiceCommandState.idle) {
      debugPrint(
        '[VoiceCommandController] Ignoring activation — state=$_state',
      );
      return;
    }

    // Dừng ngay lập tức mọi giọng đọc TTS đang phát trên hệ thống
    try {
      await SystemSettingsManager.instance.stopTts();
    } catch (e) {
      debugPrint('[VoiceCommandController] Error stopping TTS on mic activate: $e');
    }

    // Kích hoạt callback dừng tất cả trình phát âm thanh khác
    onVoiceActivated?.call();

    if (await _audioRecorder.hasPermission()) {
      _setState(VoiceCommandState.listening);
      _recordingStartTime = DateTime.now();

      // Hủy timer cũ nếu có
      _safetyTimer?.cancel();
      // Đặt giới hạn thời gian ghi âm tối đa là 10 giây
      _safetyTimer = Timer(const Duration(seconds: 10), () {
        debugPrint('[VoiceCommandController] Safety timeout reached (10s), auto stopping.');
        _onVolumeButtonDeactivated();
      });

      // Tự động phát hiện im lặng sau khi nói để chốt câu lệnh ngay lập tức
      bool hasSpoken = false;
      DateTime? lastSpeechTime;

      _amplitudeSubscription?.cancel();
      _amplitudeSubscription = _audioRecorder
          .onAmplitudeChanged(const Duration(milliseconds: 200))
          .listen((amp) {
        if (amp.current > -38.0) {
          hasSpoken = true;
          lastSpeechTime = DateTime.now();
        } else if (hasSpoken && lastSpeechTime != null) {
          final silenceMs = DateTime.now().difference(lastSpeechTime!).inMilliseconds;
          if (silenceMs >= 1200) {
            debugPrint('[VoiceCommandController] 1.2s silence detected — auto stopping mic!');
            _amplitudeSubscription?.cancel();
            _amplitudeSubscription = null;
            _onVolumeButtonDeactivated();
          }
        }
      });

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
    } else {
      _handleError('Ứng dụng cần quyền ghi âm để sử dụng tính năng này.');
    }
  }

  Future<void> _onVolumeButtonDeactivated() async {
    if (_state != VoiceCommandState.listening) return;
    
    _safetyTimer?.cancel();
    _safetyTimer = null;
    
    _amplitudeSubscription?.cancel();
    _amplitudeSubscription = null;

    final path = await _audioRecorder.stop();
    if (path != null) {
      final elapsedMs = _recordingStartTime != null
          ? DateTime.now().difference(_recordingStartTime!).inMilliseconds
          : 0;
      _recordingStartTime = null;

      // Nếu giữ phím quá ngắn (dưới 500ms sau khi kích hoạt), coi như bấm nhầm và huỷ bỏ
      if (elapsedMs < 500) {
        debugPrint('[VoiceCommandController] Recording too short ($elapsedMs ms), cancelling.');
        VolumeButtonDetector.resetAndroidRecordingState();
        _setState(VoiceCommandState.idle);
        return;
      }

      // Phát thông báo không chặn (không await) để gửi lệnh ngay lập tức
      unawaited(SystemSettingsManager.instance.speak('Đang xử lý...'));

      // Đọc file và gửi lên server
      final file = File(path);
      final bytes = await file.readAsBytes();
      final base64Audio = base64Encode(bytes);
      
      // Xoá file tạm
      if (await file.exists()) {
        await file.delete();
      }

      // Thu thập ngữ cảnh hiện tại và gửi tới AI Assistant API
      final payload = AppContextCollector.instance.collectPayload();
      await processAssistantAudio(base64Audio, payload: payload);
    } else {
      _recordingStartTime = null;
      _setState(VoiceCommandState.idle);
    }
  }

  // ─── AI Voice Assistant commands ───────────────────────────────────────────

  /// Gửi lệnh ghi âm kèm ngữ cảnh tới AI Assistant API và tự động thực thi.
  Future<void> processAssistantAudio(
    String base64Audio, {
    Map<String, dynamic>? payload,
  }) async {
    _setState(VoiceCommandState.processing);

    try {
      final contextPayload = payload ?? AppContextCollector.instance.collectPayload();
      final result = await _service.assistantWithAudio(base64Audio, context: contextPayload);
      debugPrint('[VoiceCommandController] Assistant result: $result');

      onAssistantResult?.call(result);

      // Tự động thực thi hành động trên Flutter Client
      await VoiceActionExecutor.instance.execute(result);

      _setState(VoiceCommandState.completed);
    } on RateLimitError catch (_) {
      final msg = 'Bạn thao tác quá nhanh, vui lòng đợi một chút rồi thử lại.';
      await SystemSettingsManager.instance.speak(msg);
      _handleError(msg);
    } catch (e) {
      _handleError('Không thể xử lý lệnh giọng nói: $e');
    } finally {
      VolumeButtonDetector.resetAndroidRecordingState();
      Future.delayed(const Duration(milliseconds: 500), () {
        if (_state == VoiceCommandState.completed) {
          _setState(VoiceCommandState.idle);
        }
      });
    }
  }

  /// Gửi văn bản câu lệnh kèm ngữ cảnh tới AI Assistant API và tự động thực thi.
  Future<void> processAssistantText(
    String text, {
    Map<String, dynamic>? payload,
  }) async {
    if (text.trim().isEmpty) return;
    _setState(VoiceCommandState.processing);

    try {
      final contextPayload = payload ?? AppContextCollector.instance.collectPayload();
      final result = await _service.assistantWithText(text, context: contextPayload);
      debugPrint('[VoiceCommandController] Assistant result: $result');

      onAssistantResult?.call(result);

      // Tự động thực thi hành động trên Flutter Client
      await VoiceActionExecutor.instance.execute(result);

      _setState(VoiceCommandState.completed);
    } on RateLimitError catch (_) {
      final msg = 'Bạn thao tác quá nhanh, vui lòng đợi một chút rồi thử lại.';
      await SystemSettingsManager.instance.speak(msg);
      _handleError(msg);
    } catch (e) {
      _handleError('Không thể xử lý lệnh giọng nói: $e');
    } finally {
      Future.delayed(const Duration(milliseconds: 500), () {
        if (_state == VoiceCommandState.completed) {
          _setState(VoiceCommandState.idle);
        }
      });
    }
  }

  // ─── Navigation commands ───────────────────────────────────────────────────

  /// Gửi lệnh điều hướng bằng text.
  Future<void> navigateWithText(String text) async {
    if (text.trim().isEmpty) return;
    _setState(VoiceCommandState.processing);

    try {
      final result = await _service.navigateWithText(text, context: context);
      debugPrint('[VoiceCommandController] Navigate result: $result');
      onNavigationResult?.call(result);
      _setState(VoiceCommandState.completed);
    } on RateLimitError catch (_) {
      final msg = 'Bạn thao tác quá nhanh và liên tục, vui lòng đợi một chút rồi thao tác lại.';
      await SystemSettingsManager.instance.speak(msg);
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
      final result = await _service.navigateWithAudio(base64Audio, context: context);
      debugPrint('[VoiceCommandController] Navigate result: $result');
      onNavigationResult?.call(result);
      _setState(VoiceCommandState.completed);
    } on RateLimitError catch (_) {
      final msg = 'Bạn thao tác quá nhanh và liên tục, vui lòng đợi một chút rồi thao tác lại.';
      await SystemSettingsManager.instance.speak(msg);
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
