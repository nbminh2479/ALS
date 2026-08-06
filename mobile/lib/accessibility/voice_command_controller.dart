import 'dart:async';

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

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
  final stt.SpeechToText _speechToText = stt.SpeechToText();

  VolumeButtonDetector? _volumeDetector;
  VoiceCommandState _state = VoiceCommandState.idle;
  final ValueNotifier<double> soundLevelNotifier = ValueNotifier<double>(0.0);
  Timer? _silenceTimer;
  bool _isVirtualButtonActivated = false;

  String? _recordFilePath;
  bool _isDisposed = false;

  bool _isSttInitialized = false;
  String _sttRecognizedWords = '';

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
      onActivated: () => _onVolumeButtonActivated(isVirtualButton: false),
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
      await _onVolumeButtonActivated(isVirtualButton: true);
    } else if (_state == VoiceCommandState.listening) {
      await _onVolumeButtonDeactivated();
    }
  }

  /// Dừng mọi thứ.
  @override
  void dispose() {
    _isDisposed = true;
    _silenceTimer?.cancel();
    _safetyTimer?.cancel();
    _amplitudeSubscription?.cancel();
    _volumeDetector?.dispose();
    _volumeDetector = null;
    _audioRecorder.dispose();
    soundLevelNotifier.dispose();
    try {
      if (_speechToText.isListening) {
        _speechToText.stop();
      }
    } catch (_) {}
    super.dispose();
  }

  /// Callback toàn cục được gọi mỗi khi AI Voice bắt đầu lắng nghe
  static VoidCallback? onVoiceActivated;

  bool _isRecorderBusy = false;

  void _resetSilenceTimer() {
    _silenceTimer?.cancel();
    if (_isVirtualButtonActivated) {
      _silenceTimer = Timer(const Duration(milliseconds: 1500), () {
        debugPrint('[VoiceCommandController] 1.5s silence detected, auto finishing recording.');
        _onVolumeButtonDeactivated();
      });
    }
  }

  void _handleSoundLevel(double level) {
    final normalized = ((level + 2.0) / 12.0).clamp(0.0, 1.0);
    if (normalized > 0.08) {
      soundLevelNotifier.value = normalized;
      _resetSilenceTimer();
    } else {
      soundLevelNotifier.value = 0.0;
    }
  }

  // ─── Volume button callback ────────────────────────────────────────────────
  Future<void> _onVolumeButtonActivated({bool isVirtualButton = false}) async {
    if (_state != VoiceCommandState.idle || _isRecorderBusy) {
      debugPrint(
        '[VoiceCommandController] Ignoring rapid activation spam — state=$_state, busy=$_isRecorderBusy',
      );
      return;
    }
    _isRecorderBusy = true;
    _isVirtualButtonActivated = isVirtualButton;

    try {
      // Dừng ngay lập tức mọi giọng đọc TTS đang phát trên hệ thống trước khi bắt đầu luồng mới
      try {
        await SystemSettingsManager.instance.stopTts();
      } catch (e) {
        debugPrint(
          '[VoiceCommandController] Error stopping TTS on mic activate: $e',
        );
      }

      // Kích hoạt callback dừng tất cả trình phát âm thanh khác
      onVoiceActivated?.call();

      _setState(VoiceCommandState.listening);
      soundLevelNotifier.value = 0.0;

      // 1. Phản hồi rung mạnh + âm báo chuông Click khi BẬT (KHÔNG có đọc thoại TTS)
      await HapticFeedback.heavyImpact();
      try {
        await SystemSound.play(SystemSoundType.click);
      } catch (_) {}

      // 2. Đánh dấu mốc thời gian thu âm thực tế của người dùng
      _recordingStartTime = DateTime.now();

      _silenceTimer?.cancel();
      _safetyTimer?.cancel();
      // Đặt giới hạn thời gian ghi âm tối đa là 10 giây
      _safetyTimer = Timer(const Duration(seconds: 10), () {
        debugPrint(
          '[VoiceCommandController] Safety timeout reached (10s), auto stopping.',
        );
        _onVolumeButtonDeactivated();
      });

      _amplitudeSubscription?.cancel();
      _amplitudeSubscription = null;

      _sttRecognizedWords = '';
      // 3. KÍCH HOẠT GOOGLE STT ENGINE NGAY LẬP TỨC (< 100ms) KHÔNG ĐỂ ĐỘ TRỄ
      try {
        if (!_isSttInitialized) {
          _isSttInitialized = await _speechToText.initialize(
            onStatus: (status) => debugPrint('[VoiceCommand Native STT Status] $status'),
            onError: (error) => debugPrint('[VoiceCommand Native STT Error] $error'),
          );
        }
        if (_isSttInitialized) {
          await _speechToText.listen(
            listenOptions: stt.SpeechListenOptions(
              localeId: 'vi_VN',
              listenMode: stt.ListenMode.dictation,
              cancelOnError: false,
              partialResults: true,
              onDevice: true,
            ),
            onSoundLevelChange: _handleSoundLevel,
            onResult: (result) {
              final words = result.recognizedWords.trim();
              if (words.isNotEmpty) {
                _sttRecognizedWords = words;
                soundLevelNotifier.value = 0.6;
                _resetSilenceTimer();
                debugPrint('🎤 [VoiceCommand STT Partial Text]: "$_sttRecognizedWords"');
              }
            },
          );
        } else {
          _handleError('Thiết bị chưa cấp quyền hoặc không hỗ trợ nhận diện giọng nói Google.');
        }
      } catch (sttErr) {
        debugPrint('[VoiceCommand Native STT Init Error] $sttErr');
        _handleError('Không thể khởi tạo nhận diện giọng nói: $sttErr');
      }
    } catch (e) {
      debugPrint('[VoiceCommandController] Start recorder error: $e');
      _setState(VoiceCommandState.idle);
    } finally {
      _isRecorderBusy = false;
    }
  }

  Future<void> _onVolumeButtonDeactivated() async {
    // Giải phóng cờ ghi âm native Android ngay lập tức để sẵn sàng cho lần bấm tiếp theo
    VolumeButtonDetector.resetAndroidRecordingState();

    if (_state != VoiceCommandState.listening && _state != VoiceCommandState.processing) {
      return;
    }

    _silenceTimer?.cancel();
    _silenceTimer = null;

    _safetyTimer?.cancel();
    _safetyTimer = null;

    _amplitudeSubscription?.cancel();
    _amplitudeSubscription = null;

    soundLevelNotifier.value = 0.0;

    // Phản hồi rung nhẹ + âm báo chuông Click khi TẮT (KHÔNG có đọc thoại TTS)
    try {
      await HapticFeedback.lightImpact();
      await SystemSound.play(SystemSoundType.click);
    } catch (_) {}

    // Dừng Google Native STT Engine
    try {
      if (_speechToText.isListening) {
        await _speechToText.stop();
      }
    } catch (_) {}

    // Chờ 300ms đệm cho event onResult cuối cùng của Android STT kịp đẩy từ vào _sttRecognizedWords
    await Future.delayed(const Duration(milliseconds: 300));

    final textCommand = _sttRecognizedWords.trim();
    if (textCommand.isNotEmpty) {
      debugPrint('');
      debugPrint('========================================================');
      debugPrint('🎤 [CÂU THOẠI CHUYỂN THÀNH TEXT TỪ MIC]: "$textCommand"');
      debugPrint('📡 [GỬI TEXT SANG SERVER TRUNG GIAN D:\\ALS\\api\\deploy\\mobile\\latest]: /api/voice/assistant');
      debugPrint('========================================================');
      debugPrint('');

      final payload = AppContextCollector.instance.collectPayload();
      await processAssistantText(textCommand, payload: payload);
      return;
    }

    // Nếu thực sự không thu được từ nào (người dùng nhả nút mà không nói)
    _recordingStartTime = null;
    _setState(VoiceCommandState.idle);
  }

  // ─── AI Voice Assistant commands ───────────────────────────────────────────

  /// Gửi lệnh ghi âm kèm ngữ cảnh tới AI Assistant API và tự động thực thi.
  Future<void> processAssistantAudio(
    String base64Audio, {
    Map<String, dynamic>? payload,
  }) async {
    _setState(VoiceCommandState.processing);

    try {
      final contextPayload =
          payload ?? AppContextCollector.instance.collectPayload();
      final result = await _service.assistantWithAudio(
        base64Audio,
        context: contextPayload,
      );

      // Console Log kiểm tra câu thu âm được từ Micro
      final recognizedText = result.userTranscript.isNotEmpty
          ? result.userTranscript
          : (result.parameters['transcript'] ??
              result.parameters['query'] ??
              result.parameters['text'] ??
              'Không xác định / AI tự nhận diện trực tiếp qua Audio');

      debugPrint('');
      debugPrint('========================================================');
      debugPrint('🎤 [STT RECOGNIZED / CÂU THOẠI THU ĐƯỢC TỪ MIC]: "$recognizedText"');
      debugPrint('🎯 [AI INTENT]: ${result.intent}');
      debugPrint('⚙️ [PARAMETERS]: ${result.parameters}');
      debugPrint('🔊 [CÂU PHẢN HỒI PHÁT CHO NGƯỜI DÙNG]: "${result.speechResponse}"');
      debugPrint('========================================================');
      debugPrint('');

      onAssistantResult?.call(result);

      // 1. Chuyển trạng thái về completed/idle ngay lập tức trước khi gọi TTS dài
      _setState(VoiceCommandState.completed);

      // 2. Tự động thực thi hành động trên Flutter Client
      await VoiceActionExecutor.instance.execute(result);
    } on RateLimitError catch (_) {
      final msg = 'Bạn thao tác quá nhanh, vui lòng đợi một chút rồi thử lại.';
      unawaited(SystemSettingsManager.instance.speak(msg));
      _handleError(msg);
    } catch (e) {
      _handleError('Không thể xử lý lệnh giọng nói: $e');
    } finally {
      VolumeButtonDetector.resetAndroidRecordingState();
      // Đảm bảo trạng thái luôn trở về idle ngay lập tức để ẩn hoàn toàn thanh progress màu vàng
      _setState(VoiceCommandState.idle);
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
      // 1. Kiểm tra bộ luật xử lý nhanh (Fast-Path Local Rule) trên Client trước khi gửi Server
      final localResult = VoiceRuleMatcher.matchRule(text);
      if (localResult != null) {
        debugPrint('[VoiceCommandController] Local fast-path rule matched: "$text" -> intent=${localResult.intent}');
        onAssistantResult?.call(localResult);
        await VoiceActionExecutor.instance.execute(localResult);
        _setState(VoiceCommandState.completed);
        return;
      }

      // 2. Gửi văn bản + Context tới Server Trung gian
      final contextPayload =
          payload ?? AppContextCollector.instance.collectPayload();
      final result = await _service.assistantWithText(
        text,
        context: contextPayload,
      );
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
      final msg =
          'Bạn thao tác quá nhanh và liên tục, vui lòng đợi một chút rồi thao tác lại.';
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
      final result = await _service.navigateWithAudio(
        base64Audio,
        context: context,
      );
      debugPrint('[VoiceCommandController] Navigate result: $result');
      onNavigationResult?.call(result);
      _setState(VoiceCommandState.completed);
    } on RateLimitError catch (_) {
      final msg =
          'Bạn thao tác quá nhanh và liên tục, vui lòng đợi một chút rồi thao tác lại.';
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
