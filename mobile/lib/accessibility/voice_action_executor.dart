import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/services/supabase_service.dart';
import '../core/services/voice_command_service.dart';
import '../core/utils/app_navigator.dart';
import '../data/models/lesson_model.dart';
import '../presentation/screens/audio/audio_screen.dart';
import '../presentation/screens/channel/channel_detail_screen.dart';
import '../presentation/screens/channel/channel_tab.dart';
import '../presentation/screens/favorite/favorite_tab.dart';
import '../presentation/screens/playlist/playlist_detail_screen.dart';

import 'app_context_collector.dart';
import 'global_audio_controller.dart';
import 'system_settings_manager.dart';

/// Delegate Callback hỗ trợ thực thi các hành động hệ thống từ Voice Assistant
abstract class VoiceActionDelegate {
  void onNavigateTo(String target);
  void onPlayIndex(int index);
  void onSearch(String query);
  void onControlPlayer(String action, dynamic value);
  void onSelectQuizOption(String option);
  void onToggleFavorite();
  void onAdjustSetting(String setting, dynamic value);
}

/// Bộ khớp luật cứng siêu tốc (Fast-Path Rule Matcher) cho ứng dụng Mobile.
/// Giúp xử lý tức thì các câu lệnh quen thuộc (Lịch sử, Trang chủ, Yêu thích, Điều khiển phát...)
/// với độ trễ siêu thấp < 10ms và độ chính xác 100%, bỏ qua các câu trả lời xã giao chung chung của AI.
class VoiceRuleMatcher {
  static VoiceAssistantResult? matchRule(String rawText) {
    if (rawText.trim().isEmpty) return null;
    final text = rawText.toLowerCase().trim();

    // 0. Luật cứng Thoát ứng dụng (Exit App)
    if (text.contains('thoát ứng dụng') ||
        text.contains('thoát app') ||
        text.contains('tắt ứng dụng') ||
        text.contains('tắt app') ||
        text.contains('đóng ứng dụng') ||
        text.contains('exit app') ||
        text.contains('thoát khỏi ứng dụng')) {
      return const VoiceAssistantResult(
        intent: 'exit_app',
        parameters: {},
        speechResponse: 'Đang thoát ứng dụng.',
      );
    }

    // 0.1. Luật cứng Phát lại bài vừa nghe (Play Recent History)
    if (text.contains('phát lại audio') ||
        text.contains('phát lại bài') ||
        text.contains('phát bài vừa nghe') ||
        text.contains('nghe lại bài') ||
        text.contains('nghe lại audio') ||
        text.contains('mở audio gần nhất') ||
        text.contains('mở lại audio') ||
        text.contains('mở bài gần nhất') ||
        text.contains('mở bài vừa nghe') ||
        text.contains('phát audio gần nhất') ||
        text.contains('phát audio vừa nghe') ||
        text.contains('nghe audio gần nhất') ||
        text.contains('mở audio vừa nghe')) {
      return const VoiceAssistantResult(
        intent: 'play_history_index',
        parameters: {'index': 0},
        speechResponse: 'Đang mở audio bạn nghe gần nhất.',
      );
    }

    // 0.2. Luật cứng Tìm kiếm thông minh (Smart Search)
    if (text.startsWith('tôi muốn tìm') ||
        text.startsWith('tìm kiếm') ||
        text.startsWith('tìm audio') ||
        text.startsWith('tìm video') ||
        text.startsWith('tìm bài') ||
        (text.startsWith('tìm ') && !text.contains('tìm thấy'))) {
      final query = text
          .replaceAll(RegExp(r'^(tôi muốn tìm kiếm|tôi muốn tìm|tìm kiếm|tìm audio|tìm video|tìm bài học|tìm bài|tìm)\s+'), '')
          .trim();
      if (query.isNotEmpty) {
        return VoiceAssistantResult(
          intent: 'search',
          parameters: {'query': query},
          speechResponse: 'Đang tìm kiếm bài học $query.',
        );
      }
    }

    // 1. Luật cứng Chuyển trang (Navigation)
    if (text.contains('lịch sử') || text.contains('lich su')) {
      return const VoiceAssistantResult(
        intent: 'navigate',
        parameters: {'target': 'history_tab'},
        speechResponse: 'Đã chuyển đến trang lịch sử nghe.',
      );
    }

    if (text.contains('trang chủ') || text.contains('trang chu') || text.contains('về nhà') || text.contains('về home')) {
      return const VoiceAssistantResult(
        intent: 'navigate',
        parameters: {'target': 'home_tab'},
        speechResponse: 'Đã chuyển về trang chủ.',
      );
    }

    if (text.contains('yêu thích') || text.contains('yeu thich') || text.contains('bài thích')) {
      return const VoiceAssistantResult(
        intent: 'navigate',
        parameters: {'target': 'favorite_tab'},
        speechResponse: 'Đã chuyển đến trang bài học yêu thích.',
      );
    }

    if (text.contains('cộng đồng') || text.contains('cong dong')) {
      return const VoiceAssistantResult(
        intent: 'navigate',
        parameters: {'target': 'community_tab'},
        speechResponse: 'Đã chuyển đến trang cộng đồng.',
      );
    }

    if (text.contains('kênh') || text.contains('kenh') || text.contains('kênh nội dung')) {
      return const VoiceAssistantResult(
        intent: 'navigate',
        parameters: {'target': 'channel_tab'},
        speechResponse: 'Đã chuyển đến trang kênh nội dung.',
      );
    }

    if (text.contains('cài đặt') || text.contains('cai dat') || text.contains('thiết lập')) {
      return const VoiceAssistantResult(
        intent: 'navigate',
        parameters: {'target': 'settings_tab'},
        speechResponse: 'Đã mở trang cài đặt hệ thống.',
      );
    }

    if (text.contains('thông báo') || text.contains('thong bao')) {
      return const VoiceAssistantResult(
        intent: 'navigate',
        parameters: {'target': 'notification_tab'},
        speechResponse: 'Đã mở trang thông báo.',
      );
    }

    if (text.contains('danh sách phát') || text.contains('danh sach phat') || text.contains('playlist')) {
      return const VoiceAssistantResult(
        intent: 'navigate',
        parameters: {'target': 'playlist_tab'},
        speechResponse: 'Đang mở trang danh sách phát.',
      );
    }

    // 2. Luật cứng Điều khiển Trình phát Âm thanh (Audio Player Controls)
    if (text.contains('tạm dừng') || text.contains('dừng lại') || text.contains('dừng bài') || text.contains('pause')) {
      return const VoiceAssistantResult(
        intent: 'control_player',
        parameters: {'action': 'pause'},
        speechResponse: 'Đã tạm dừng phát âm thanh.',
      );
    }

    if (text.contains('tiếp tục') || text.contains('nghe tiếp') || text.contains('phát tiếp') || text.contains('play')) {
      return const VoiceAssistantResult(
        intent: 'control_player',
        parameters: {'action': 'play'},
        speechResponse: 'Đang tiếp tục phát âm thanh.',
      );
    }

    if (text.contains('tiếp theo') || text.contains('bài tiếp') || text.contains('qua bài') || text.contains('next')) {
      return const VoiceAssistantResult(
        intent: 'control_player',
        parameters: {'action': 'next'},
        speechResponse: 'Đã chuyển sang bài học tiếp theo.',
      );
    }

    if (text.contains('bài trước') || text.contains('lùi bài') || text.contains('previous')) {
      return const VoiceAssistantResult(
        intent: 'control_player',
        parameters: {'action': 'previous'},
        speechResponse: 'Đã quay lại bài học trước.',
      );
    }

    // 3. Luật cứng Tua thời gian bài học (Seek / Forward / Rewind)
    if (text.contains('tua đến') || text.contains('tua tới vị trí')) {
      final secs = _extractSecondsFromText(text, defaultSeconds: 0);
      return VoiceAssistantResult(
        intent: 'control_player',
        parameters: {'action': 'seek', 'value': secs},
        speechResponse: 'Đã tua đến thời điểm ${_formatSecondsToText(secs)}.',
      );
    }

    if (text.contains('tua lùi') || text.contains('xả lùi') || text.contains('lùi lại') || text.contains('tua lùi')) {
      final secs = _extractSecondsFromText(text, defaultSeconds: 10);
      return VoiceAssistantResult(
        intent: 'control_player',
        parameters: {'action': 'rewind', 'value': secs},
        speechResponse: 'Đã tua lùi ${_formatSecondsToText(secs)}.',
      );
    }

    if (text.contains('tua nhanh') || text.contains('tua tới') || text.contains('tua thêm') || text.contains('tua qua')) {
      final secs = _extractSecondsFromText(text, defaultSeconds: 10);
      return VoiceAssistantResult(
        intent: 'control_player',
        parameters: {'action': 'forward', 'value': secs},
        speechResponse: 'Đã tua nhanh ${_formatSecondsToText(secs)}.',
      );
    }

    // 4. Luật cứng Tìm kiếm Bài học (Search)
    if (text.startsWith('tìm') || text.startsWith('tìm kiếm') || text.startsWith('mở bài')) {
      final query = text.replaceAll(RegExp(r'^(tìm kiếm|tìm|mở bài|mở|nghe)\s+'), '').trim();
      if (query.isNotEmpty) {
        return VoiceAssistantResult(
          intent: 'search',
          parameters: {'query': query},
          speechResponse: 'Đang tìm kiếm bài học $query.',
        );
      }
    }

    return null;
  }

  static int _extractSecondsFromText(String text, {int defaultSeconds = 10}) {
    int total = 0;
    bool found = false;

    final minMatch = RegExp(r'(\d+)\s*(phút|p|min|mins)').firstMatch(text);
    if (minMatch != null) {
      final mins = int.tryParse(minMatch.group(1) ?? '0') ?? 0;
      total += mins * 60;
      found = true;
    }

    final secMatch = RegExp(r'(\d+)\s*(giây|g|s|sec|secs)').firstMatch(text);
    if (secMatch != null) {
      final secs = int.tryParse(secMatch.group(1) ?? '0') ?? 0;
      total += secs;
      found = true;
    }

    if (!found) {
      final numMatch = RegExp(r'(\d+)').firstMatch(text);
      if (numMatch != null) {
        final val = int.tryParse(numMatch.group(1) ?? '0') ?? defaultSeconds;
        total = val;
        found = true;
      }
    }

    return found && total > 0 ? total : defaultSeconds;
  }

  static String _formatSecondsToText(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    if (m > 0 && s > 0) return '$m phút $s giây';
    if (m > 0) return '$m phút';
    return '$s giây';
  }
}

/// Controller trung tâm thực thi lệnh từ AI Voice Assistant và phản hồi cho người dùng
class VoiceActionExecutor {
  VoiceActionExecutor._();
  static final VoiceActionExecutor instance = VoiceActionExecutor._();

  VoiceActionDelegate? _delegate;

  /// Đăng ký delegate xử lý UI/Audio Player
  void registerDelegate(VoiceActionDelegate delegate) {
    _delegate = delegate;
  }

  /// Hủy đăng ký delegate
  void unregisterDelegate(VoiceActionDelegate delegate) {
    if (_delegate == delegate) {
      _delegate = null;
    }
  }

  /// Thực thi kết quả phản hồi từ AI Assistant API
  Future<void> execute(
    VoiceAssistantResult rawResult, {
    BuildContext? context,
    bool isPartOfMultiAction = false,
  }) async {
    // Ưu tiên chạy qua Bộ lọc Luật cứng Fast-Path nếu khớp từ khóa phổ biến
    final rawSpeech = rawResult.speechResponse;
    final transcript = (rawResult.parameters['transcript'] ??
            rawResult.parameters['query'] ??
            rawResult.parameters['text'] ??
            rawResult.parameters['user_speech'] ??
            '')
        .toString();

    final matchedRule = VoiceRuleMatcher.matchRule(transcript) ??
        VoiceRuleMatcher.matchRule(rawSpeech);

    final result = matchedRule ?? rawResult;

    debugPrint(
      '[VoiceActionExecutor] Executing (RuleMatched=${matchedRule != null}) '
      'intent=${result.intent}, speech="${result.speechResponse}", transcript="$transcript"',
    );

    // 1. Kích hoạt phản hồi Rung (Haptic Feedback)
    await HapticFeedback.mediumImpact();

    if (result.intent == 'multi_action' || result.actions.isNotEmpty) {
      for (final action in result.actions) {
        if (context != null && !context.mounted) return;
        await execute(action, context: context, isPartOfMultiAction: true);
        await Future.delayed(const Duration(milliseconds: 150));
      }
      if (result.speechResponse.isNotEmpty) {
        await SystemSettingsManager.instance.speak(result.speechResponse);
      }
      return;
    }

    final intent = result.intent;
    final params = result.parameters;

    // 2. Thực thi hành động tương ứng với Intent
    switch (intent) {
      case 'get_screen_state':
        if (!isPartOfMultiAction) {
          await SystemSettingsManager.instance.speak(result.speechResponse);
        }
        break;

      case 'open_creator_channel':
        final channelName = params['channel_name']?.toString().trim() ?? '';
        final index = params['index'] is int ? params['index'] as int : int.tryParse(params['index']?.toString() ?? '-1') ?? -1;
        final activeLesson = AppContextCollector.instance.activePlayingLesson;

        String? creatorId;
        String? creatorName;

        if (index >= 0 && index < AppContextCollector.instance.followedChannels.length) {
          creatorId = AppContextCollector.instance.followedChannels[index]['id']?.toString();
          creatorName = AppContextCollector.instance.followedChannels[index]['name']?.toString();
        }

        if (creatorId == null && channelName.isNotEmpty) {
          final normalizedSearch = _normalizeText(channelName);
          for (final ch in AppContextCollector.instance.followedChannels) {
            final name = ch['name']?.toString() ?? '';
            final norm = _normalizeText(name);
            if (norm.contains(normalizedSearch) || normalizedSearch.contains(norm)) {
              creatorId = ch['id']?.toString();
              creatorName = name;
              break;
            }
          }

          if (creatorId == null) {
            try {
              final res = await SupabaseService.client
                  .from('profiles')
                  .select('id, full_name, avatar_url')
                  .ilike('full_name', '%$channelName%')
                  .limit(1)
                  .maybeSingle();

              if (res != null) {
                creatorId = res['id']?.toString();
                creatorName = res['full_name']?.toString();
              }
            } catch (e) {
              debugPrint('Error searching creator: $e');
            }
          }
        }

        if (creatorId == null && activeLesson != null) {
          creatorId = activeLesson['creatorId']?.toString();
          creatorName = activeLesson['creatorName']?.toString();
        }

        if (creatorId != null && creatorId.isNotEmpty) {
          final navState = AppNavigator.navigatorKey.currentState;
          if (navState != null) {
            navState.push(
              MaterialPageRoute(
                builder: (_) => CreatorChannelDetailScreen(
                  creatorId: creatorId!,
                  creatorName: creatorName ?? 'Tác giả',
                ),
              ),
            );
            if (!isPartOfMultiAction) {
              await SystemSettingsManager.instance.speak('Đã mở trang kênh nội dung của tác giả ${creatorName ?? ''}.');
            }
            return;
          }
        }

        if (!isPartOfMultiAction) {
          await SystemSettingsManager.instance.speak(
            channelName.isNotEmpty
                ? 'Không tìm thấy kênh tác giả $channelName trong hệ thống.'
                : 'Không tìm thấy thông tin kênh tác giả.',
          );
        }
        break;

      case 'exit_app':
        await SystemSettingsManager.instance.speakAndWait('Đang thoát ứng dụng.');
        try {
          await SystemNavigator.pop();
        } catch (_) {
          exit(0);
        }
        break;

      case 'play_history_index':
      case 'play_recent_history':
        final index = params['index'] is int
            ? params['index'] as int
            : int.tryParse(params['index']?.toString() ?? '0') ?? 0;
        await _playHistoryAtIndex(index, customSpeech: result.speechResponse);
        break;

      case 'unsupported_action':
        await SystemSettingsManager.instance.speak(
          result.speechResponse.isNotEmpty
              ? result.speechResponse
              : 'Chưa thể thực hiện thao tác này.',
        );
        break;

      case 'navigate':
        final target = params['target']?.toString() ?? '';
        if (target.isNotEmpty && target != 'not_exists') {
          _delegate?.onNavigateTo(target);
        } else if (!isPartOfMultiAction) {
          await SystemSettingsManager.instance.speak(
            result.speechResponse.isNotEmpty
                ? result.speechResponse
                : 'Trang bạn yêu cầu không tồn tại.',
          );
        }
        break;

      case 'search':
        final query = params['query']?.toString() ?? '';
        if (query.isNotEmpty) {
          _delegate?.onSearch(query);
        }
        if (!isPartOfMultiAction) {
          await SystemSettingsManager.instance.speak(result.speechResponse);
        }
        break;

      case 'play_index':
        final index = params['index'] is int
            ? params['index'] as int
            : int.tryParse(params['index']?.toString() ?? '0') ?? 0;

        final targetLessonId = AppContextCollector.instance.getLessonIdAtIndex(index);
        final currentScreen = AppContextCollector.instance.currentScreen;
        final isAudioScreenActive = currentScreen == 'audio_screen' ||
            currentScreen == 'audio_screen_comments' ||
            currentScreen == 'audio_screen_related';

        if (!isAudioScreenActive && targetLessonId != null) {
          final navState = AppNavigator.navigatorKey.currentState;
          if (navState != null) {
            navState.push(
              MaterialPageRoute(
                builder: (_) => AudioScreenWidget(lessonId: targetLessonId),
              ),
            );
            if (!isPartOfMultiAction) {
              await SystemSettingsManager.instance.speak(result.speechResponse);
            }
            return;
          }
        }

        final handled = GlobalAudioController.instance.playIndex(index);
        if (!handled) {
          _delegate?.onPlayIndex(index);
        }
        if (!isPartOfMultiAction) {
          await SystemSettingsManager.instance.speak(result.speechResponse);
        }
        break;

      case 'control_player':
        final action = params['action']?.toString() ?? '';
        final value = params['value'];

        bool handled = false;
        if (action == 'pause') {
          handled = GlobalAudioController.instance.pause();
        } else if (action == 'resume' || action == 'play' || action == 'play_continue_listening') {
          final currentScreen = AppContextCollector.instance.currentScreen;
          final isAudioScreenActive = currentScreen == 'audio_screen' ||
              currentScreen == 'audio_screen_comments' ||
              currentScreen == 'audio_screen_related';

          if (!isAudioScreenActive) {
            final lessonId = AppContextCollector.instance.continueListeningLessonId ??
                AppContextCollector.instance.getLessonIdAtIndex(0);
            if (lessonId != null) {
              final navState = AppNavigator.navigatorKey.currentState;
              if (navState != null) {
                navState.push(
                  MaterialPageRoute(
                    builder: (_) => AudioScreenWidget(lessonId: lessonId),
                  ),
                );
                if (!isPartOfMultiAction) {
                  await SystemSettingsManager.instance.speak(result.speechResponse);
                }
                return;
              }
            }
          }

          handled = GlobalAudioController.instance.play();
          if (!handled) {
            final lessonId = AppContextCollector.instance.continueListeningLessonId;
            if (lessonId != null) {
              final navState = AppNavigator.navigatorKey.currentState;
              if (navState != null) {
                navState.push(
                  MaterialPageRoute(
                    builder: (_) => AudioScreenWidget(lessonId: lessonId),
                  ),
                );
                handled = true;
              }
            } else {
              _delegate?.onNavigateTo('lesson_tab');
              handled = true;
            }
          }
        } else if (action == 'forward') {
          final secs = value is num ? value.toInt() : (int.tryParse(value?.toString() ?? '10') ?? 10);
          final playerState = AppContextCollector.instance.playerState;
          final posSecs = (playerState['positionSeconds'] as num?)?.toInt() ?? 0;
          final durationSecs = (playerState['durationSeconds'] as num?)?.toInt() ?? 0;

          if (durationSecs > 0 && (posSecs + secs) >= durationSecs) {
            handled = GlobalAudioController.instance.seekTo(Duration(seconds: durationSecs));
            if (!isPartOfMultiAction) {
              await SystemSettingsManager.instance.speak('Đã tua đến cuối đoạn âm thanh.');
            }
            _delegate?.onControlPlayer(action, value);
            return;
          } else {
            handled = GlobalAudioController.instance.seekBy(Duration(seconds: secs));
          }
        } else if (action == 'rewind') {
          final secs = value is num ? value.toInt() : (int.tryParse(value?.toString() ?? '10') ?? 10);
          final playerState = AppContextCollector.instance.playerState;
          final posSecs = (playerState['positionSeconds'] as num?)?.toInt() ?? 0;

          if (posSecs - secs <= 0) {
            handled = GlobalAudioController.instance.seekTo(Duration.zero);
            if (!isPartOfMultiAction) {
              await SystemSettingsManager.instance.speak('Đã tua lùi về đầu bài học.');
            }
            _delegate?.onControlPlayer(action, value);
            return;
          } else {
            handled = GlobalAudioController.instance.seekBy(Duration(seconds: -secs));
          }
        } else if (action == 'seek') {
          final secs = value is num ? value.toInt() : (int.tryParse(value?.toString() ?? '0') ?? 0);
          final playerState = AppContextCollector.instance.playerState;
          final durationSecs = (playerState['durationSeconds'] as num?)?.toInt() ?? 0;

          if (durationSecs > 0 && secs > durationSecs) {
            final formattedMax = _formatSecondsToMinutes(durationSecs);
            handled = GlobalAudioController.instance.seekTo(Duration(seconds: durationSecs));
            if (!isPartOfMultiAction) {
              await SystemSettingsManager.instance.speak(
                'Bài học này chỉ dài $formattedMax. Đã tua đến cuối đoạn âm thanh.',
              );
            }
            _delegate?.onControlPlayer(action, value);
            return;
          } else {
            handled = GlobalAudioController.instance.seekTo(Duration(seconds: secs));
          }
        } else if (action == 'speed') {
          final spd = value is num ? value.toDouble() : (double.tryParse(value?.toString() ?? '1.0') ?? 1.0);
          handled = GlobalAudioController.instance.setSpeed(spd);
          if (!isPartOfMultiAction) {
            await SystemSettingsManager.instance.speak('Đã chỉnh tốc độ phát bài học audio sang ${spd}x.');
          }
          _delegate?.onControlPlayer(action, value);
          break;
        } else if (action == 'next') {
          handled = GlobalAudioController.instance.next();
        } else if (action == 'previous') {
          handled = GlobalAudioController.instance.previous();
        }

        if (!handled && (action == 'forward' || action == 'rewind' || action == 'seek' || action == 'next' || action == 'previous')) {
          if (!isPartOfMultiAction) {
            await SystemSettingsManager.instance.speak('Không có bài học audio nào đang phát để thực hiện thao tác.');
          }
        } else {
          if (!isPartOfMultiAction) {
            await SystemSettingsManager.instance.speak(result.speechResponse);
          }
        }
        _delegate?.onControlPlayer(action, value);
        break;

      case 'add_favorite':
        if (GlobalAudioController.instance.isFavorite) {
          await SystemSettingsManager.instance.speak('Bài học này đã có trong danh sách yêu thích của bạn trước đây.');
        } else {
          final handled = GlobalAudioController.instance.toggleFavorite(setFavorite: true);
          if (handled) {
            await SystemSettingsManager.instance.speak('Đã thêm bài học vào danh sách yêu thích.');
          } else {
            await SystemSettingsManager.instance.speak('Không có bài học audio nào đang phát để thêm vào yêu thích.');
          }
        }
        _delegate?.onToggleFavorite();
        break;

      case 'remove_favorite':
        if (!GlobalAudioController.instance.isFavorite) {
          await SystemSettingsManager.instance.speak('Bài học này chưa có trong danh sách yêu thích của bạn.');
        } else {
          final handled = GlobalAudioController.instance.toggleFavorite(setFavorite: false);
          if (handled) {
            await SystemSettingsManager.instance.speak('Đã bỏ bài học khỏi danh sách yêu thích.');
          } else {
            await SystemSettingsManager.instance.speak('Không có bài học audio nào đang phát.');
          }
        }
        break;

      case 'follow_creator':
        if (GlobalAudioController.instance.isFollowing) {
          await SystemSettingsManager.instance.speak('Bạn đã theo dõi kênh của tác giả này trước đó.');
        } else {
          final handled = GlobalAudioController.instance.toggleFollow(follow: true);
          if (handled) {
            await SystemSettingsManager.instance.speak('Đã theo dõi kênh tác giả.');
          } else {
            await SystemSettingsManager.instance.speak('Không tìm thấy thông tin tác giả để theo dõi.');
          }
        }
        break;

      case 'unfollow_creator':
        final channelName = params['channel_name']?.toString().trim() ?? '';
        final userId = SupabaseService.currentUserId;

        if (userId != null) {
          String? targetId;
          String? targetName;

          if (channelName.isNotEmpty) {
            final normalizedSearch = _normalizeText(channelName);
            for (final ch in AppContextCollector.instance.followedChannels) {
              final name = ch['name']?.toString() ?? '';
              final norm = _normalizeText(name);
              if (norm.contains(normalizedSearch) || normalizedSearch.contains(norm)) {
                targetId = ch['id']?.toString();
                targetName = name;
                break;
              }
            }

            if (targetId == null) {
              try {
                final profile = await SupabaseService.client
                    .from('profiles')
                    .select('id, full_name')
                    .ilike('full_name', '%$channelName%')
                    .limit(1)
                    .maybeSingle();

                if (profile != null) {
                  targetId = profile['id'].toString();
                  targetName = profile['full_name'].toString();
                }
              } catch (e) {
                debugPrint('Error searching creator to unfollow: $e');
              }
            }
          } else if (GlobalAudioController.instance.isFollowing) {
            final activeLesson = AppContextCollector.instance.activePlayingLesson;
            targetId = activeLesson?['creatorId']?.toString();
            targetName = activeLesson?['creatorName']?.toString();
          }

          if (targetId != null) {
            try {
              await SupabaseService.client
                  .from('follows')
                  .delete()
                  .eq('follower_id', userId)
                  .eq('following_id', targetId);

              await SystemSettingsManager.instance.speak('Đã bỏ theo dõi kênh tác giả ${targetName ?? ''} thành công.');
              ChannelTab.markDirty();
              return;
            } catch (e) {
              debugPrint('Error deleting follow record: $e');
            }
          }
        }

        if (!GlobalAudioController.instance.isFollowing) {
          await SystemSettingsManager.instance.speak(
            channelName.isNotEmpty
                ? 'Không tìm thấy kênh tác giả $channelName trong danh sách bạn đang theo dõi.'
                : 'Bạn chưa theo dõi kênh của tác giả này.',
          );
        } else {
          final handled = GlobalAudioController.instance.toggleFollow(follow: false);
          if (handled) {
            await SystemSettingsManager.instance.speak('Đã bỏ theo dõi kênh tác giả.');
            ChannelTab.markDirty();
          } else {
            await SystemSettingsManager.instance.speak('Không tìm thấy thông tin tác giả.');
          }
        }
        break;

      case 'open_playlist':
        final playlistName = params['playlist_name']?.toString().trim() ?? '';
        final index = params['index'] is int ? params['index'] as int : int.tryParse(params['index']?.toString() ?? '-1') ?? -1;

        String? playlistId;
        String? targetTitle;

        if (index >= 0) {
          playlistId = AppContextCollector.instance.getLessonIdAtIndex(index);
          if (index < AppContextCollector.instance.visibleAudioTitles.length) {
            targetTitle = AppContextCollector.instance.visibleAudioTitles[index];
          }
        }

        if (playlistId == null && playlistName.isNotEmpty) {
          final userId = SupabaseService.currentUserId;
          if (userId != null) {
            try {
              final res = await SupabaseService.client
                  .from('playlists')
                  .select('id, name')
                  .eq('owner_id', userId)
                  .ilike('name', '%$playlistName%')
                  .limit(1)
                  .maybeSingle();

              if (res != null) {
                playlistId = res['id']?.toString();
                targetTitle = res['name']?.toString();
              }
            } catch (e) {
              debugPrint('Error searching playlist: $e');
            }
          }
        }

        if (playlistId != null) {
          final navState = AppNavigator.navigatorKey.currentState;
          if (navState != null) {
            navState.push(
              MaterialPageRoute(
                builder: (_) => PlaylistDetailScreen(
                  playlistId: playlistId!,
                  playlistName: targetTitle ?? playlistName,
                ),
              ),
            );
            await SystemSettingsManager.instance.speak('Đã mở danh sách phát ${targetTitle ?? playlistName}.');
            return;
          }
        }
        await SystemSettingsManager.instance.speak('Không tìm thấy danh sách phát phù hợp.');
        break;

      case 'create_playlist':
        final name = params['name']?.toString().trim() ?? params['playlist_name']?.toString().trim() ?? '';
        if (name.isEmpty) {
          await SystemSettingsManager.instance.speak('Vui lòng đọc tên danh sách phát bạn muốn tạo.');
          return;
        }

        final userId = SupabaseService.currentUserId;
        if (userId == null) {
          await SystemSettingsManager.instance.speak('Vui lòng đăng nhập để tạo danh sách phát.');
          return;
        }

        try {
          final res = await SupabaseService.client.from('playlists').insert({
            'owner_id': userId,
            'name': name,
            'is_default_favorite': false,
          }).select('id, name').single();

          final newId = res['id']?.toString();
          final activeLesson = AppContextCollector.instance.activePlayingLesson;

          if (activeLesson != null && activeLesson['id'] != null && newId != null) {
            await SupabaseService.client.from('playlist_items').insert({
              'playlist_id': newId,
              'lesson_id': activeLesson['id'],
            });
            await SystemSettingsManager.instance.speak('Đã tạo danh sách phát "$name" và lưu bài học vào danh sách.');
          } else {
            await SystemSettingsManager.instance.speak('Đã tạo danh sách phát "$name" mới thành công.');
          }
          FavoriteTab.markDirty();
        } catch (e) {
          await SystemSettingsManager.instance.speak('Không thể tạo danh sách phát: $e');
        }
        break;

      case 'add_playlist':
        final targetName = params['playlist_name']?.toString().trim() ?? '';
        final activeLesson = AppContextCollector.instance.activePlayingLesson;

        if (activeLesson == null || activeLesson['id'] == null) {
          await SystemSettingsManager.instance.speak('Không có bài học audio nào đang phát để thêm vào danh sách phát.');
          return;
        }

        final lessonId = activeLesson['id'].toString();
        final userId = SupabaseService.currentUserId;

        if (userId == null) {
          await SystemSettingsManager.instance.speak('Vui lòng đăng nhập để thêm vào danh sách phát.');
          return;
        }

        if (targetName.isNotEmpty) {
          try {
            final res = await SupabaseService.client
                .from('playlists')
                .select('id, name')
                .eq('owner_id', userId)
                .ilike('name', '%$targetName%')
                .limit(1)
                .maybeSingle();

            if (res != null) {
              final plId = res['id'].toString();
              final plName = res['name'].toString();

              final existing = await SupabaseService.client
                  .from('playlist_items')
                  .select('id')
                  .eq('playlist_id', plId)
                  .eq('lesson_id', lessonId)
                  .maybeSingle();

              if (existing != null) {
                await SystemSettingsManager.instance.speak('Bài học này đã có sẵn trong danh sách phát $plName.');
                return;
              }

              await SupabaseService.client.from('playlist_items').insert({
                'playlist_id': plId,
                'lesson_id': lessonId,
              });

              await SystemSettingsManager.instance.speak('Đã lưu bài học vào danh sách phát $plName thành công.');
              return;
            } else {
              await SystemSettingsManager.instance.speak(
                'Không tìm thấy danh sách phát $targetName. Bạn có muốn tạo danh sách phát mới tên $targetName không?'
              );
              return;
            }
          } catch (e) {
            debugPrint('Error adding to playlist: $e');
          }
        }

        final handled = GlobalAudioController.instance.openPlaylistDialog();
        if (!handled) {
          await SystemSettingsManager.instance.speak('Vui lòng mở giao diện bài học audio để lưu vào danh sách phát.');
        }
        break;

      case 'adjust_setting':
        final setting = params['setting']?.toString() ?? '';
        final value = params['value'];

        if (setting == 'tts_speed' || setting == 'speech_rate') {
          final spd = value is num ? value.toDouble() : (double.tryParse(value?.toString() ?? '1.0') ?? 1.0);
          await SystemSettingsManager.instance.setSpeechRate(spd);
          await SystemSettingsManager.instance.speak('Đã chỉnh tốc độ giọng đọc phản hồi AI sang ${spd}x.');
        } else if (setting == 'audio_speed' || setting == 'player_speed') {
          final spd = value is num ? value.toDouble() : (double.tryParse(value?.toString() ?? '1.0') ?? 1.0);
          GlobalAudioController.instance.setSpeed(spd);
          await SystemSettingsManager.instance.speak('Đã chỉnh tốc độ phát bài học audio sang ${spd}x.');
        } else if (setting == 'ai_voice' || setting == 'ai_voice_enabled' || setting == 'tts_enabled') {
          final str = value?.toString().toLowerCase().trim() ?? '';
          final enabled = value == true || value == 1 || str == 'true' || str == '1' || str == 'on' || str == 'enable';
          if (!enabled) {
            await SystemSettingsManager.instance.speak('Đã tắt giọng phản hồi AI.');
            await SystemSettingsManager.instance.setAiVoiceEnabled(false);
          } else {
            await SystemSettingsManager.instance.setAiVoiceEnabled(true);
            await SystemSettingsManager.instance.speak('Đã bật giọng phản hồi AI thành công.');
          }
        } else {
          await SystemSettingsManager.instance.speak(result.speechResponse);
        }

        _delegate?.onAdjustSetting(setting, value);
        break;

      case 'delete_playlist':
        final playlistName = params['playlist_name']?.toString().trim() ?? '';
        final index = params['index'] is int ? params['index'] as int : int.tryParse(params['index']?.toString() ?? '-1') ?? -1;

        final userId = SupabaseService.currentUserId;
        if (userId == null) {
          await SystemSettingsManager.instance.speak('Vui lòng đăng nhập để xóa danh sách phát.');
          return;
        }

        String? targetId;
        String? targetTitle;

        if (index >= 0 && index < AppContextCollector.instance.visiblePlaylists.length) {
          targetId = AppContextCollector.instance.visiblePlaylists[index]['id']?.toString();
          targetTitle = AppContextCollector.instance.visiblePlaylists[index]['name']?.toString();
        }

        if (targetId == null && playlistName.isNotEmpty) {
          final normalizedSearch = _normalizeText(playlistName);
          for (final pl in AppContextCollector.instance.visiblePlaylists) {
            final name = pl['name']?.toString() ?? '';
            final norm = _normalizeText(name);
            if (norm.contains(normalizedSearch) || normalizedSearch.contains(norm)) {
              if (pl['isDefaultFavorite'] == true) {
                await SystemSettingsManager.instance.speak('Không thể xóa danh sách bài học Yêu thích mặc định.');
                return;
              }
              targetId = pl['id']?.toString();
              targetTitle = name;
              break;
            }
          }

          if (targetId == null) {
            try {
              final res = await SupabaseService.client
                  .from('playlists')
                  .select('id, name, is_default_favorite')
                  .eq('owner_id', userId)
                  .ilike('name', '%$playlistName%')
                  .limit(1)
                  .maybeSingle();

              if (res != null) {
                if (res['is_default_favorite'] == true) {
                  await SystemSettingsManager.instance.speak('Không thể xóa danh sách bài học Yêu thích mặc định.');
                  return;
                }
                targetId = res['id']?.toString();
                targetTitle = res['name']?.toString();
              }
            } catch (e) {
              debugPrint('Error finding playlist to delete: $e');
            }
          }
        }

        if (targetId != null) {
          try {
            await SupabaseService.client.from('playlist_items').delete().eq('playlist_id', targetId);
            await SupabaseService.client.from('playlists').delete().eq('id', targetId);
            await SystemSettingsManager.instance.speak('Đã xóa danh sách phát ${targetTitle ?? playlistName} thành công.');
            FavoriteTab.markDirty();
            return;
          } catch (e) {
            await SystemSettingsManager.instance.speak('Không thể xóa danh sách phát: $e');
            return;
          }
        }

        await SystemSettingsManager.instance.speak(
          playlistName.isNotEmpty
              ? 'Không tìm thấy danh sách phát $playlistName để xóa.'
              : 'Không tìm thấy danh sách phát phù hợp để xóa.',
        );
        break;

      case 'remove_playlist_item':
        final lessonTitle = params['lesson_title']?.toString().trim() ?? params['query']?.toString().trim() ?? '';
        final playlistName = params['playlist_name']?.toString().trim() ?? AppContextCollector.instance.activePlaylistName ?? '';
        final index = params['index'] is int ? params['index'] as int : int.tryParse(params['index']?.toString() ?? '-1') ?? -1;

        final userId = SupabaseService.currentUserId;
        if (userId == null) {
          await SystemSettingsManager.instance.speak('Vui lòng đăng nhập để thao tác với danh sách phát.');
          return;
        }

        String? targetPlaylistId = AppContextCollector.instance.activePlaylistId;
        String? targetPlaylistName = playlistName;

        if (targetPlaylistId == null && playlistName.isNotEmpty) {
          final normalizedSearch = _normalizeText(playlistName);
          for (final pl in AppContextCollector.instance.visiblePlaylists) {
            final name = pl['name']?.toString() ?? '';
            if (_normalizeText(name).contains(normalizedSearch)) {
              targetPlaylistId = pl['id']?.toString();
              targetPlaylistName = name;
              break;
            }
          }
          if (targetPlaylistId == null) {
            try {
              final res = await SupabaseService.client
                  .from('playlists')
                  .select('id, name')
                  .eq('owner_id', userId)
                  .ilike('name', '%$playlistName%')
                  .limit(1)
                  .maybeSingle();
              if (res != null) {
                targetPlaylistId = res['id']?.toString();
                targetPlaylistName = res['name']?.toString();
              }
            } catch (e) {
              debugPrint('Error finding playlist: $e');
            }
          }
        }

        if (targetPlaylistId == null) {
          await SystemSettingsManager.instance.speak('Vui lòng mở danh sách phát để chọn bài muốn xóa.');
          return;
        }

        String? targetLessonId;
        String? targetLessonTitle;

        final activeItems = AppContextCollector.instance.activePlaylistItems;
        if (index >= 0 && index < activeItems.length) {
          targetLessonId = activeItems[index]['id']?.toString() ?? activeItems[index]['lesson_id']?.toString();
          targetLessonTitle = activeItems[index]['title']?.toString();
        }

        if (targetLessonId == null && lessonTitle.isNotEmpty) {
          final normLessonSearch = _normalizeText(lessonTitle);
          for (final item in activeItems) {
            final t = (item['title'] ?? item['name'] ?? '').toString();
            if (_normalizeText(t).contains(normLessonSearch)) {
              targetLessonId = item['id']?.toString() ?? item['lesson_id']?.toString();
              targetLessonTitle = t;
              break;
            }
          }

          if (targetLessonId == null) {
            try {
              final itemsRes = await SupabaseService.client
                  .from('playlist_items')
                  .select('id, lesson_id, lessons(id, title)')
                  .eq('playlist_id', targetPlaylistId);

              for (final row in (itemsRes as List)) {
                if (row['lessons'] is Map) {
                  final t = row['lessons']['title']?.toString() ?? '';
                  if (_normalizeText(t).contains(normLessonSearch)) {
                    targetLessonId = row['lesson_id']?.toString();
                    targetLessonTitle = t;
                    break;
                  }
                }
              }
            } catch (e) {
              debugPrint('Error searching playlist item: $e');
            }
          }
        }

        if (targetLessonId != null) {
          try {
            await SupabaseService.client
                .from('playlist_items')
                .delete()
                .eq('playlist_id', targetPlaylistId)
                .eq('lesson_id', targetLessonId);

            await SystemSettingsManager.instance.speak(
              'Đã xóa bài ${targetLessonTitle ?? lessonTitle} khỏi danh sách phát ${targetPlaylistName ?? ''} thành công.',
            );
            FavoriteTab.markDirty();
            return;
          } catch (e) {
            await SystemSettingsManager.instance.speak('Không thể xóa bài học khỏi danh sách phát: $e');
            return;
          }
        }

        await SystemSettingsManager.instance.speak(
          'Không tìm thấy bài ${lessonTitle.isNotEmpty ? lessonTitle : ''} trong danh sách phát ${targetPlaylistName ?? ''}.',
        );
        break;

      case 'read_screen_content':
        final screen = AppContextCollector.instance.currentScreen;
        final summary = _buildFullContentReadingText(screen);
        await SystemSettingsManager.instance.speak(summary);
        break;

      case 'rename_user_profile':
        final newName = params['new_name']?.toString().trim() ?? params['name']?.toString().trim() ?? '';
        if (newName.isEmpty) {
          await SystemSettingsManager.instance.speak('Vui lòng đọc tên mới bạn muốn thay đổi.');
          return;
        }
        final userId = SupabaseService.currentUserId;
        if (userId == null) {
          await SystemSettingsManager.instance.speak('Vui lòng đăng nhập để đổi tên tài khoản.');
          return;
        }
        try {
          await SupabaseService.client.from('profiles').update({
            'full_name': newName,
          }).eq('id', userId);
          await SystemSettingsManager.instance.speak('Đã đổi tên tài khoản của bạn thành $newName thành công.');
        } catch (e) {
          await SystemSettingsManager.instance.speak('Không thể đổi tên tài khoản: $e');
        }
        break;

      case 'do_quiz':
        final option = params['option']?.toString().toUpperCase() ?? '';
        if (option.isNotEmpty) {
          _delegate?.onSelectQuizOption(option);
        }
        await SystemSettingsManager.instance.speak(result.speechResponse);
        break;

      case 'qa':
      default:
        final speech = result.speechResponse.trim();
        if (speech.isEmpty || speech == 'Không thể xử lý' || speech == 'Chưa hỗ trợ') {
          final screen = AppContextCollector.instance.currentScreen;
          final summary = _buildFullContentReadingText(screen);
          await SystemSettingsManager.instance.speak(summary);
        } else {
          await SystemSettingsManager.instance.speak(speech);
        }
        break;
    }
  }

  String _buildFullContentReadingText(String screen) {
    final collector = AppContextCollector.instance;
    final titles = collector.visibleAudioTitles;
    final playlists = collector.visiblePlaylists;

    switch (screen) {
      case 'home_tab':
        var text = 'Bạn đang ở Trang chủ. ';
        if (collector.continueListeningLessonId != null) {
          text += 'Có bài học đang nghe dở. ';
        }
        if (titles.isNotEmpty) {
          text += 'Danh sách bài học đề xuất gồm: ${titles.take(5).join(", ")}.';
        } else {
          text += 'Đang tải danh sách bài học.';
        }
        return text;

      case 'history_tab':
        final history = collector.recentHistory;
        if (history.isNotEmpty) {
          final itemsText = history.take(5).map((e) => e['title']?.toString() ?? '').where((t) => t.isNotEmpty).join(', ');
          return 'Bạn đang ở Lịch sử nghe, gồm các bài học bạn đã nghe gần đây: $itemsText.';
        }
        return 'Bạn đang ở trang Lịch sử nghe. Hiện chưa có lịch sử nghe bài học nào.';

      case 'favorite_tab':
      case 'playlist_tab':
        if (playlists.isNotEmpty) {
          final plNames = playlists.take(5).map((e) => e['name']?.toString() ?? '').where((t) => t.isNotEmpty).join(', ');
          return 'Bạn đang ở trang Yêu thích và Danh sách phát. Các danh sách phát hiện có gồm: $plNames.';
        }
        return 'Bạn đang ở trang Bài học Yêu thích và Danh sách phát.';

      case 'playlist_detail':
        final plName = collector.activePlaylistName ?? 'Danh sách phát';
        final items = collector.activePlaylistItems;
        if (items.isNotEmpty) {
          final itemTitles = items.take(5).map((e) => (e['title'] ?? e['name'] ?? '').toString()).where((t) => t.isNotEmpty).join(', ');
          return 'Bạn đang ở danh sách phát $plName, gồm ${items.length} bài học: $itemTitles.';
        }
        return 'Bạn đang ở danh sách phát $plName. Danh sách phát này hiện đang trống.';

      case 'channel_detail':
        final chName = collector.activeCreatorName ?? 'Tác giả';
        final items = collector.activeCreatorItems;
        if (items.isNotEmpty) {
          final itemTitles = items.take(5).map((e) => (e['title'] ?? '').toString()).where((t) => t.isNotEmpty).join(', ');
          return 'Bạn đang ở kênh nội dung của tác giả $chName, có các bài học gồm: $itemTitles.';
        }
        return 'Bạn đang ở kênh nội dung của tác giả $chName.';

      case 'audio_screen':
        final lesson = collector.activePlayingLesson;
        final title = lesson?['title'] ?? collector.playerState['currentTitle'] ?? '';
        final creator = lesson?['creatorName'] ?? collector.playerState['creatorName'] ?? '';
        final pos = (collector.playerState['positionSeconds'] as num?)?.toInt() ?? 0;
        final dur = (collector.playerState['durationSeconds'] as num?)?.toInt() ?? 0;
        final formattedPos = _formatSecondsToMinutes(pos);
        final formattedDur = _formatSecondsToMinutes(dur);
        return 'Bạn đang nghe bài học $title của tác giả $creator. Đã phát $formattedPos trên tổng số $formattedDur.';

      case 'settings_tab':
        return 'Bạn đang ở trang Cài đặt hệ thống và Tài khoản cá nhân. Bạn có thể bật tắt giọng phản hồi AI, nút mic và điều chỉnh tốc độ giọng đọc.';

      case 'notification_tab':
        final notifs = collector.notificationsList;
        if (notifs.isNotEmpty) {
          final notifTexts = notifs.take(3).map((n) => (n['title'] ?? n['message'] ?? '').toString()).where((t) => t.isNotEmpty).join(', ');
          return 'Bạn đang ở trang Thông báo, có các thông báo gồm: $notifTexts.';
        }
        return 'Bạn đang ở trang Thông báo. Hiện chưa có thông báo mới nào.';

      default:
        return 'Bạn đang ở ứng dụng ALS Learning.';
    }
  }

  String _normalizeText(String text) {
    var result = text.toLowerCase().trim();
    const vietnamese = [
      'aàáạảãâầấậẩẫăằắặẳẵ',
      'eèéẹẻẽêềếệểễ',
      'iìíịỉĩ',
      'oòóọỏõôồốộổỗơờớợởỡ',
      'uùúụủũưừứựửữ',
      'yỳýỵỷỹ',
      'dđ'
    ];
    for (final group in vietnamese) {
      final char = group[0];
      for (int i = 1; i < group.length; i++) {
        result = result.replaceAll(group[i], char);
      }
    }
    return result.replaceAll(RegExp(r'[^a-z0-9\s]'), '').trim();
  }

  String _formatSecondsToMinutes(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    if (s == 0) return '$m phút';
    return '$m phút $s giây';
  }

  Future<void> _playHistoryAtIndex(int index, {String? customSpeech}) async {
    final recentHistory = AppContextCollector.instance.recentHistory;
    String? lessonId;
    String? lessonTitle;
    LessonModel? initialLesson;

    // 1. Kiểm tra trong bộ nhớ tạm recentHistory của AppContextCollector (index 0 = mới nhất)
    if (index >= 0 && index < recentHistory.length) {
      final item = recentHistory[index];
      lessonId = item['id']?.toString();
      lessonTitle = item['title']?.toString();
      try {
        if (item.containsKey('audio_url') && item.containsKey('creator_id')) {
          initialLesson = LessonModel.fromJson(item);
        }
      } catch (_) {}
    }

    // 2. Truy vấn trực tiếp Supabase theo chỉ số index lấy đầy đủ LessonModel & thông tin tác giả
    final userId = SupabaseService.currentUserId;
    if (userId != null) {
      try {
        final res = await SupabaseService.client
            .from('listening_history')
            .select('lesson_id, lessons(*, profiles!lessons_creator_id_fkey(full_name, avatar_url))')
            .eq('user_id', userId)
            .order('listened_at', ascending: false)
            .range(index, index)
            .maybeSingle();

        if (res != null) {
          lessonId = res['lesson_id']?.toString() ?? lessonId;
          if (res['lessons'] is Map) {
            final lessonMap = Map<String, dynamic>.from(res['lessons']);
            lessonTitle = lessonMap['title']?.toString() ?? lessonTitle;
            try {
              initialLesson = LessonModel.fromJson(lessonMap);
            } catch (e) {
              debugPrint('[VoiceActionExecutor] Error parsing LessonModel: $e');
            }
          }
        }
      } catch (e) {
        debugPrint('[VoiceActionExecutor] Error fetching history at index $index: $e');
      }
    }

    // 3. Fallback lấy bài học mặc định theo vị trí hiển thị
    lessonId ??= AppContextCollector.instance.getLessonIdAtIndex(index);

    // 4. Mở bài học và phát audio kèm metadata nạp sẵn tức thì (Frame 0ms)
    if (lessonId != null && lessonId.isNotEmpty) {
      final navState = AppNavigator.navigatorKey.currentState;
      if (navState != null) {
        navState.push(
          MaterialPageRoute(
            builder: (_) => AudioScreenWidget(
              lessonId: lessonId!,
              initialLesson: initialLesson,
            ),
          ),
        );
        final speechText = customSpeech ??
            (lessonTitle != null && lessonTitle.isNotEmpty
                ? 'Đang mở audio $lessonTitle bạn nghe gần nhất.'
                : 'Đang mở audio bạn vừa nghe gần đây nhất.');
        await SystemSettingsManager.instance.speak(speechText);
        return;
      }
    }

    await SystemSettingsManager.instance.speak(
      'Không tìm thấy bài học phù hợp trong lịch sử nghe của bạn.',
    );
  }
}
