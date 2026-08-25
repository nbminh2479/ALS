import 'dart:async';

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../core/services/voice_command_service.dart';
import '../core/utils/stt_phonetic_repair.dart';
import 'app_context_collector.dart';
import 'gestures/volume_button_detector.dart';
import 'local_voice_rule_matcher.dart';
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
  bool _isSttFinalReceived = false;
  bool _isAudioRecordingActive = false;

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
    if (_state == VoiceCommandState.listening) {
      await _onVolumeButtonDeactivated();
    } else {
      _silenceTimer?.cancel();
      _safetyTimer?.cancel();
      _isProcessingCommand = false;
      _isRecorderBusy = false;
      try {
        await SystemSettingsManager.instance.stopTts();
      } catch (_) {}
      await _onVolumeButtonActivated(isVirtualButton: true);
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
  bool _hasUserSpoken = false;
  bool _isProcessingCommand = false;

  void _resetSilenceTimer() {
    _silenceTimer?.cancel();
    if (_isVirtualButtonActivated) {
      final timeoutMs = _hasUserSpoken ? 1500 : 4500;
      _silenceTimer = Timer(Duration(milliseconds: timeoutMs), () {
        debugPrint('[VoiceCommandController] ${timeoutMs}ms silence timer expired (hasSpoken=$_hasUserSpoken), auto finishing recording.');
        _onVolumeButtonDeactivated();
      });
    }
  }

  void _handleSoundLevel(double level) {
    final normalized = ((level + 2.0) / 12.0).clamp(0.0, 1.0);
    if (normalized > 0.08) {
      _hasUserSpoken = true;
      soundLevelNotifier.value = normalized;
      _resetSilenceTimer();
    } else {
      soundLevelNotifier.value = 0.0;
    }
  }

  // ─── Volume button callback ────────────────────────────────────────────────
  Future<void> _onVolumeButtonActivated({bool isVirtualButton = false}) async {
    try {
      await SystemSettingsManager.instance.stopTts();
    } catch (_) {}

    if (_state == VoiceCommandState.listening) {
      return;
    }

    _silenceTimer?.cancel();
    _safetyTimer?.cancel();
    _isProcessingCommand = false;
    _isRecorderBusy = true;
    _isVirtualButtonActivated = isVirtualButton;
    _hasUserSpoken = false;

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
      // Đặt thời gian chờ ban đầu 4.5s cho người dùng bắt đầu nói
      _resetSilenceTimer();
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
      _isSttFinalReceived = false;
      _isAudioRecordingActive = false;

      // Đệm 100ms để mic hardware DSP sẵn sàng thu âm ổn định ngay sau khi chạm phím
      await Future.delayed(const Duration(milliseconds: 100));

      // 3. KÍCH HOẠT GOOGLE STT ENGINE (DÙNG LISTEN_MODE: SEARCH ĐỂ BẮT LỆNH NGẮN CHÍNH XÁC NGUYÊN BẢN)
      bool sttStarted = false;
      try {
        if (!_isSttInitialized) {
          _isSttInitialized = await _speechToText.initialize(
            onStatus: (status) => debugPrint('[VoiceCommand Native STT Status] $status'),
            onError: (error) => debugPrint('[VoiceCommand Native STT Error] $error'),
          );
        }
        if (_isSttInitialized) {
          await _speechToText.listen(
            pauseFor: const Duration(seconds: 4),
            listenFor: const Duration(seconds: 10),
            listenOptions: stt.SpeechListenOptions(
              localeId: 'vi_VN',
              listenMode: stt.ListenMode.search, // Chế độ SEARCH tối ưu hóa riêng cho lệnh thoại ngắn & từ khóa app
              cancelOnError: false,
              partialResults: true,
              onDevice: false, // Cho phép dùng cả Google Online Service để độ chính xác tốt nhất
            ),
            onSoundLevelChange: _handleSoundLevel,
            onResult: (result) {
              final words = result.recognizedWords.trim();
              if (words.isNotEmpty) {
                _hasUserSpoken = true;
                _sttRecognizedWords = words;
                if (result.finalResult) {
                  _isSttFinalReceived = true;
                }
                soundLevelNotifier.value = 0.6;
                _resetSilenceTimer();
                debugPrint('🎤 [VoiceCommand STT Recognized Text]: "$_sttRecognizedWords" (final=${result.finalResult}, confidence=${result.confidence})');
              }
            },
          );
          sttStarted = true;
        }
      } catch (sttErr) {
        debugPrint('[VoiceCommand Native STT Init/Listen Error] $sttErr');
        sttStarted = false;
      }

      // 4. NẾU THIẾT BỊ KHÔNG HỖ TRỢ GOOGLE STT: CHUYỂN SANG THU ÂM TRỰC TIẾP QUA MIC CHẤT LƯỢNG CAO (KÈM KHỬ NHIỄU PHẦN CỨNG DSP)
      if (!sttStarted) {
        try {
          final tempDir = await getTemporaryDirectory();
          _recordFilePath = '${tempDir.path}/voice_cmd_${DateTime.now().millisecondsSinceEpoch}.m4a';

          if (await _audioRecorder.hasPermission()) {
            await _audioRecorder.start(
              const RecordConfig(
                encoder: AudioEncoder.aacLc,
                sampleRate: 16000,
                bitRate: 32000,
                numChannels: 1,
                autoGain: true,
                echoCancel: true,
                noiseSuppress: true,
              ),
              path: _recordFilePath!,
            );
            _isAudioRecordingActive = true;
            debugPrint('[VoiceCommandController] Fallback AudioRecorder started: $_recordFilePath');

            // Lắng nghe biên độ âm thanh để tạo hiệu ứng sóng âm (wave animation)
            _amplitudeSubscription = _audioRecorder
                .onAmplitudeChanged(const Duration(milliseconds: 100))
                .listen((amp) {
              _handleSoundLevel(amp.current);
            });
          } else {
            _handleError('Vui lòng cấp quyền Micro trong Cài đặt để sử dụng trợ lý giọng nói.');
          }
        } catch (recErr) {
          debugPrint('[VoiceCommandController] AudioRecorder fallback error: $recErr');
          _handleError('Không thể mở micro thu âm: $recErr');
        }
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

    if (_isProcessingCommand) {
      debugPrint('[VoiceCommandController] Already processing command, ignoring duplicate deactivation call.');
      return;
    }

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

    // Đệm 500ms (0.5s) tiếp tục giữ mic thu âm sau khi buông phím để thu trọn vẹn 100% âm tiết cuối khi người dùng nói nhanh
    await Future.delayed(const Duration(milliseconds: 500));

    // 1. Dừng Google Native STT Engine để Android SpeechRecognizer chuyển sang giai đoạn Final Transcription Pass
    try {
      if (_speechToText.isListening) {
        await _speechToText.stop();
      }
    } catch (_) {}

    // 2. Chờ thông minh (Smart Await) tối đa 800ms để STT kịp giải mã và trả về event final=true
    debugPrint('⏳ [STT SMART AWAIT]: Đang chờ Google STT xác nhận kết quả hoàn tất (final=true)...');
    int waitedMs = 0;
    for (int i = 0; i < 16; i++) {
      if (_isSttFinalReceived) {
        debugPrint('✅ [STT FINAL CONFIRMED]: Đã nhận kết quả hoàn tất (final=true) sau ${waitedMs}ms: "$_sttRecognizedWords"');
        break;
      }
      await Future.delayed(const Duration(milliseconds: 50));
      waitedMs += 50;
    }

    if (!_isSttFinalReceived && _sttRecognizedWords.isNotEmpty) {
      debugPrint('ℹ️ [STT FINAL FALLBACK]: Đã hết thời gian chờ final=true (${waitedMs}ms), tiến hành xử lý câu lệnh: "$_sttRecognizedWords"');
    }

    // Dừng AudioRecorder nếu đang chạy ở chế độ fallback
    String? finishedAudioPath;
    if (_isAudioRecordingActive) {
      try {
        finishedAudioPath = await _audioRecorder.stop();
        _isAudioRecordingActive = false;
      } catch (recStopErr) {
        debugPrint('[VoiceCommandController] AudioRecorder stop error: $recStopErr');
      }
    }

    final rawTextCommand = _sttRecognizedWords.trim();
    final wasFinal = _isSttFinalReceived;
    _sttRecognizedWords = ''; // Xóa sạch từ thu âm để không bao giờ bị xử lý lặp lại 2 lần
    _isSttFinalReceived = false;

    final textCommand = SttPhoneticRepair.repair(rawTextCommand);

    if (textCommand.isNotEmpty) {
      _isProcessingCommand = true;
      debugPrint('');
      debugPrint('========================================================');
      debugPrint('🎤 [STT RAW FROM MIC]: "$rawTextCommand" (final=$wasFinal)');
      debugPrint('🛠️ [STT REPAIRED]: "$textCommand"');
      debugPrint('⚡ [KIỂM TRA CÂU LỆNH]: Ưu tiên phân tích luật cục bộ trên máy...');
      debugPrint('========================================================');
      debugPrint('');

      final payload = AppContextCollector.instance.collectPayload();
      await processAssistantText(textCommand, payload: payload);
      return;
    }

    // Nếu dùng chế độ Fallback Audio và người dùng đã nói
    if (finishedAudioPath != null && File(finishedAudioPath).existsSync() && _hasUserSpoken) {
      try {
        final bytes = await File(finishedAudioPath).readAsBytes();
        if (bytes.isNotEmpty) {
          _isProcessingCommand = true;
          debugPrint('');
          debugPrint('========================================================');
          debugPrint('🎙️ [GỬI FILE AUDIO THU TỪ MIC TỚI SERVER AI (FALLBACK)]: ${bytes.length} bytes');
          debugPrint('========================================================');
          debugPrint('');

          final base64Audio = base64Encode(bytes);
          final payload = AppContextCollector.instance.collectPayload();
          await processAssistantAudio(base64Audio, payload: payload);
          return;
        }
      } catch (fileErr) {
        debugPrint('[VoiceCommandController] Read audio file error: $fileErr');
      }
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

    VoiceAssistantResult? result;
    try {
      final contextPayload =
          payload ?? AppContextCollector.instance.collectPayload();
      result = await _service.assistantWithAudio(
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
    } on RateLimitError catch (_) {
      final msg = 'Bạn thao tác quá nhanh, vui lòng đợi một chút rồi thử lại.';
      unawaited(SystemSettingsManager.instance.speakAndWait(msg));
      _handleError(msg);
      return;
    } catch (e) {
      debugPrint('[VoiceCommandController] API Audio Request Error: $e');
      final isNetworkErr = e.toString().contains('SocketException') ||
          e.toString().contains('ClientException') ||
          e.toString().contains('TimeoutException') ||
          e.toString().contains('Software caused connection abort') ||
          e.toString().contains('unreachable');
      final errorMsg = isNetworkErr
          ? 'Không có kết nối Internet hoặc máy chủ không phản hồi. Vui lòng kiểm tra lại mạng.'
          : 'Không thể xử lý lệnh giọng nói. Vui lòng thử lại sau.';
      _handleError(errorMsg);
      return;
    } finally {
      if (result == null) {
        VolumeButtonDetector.resetAndroidRecordingState();
        _isProcessingCommand = false;
        if (_state != VoiceCommandState.listening) {
          _setState(VoiceCommandState.idle);
        }
      }
    }

    try {
      // 1. Chuyển trạng thái về completed và mở khóa mic cho phép ra lệnh mới ngay lập tức
      _setState(VoiceCommandState.completed);
      VolumeButtonDetector.resetAndroidRecordingState();
      _isProcessingCommand = false;

      Future.delayed(const Duration(milliseconds: 300), () {
        if (_state == VoiceCommandState.completed) {
          _setState(VoiceCommandState.idle);
        }
      });

      // 2. Tự động thực thi hành động trên Flutter Client
      await VoiceActionExecutor.instance.execute(result);
    } catch (execErr) {
      debugPrint('[VoiceCommandController] Audio Executor Error: $execErr');
    } finally {
      VolumeButtonDetector.resetAndroidRecordingState();
      _isProcessingCommand = false;
      if (_state != VoiceCommandState.listening) {
        _setState(VoiceCommandState.idle);
      }
    }
  }

  /// Gửi văn bản câu lệnh kèm ngữ cảnh tới AI Assistant API và tự động thực thi.
  Future<void> processAssistantText(
    String text, {
    Map<String, dynamic>? payload,
  }) async {
    if (text.trim().isEmpty) return;
    _setState(VoiceCommandState.processing);

    final contextPayload =
        payload ?? AppContextCollector.instance.collectPayload();

    // 1. ƯU TIÊN KIỂM TRA LUẬT CỨNG TRÊN MOBILE TRƯỚC (EDGE INTENT ENGINE <1ms)
    final localResult = LocalVoiceRuleMatcher.match(
      text,
      contextPayload: contextPayload,
    );

    if (localResult != null) {
      debugPrint('');
      debugPrint('========================================================');
      debugPrint('⚡ [LOCAL EDGE VOICE ENGINE]: Khớp luật giọng nói trên máy!');
      debugPrint('🎤 [CÂU LỆNH]: "$text"');
      debugPrint('🎯 [LOCAL INTENT]: ${localResult.intent}');
      debugPrint('⚙️ [PARAMETERS]: ${localResult.parameters}');
      debugPrint('🔊 [PHẢN HỒI]: "${localResult.speechResponse}"');
      debugPrint('========================================================');
      debugPrint('');

      onAssistantResult?.call(localResult);

      try {
        _setState(VoiceCommandState.completed);
        _isProcessingCommand = false;

        Future.delayed(const Duration(milliseconds: 300), () {
          if (_state == VoiceCommandState.completed) {
            _setState(VoiceCommandState.idle);
          }
        });

        // Thực thi ngay lập tức trên máy với độ trễ cực thấp
        await VoiceActionExecutor.instance.execute(localResult);
      } catch (execErr) {
        debugPrint('[VoiceCommandController] Local Executor Error: $execErr');
      } finally {
        _isProcessingCommand = false;
        if (_state != VoiceCommandState.listening) {
          _setState(VoiceCommandState.idle);
        }
      }
      return;
    }

    // 2. NẾU CÂU LỆNH PHỨC TẠP / HỎI ĐÁP / CẦN HIỂU NGỮ CẢNH: GỬI SANG GEMINI LLM API
    debugPrint('📡 [FALLBACK TO GEMINI AI]: Gửi câu lệnh phức tạp sang Server AI...');
    VoiceAssistantResult? result;
    try {
      // Chuẩn hóa các từ đồng nghĩa như "video", "clip", "phim" thành "bài học audio" khi gửi sang server AI
      var queryToSend = text;
      final lower = text.toLowerCase();
      if (lower.contains('video') || lower.contains('clip') || lower.contains('phim')) {
        queryToSend = queryToSend
            .replaceAll(RegExp(r'\bvideo\b', caseSensitive: false), 'bài học audio')
            .replaceAll(RegExp(r'\bclip\b', caseSensitive: false), 'bài học audio')
            .replaceAll(RegExp(r'\bphim\b', caseSensitive: false), 'bài học audio');
      }

      result = await _service.assistantWithText(
        queryToSend,
        context: contextPayload,
      );
      debugPrint('[VoiceCommandController] Assistant result: $result');

      onAssistantResult?.call(result);
    } on RateLimitError catch (_) {
      final msg = 'Bạn thao tác quá nhanh, vui lòng đợi một chút rồi thử lại.';
      await SystemSettingsManager.instance.speakAndWait(msg);
      _handleError(msg);
      return;
    } catch (e) {
      debugPrint('[VoiceCommandController] API Text Request Error: $e');
      final isNetworkErr = e.toString().contains('SocketException') ||
          e.toString().contains('ClientException') ||
          e.toString().contains('TimeoutException') ||
          e.toString().contains('Software caused connection abort') ||
          e.toString().contains('unreachable');
      final errorMsg = isNetworkErr
          ? 'Không có kết nối Internet hoặc máy chủ không phản hồi. Vui lòng kiểm tra lại mạng.'
          : 'Không thể xử lý lệnh giọng nói. Vui lòng thử lại sau.';
      _handleError(errorMsg);
      return;
    } finally {
      if (result == null) {
        _isProcessingCommand = false;
        if (_state != VoiceCommandState.listening) {
          _setState(VoiceCommandState.idle);
        }
      }
    }

    try {
      _setState(VoiceCommandState.completed);
      _isProcessingCommand = false;

      Future.delayed(const Duration(milliseconds: 300), () {
        if (_state == VoiceCommandState.completed) {
          _setState(VoiceCommandState.idle);
        }
      });

      // Tự động thực thi hành động trên Flutter Client
      await VoiceActionExecutor.instance.execute(result);
    } catch (execErr) {
      debugPrint('[VoiceCommandController] Text Executor Error: $execErr');
    } finally {
      _isProcessingCommand = false;
      if (_state != VoiceCommandState.listening) {
        _setState(VoiceCommandState.idle);
      }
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
    try {
      HapticFeedback.vibrate();
      SystemSettingsManager.instance.speak(message);
    } catch (_) {}
    onError?.call(message);
    if (_state != VoiceCommandState.listening) {
      _setState(VoiceCommandState.idle);
    }
  }
}
