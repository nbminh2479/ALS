import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Kết quả phản hồi từ Voice Navigation API.
class VoiceNavigationResult {
  const VoiceNavigationResult({
    required this.intent,
    required this.target,
  });

  final String intent;
  final String target;

  bool get isNavigate => intent == 'navigate';
  bool get isNext => intent == 'next';
  bool get isPrevious => intent == 'previous';
  bool get isPause => intent == 'pause';
  bool get isNotExists => target == 'not_exists';

  factory VoiceNavigationResult.fromJson(Map<String, dynamic> json) {
    return VoiceNavigationResult(
      intent: (json['intent'] ?? 'navigate').toString(),
      target: (json['target'] ?? '').toString(),
    );
  }

  @override
  String toString() => 'VoiceNavigationResult(intent=$intent, target=$target)';
}

/// Kết quả phản hồi từ Voice Comment API.
class VoiceCommentResult {
  const VoiceCommentResult({
    required this.intent,
    required this.content,
  });

  final String intent;
  final String content;

  bool get isToxic => content == 'toxic_content';
  bool get isValid => content.isNotEmpty && !isToxic;

  factory VoiceCommentResult.fromJson(Map<String, dynamic> json) {
    return VoiceCommentResult(
      intent: (json['intent'] ?? 'comment').toString(),
      content: (json['content'] ?? '').toString(),
    );
  }

  @override
  String toString() => 'VoiceCommentResult(intent=$intent, content=${content.length > 50 ? '${content.substring(0, 50)}...' : content})';
}

/// Kết quả lỗi rate-limit.
class RateLimitError implements Exception {
  const RateLimitError(this.retryAfterMs);
  final int retryAfterMs;

  @override
  String toString() => 'RateLimitError(retryAfterMs=$retryAfterMs)';
}

/// Service giao tiếp với Next.js server (Gemini Live API Agent) cho
/// chức năng điều hướng bằng giọng nói và viết bình luận bằng giọng nói.
///
/// Server endpoint: http://localhost:3002 (hoặc cấu hình qua dart-define).
class VoiceCommandService {
  VoiceCommandService._();

  static final VoiceCommandService instance = VoiceCommandService._();

  /// URL mặc định của Next.js server.
  static const String _serverUrlDefine = String.fromEnvironment(
    'VOICE_SERVER_URL',
    defaultValue: '',
  );

  static const Duration _requestTimeout = Duration(seconds: 10);

  // Persistent HTTP client để tái sử dụng kết nối (Keep-Alive)
  final http.Client _client = http.Client();

  // Cache URL hoạt động gần nhất để tối ưu tốc độ kết nối
  String? _lastWorkingBaseUrl;

  /// Tự động xác định base URL dựa trên platform.
  List<String> get _baseUrls {
    final defined = _serverUrlDefine.trim();
    if (defined.isNotEmpty) return [defined];

    final urls = <String>[];
    // Ưu tiên URL đã kết nối thành công trước đó
    if (_lastWorkingBaseUrl != null) {
      urls.add(_lastWorkingBaseUrl!);
    }

    final defaultUrls = <String>[];
    if (kDebugMode) {
      if (defaultTargetPlatform == TargetPlatform.android) {
        defaultUrls.addAll([
          'http://10.0.2.2:3000', // Android emulator (Local)
          'https://als-voice-server.vercel.app', // Production fallback
        ]);
      } else {
        defaultUrls.addAll([
          'http://127.0.0.1:3000', // Local host
          'https://als-voice-server.vercel.app', // Production fallback
        ]);
      }
    } else {
      if (defaultTargetPlatform == TargetPlatform.android) {
        defaultUrls.addAll([
          'https://als-voice-server.vercel.app', // Production
          'http://10.0.2.2:3000', // Android emulator (Local)
        ]);
      } else {
        defaultUrls.addAll([
          'https://als-voice-server.vercel.app',
          'http://127.0.0.1:3000',
        ]);
      }
    }

    for (final url in defaultUrls) {
      if (!urls.contains(url)) {
        urls.add(url);
      }
    }

    return urls;
  }

  /// Gửi yêu cầu GET nhẹ nhàng để hâm nóng (warm up) server Vercel (tránh Cold Start)
  void warmup() {
    Future.microtask(() async {
      final urls = _baseUrls;
      if (urls.isEmpty) return;
      final targetUrl = urls.first;
      try {
        debugPrint('[VoiceCommand] Warmup request to: $targetUrl');
        await _client.get(Uri.parse(targetUrl)).timeout(const Duration(seconds: 4));
        debugPrint('[VoiceCommand] Warmup success: $targetUrl');
      } catch (e) {
        debugPrint('[VoiceCommand] Warmup error or ignore: $e');
      }
    });
  }

  // ─── Voice Navigation ──────────────────────────────────────────────────────

  /// Gửi audio (base64 PCM16) để điều hướng.
  Future<VoiceNavigationResult> navigateWithAudio(String base64Audio, {String? context}) async {
    final body = <String, dynamic>{'audio': base64Audio};
    if (context != null) {
      body['context'] = context;
    }
    return _navigateRequest(body);
  }

  /// Gửi text (transcript) để điều hướng — dùng khi đã có STT sẵn.
  Future<VoiceNavigationResult> navigateWithText(String text, {String? context}) async {
    final body = <String, dynamic>{'text': text};
    if (context != null) {
      body['context'] = context;
    }
    return _navigateRequest(body);
  }

  Future<VoiceNavigationResult> _navigateRequest(
    Map<String, dynamic> body,
  ) async {
    final response = await _postWithFallback(
      path: '/api/voice/navigate',
      body: body,
      tag: 'Navigate',
    );
    return VoiceNavigationResult.fromJson(response);
  }

  // ─── Voice Comment ─────────────────────────────────────────────────────────

  /// Gửi audio (base64 PCM16) để tạo bình luận.
  Future<VoiceCommentResult> commentWithAudio(String base64Audio) async {
    return _commentRequest({'audio': base64Audio});
  }

  /// Gửi text (ý chính) để tạo bình luận.
  Future<VoiceCommentResult> commentWithText(String text) async {
    return _commentRequest({'text': text});
  }

  Future<VoiceCommentResult> _commentRequest(
    Map<String, dynamic> body,
  ) async {
    final response = await _postWithFallback(
      path: '/api/voice/comment',
      body: body,
      tag: 'Comment',
    );
    return VoiceCommentResult.fromJson(response);
  }

  // ─── Network helpers ───────────────────────────────────────────────────────

  /// POST request with fallback across multiple base URLs (emulator vs device).
  Future<Map<String, dynamic>> _postWithFallback({
    required String path,
    required Map<String, dynamic> body,
    required String tag,
  }) async {
    final urls = _baseUrls;
    Object? lastError;

    for (final baseUrl in urls) {
      final uri = Uri.parse('$baseUrl$path');
      try {
        final stopwatch = Stopwatch()..start();
        debugPrint('[VoiceCommand][$tag] -> POST $uri');

        final response = await _client
            .post(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(body),
            )
            .timeout(_requestTimeout);

        stopwatch.stop();
        debugPrint(
          '[VoiceCommand][$tag] <- status=${response.statusCode} '
          'timeMs=${stopwatch.elapsedMilliseconds}',
        );

        if (response.statusCode == 429) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          throw RateLimitError(
            (data['retryAfterMs'] as num?)?.toInt() ?? 60000,
          );
        }

        if (response.statusCode != 200) {
          throw HttpException(
            'Server returned ${response.statusCode}: ${response.body}',
          );
        }

        // Cache lại URL hoạt động tốt
        _lastWorkingBaseUrl = baseUrl;

        return jsonDecode(response.body) as Map<String, dynamic>;
      } on RateLimitError {
        rethrow;
      } catch (error) {
        lastError = error;
        debugPrint('[VoiceCommand][$tag] !! $uri error=$error');
      }
    }

    throw lastError ?? Exception('All server endpoints unreachable');
  }
}

/// Simple HTTP exception.
class HttpException implements Exception {
  const HttpException(this.message);
  final String message;

  @override
  String toString() => 'HttpException: $message';
}
