import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../config/routes/app_routes.dart';
import '../core/services/community_service.dart';
import '../core/services/supabase_service.dart';
import '../core/services/voice_command_service.dart';
import '../core/utils/app_navigator.dart';
import '../data/models/lesson_model.dart';
import '../presentation/screens/audio/audio_screen.dart';
import '../presentation/screens/audio/community_audio_screen.dart';
import '../presentation/screens/channel/channel_detail_screen.dart';
import '../presentation/screens/channel/channel_tab.dart';
import '../presentation/screens/favorite/favorite_tab.dart';
import '../presentation/screens/history/history_tab.dart';
import '../presentation/screens/home/home_tab.dart';
import '../presentation/screens/playlist/playlist_detail_screen.dart';

import '../presentation/screens/quiz/quiz_screen.dart';
import '../presentation/screens/settings/settings_tab.dart';
import '../presentation/widgets/interactive_quiz_dialog.dart';
import '../presentation/widgets/global_voice_wrapper.dart';
import 'app_context_collector.dart';
import 'global_audio_controller.dart';
import 'global_search_controller.dart';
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
    VoiceAssistantResult result, {
    BuildContext? context,
    bool isPartOfMultiAction = false,
  }) async {
    debugPrint(
      '[VoiceActionExecutor] Executing API intent=${result.intent}, speech="${result.speechResponse}"',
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
        await SystemSettingsManager.instance.speakAndWait(result.speechResponse);
      }
      if (GlobalVoiceWrapper.wasPlayingBeforeVoiceCommand) {
        if (GlobalAudioController.instance.hasDelegate && !GlobalAudioController.instance.isPlaying) {
          GlobalAudioController.instance.play();
        }
        GlobalVoiceWrapper.wasPlayingBeforeVoiceCommand = false;
      }
      return;
    }

    var intent = result.intent;
    final params = result.parameters;

    final normTranscript = _normalizeText(result.userTranscript);
    if (intent == 'qa' || intent == 'unsupported_action' || intent == 'chit_chat' || intent == 'general_question') {
      if (normTranscript.contains('o dau') || normTranscript.contains('dang o') || normTranscript.contains('vi tri')) {
        intent = 'get_screen_location';
      } else if (normTranscript.contains('lam gi') || normTranscript.contains('dung de') || normTranscript.contains('cong dung') || normTranscript.contains('muc dich')) {
        intent = 'describe_screen_purpose';
      } else if (normTranscript.contains('hien thi gi') || normTranscript.contains('thong tin man hinh') || normTranscript.contains('man hinh co gi') || normTranscript.contains('doc man hinh') || normTranscript.contains('doc thong tin')) {
        intent = 'read_screen_info';
      } else if (normTranscript.contains('danh sach phat') && (normTranscript.contains('co') || normTranscript.contains('hien co') || normTranscript.contains('doc') || normTranscript.contains('xem') || normTranscript.contains('liet ke') || normTranscript.contains('dang co'))) {
        intent = 'read_playlists';
      } else if ((normTranscript.contains('theo doi') || normTranscript.contains('follow')) && (normTranscript.contains('chua') || normTranscript.contains('co') || normTranscript.contains('trang thai') || normTranscript.contains('kiem tra'))) {
        intent = 'check_follow_status';
      }
    }

    // 2. Thực thi hành động tương ứng với Intent
    switch (intent) {
      case 'get_screen_location':
      case 'get_screen_state':
        final payload = AppContextCollector.instance.collectPayload();
        final description = _getScreenLocationDescription(payload);
        await SystemSettingsManager.instance.speakAndWait(description);
        break;

      case 'read_screen_info':
        final payload = AppContextCollector.instance.collectPayload();
        final description = _readScreenInfoDescription(payload);
        await SystemSettingsManager.instance.speakAndWait(description);
        break;

      case 'describe_screen_purpose':
      case 'get_screen_purpose':
        final payload = AppContextCollector.instance.collectPayload();
        final description = _describeScreenPurpose(payload);
        await SystemSettingsManager.instance.speakAndWait(description);
        break;

      case 'go_back':
      case 'pop':
      case 'navigate':
        final target = params['target']?.toString().trim() ?? '';
        final isBack = target == 'back' ||
            target == 'previous' ||
            target == 'go_back' ||
            target == 'trở về' ||
            target == 'quay về' ||
            target.contains('trước') ||
            target.contains('quay lại') ||
            target.contains('trở về') ||
            result.speechResponse.contains('quay về') ||
            result.speechResponse.contains('trở về');

        if (isBack) {
          final navState = AppNavigator.navigatorKey.currentState;
          if (navState != null && navState.canPop()) {
            navState.pop();
            await SystemSettingsManager.instance.speakAndWait('Đã quay về giao diện trước.');
          } else if (context != null && Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
            await SystemSettingsManager.instance.speakAndWait('Đã quay về giao diện trước.');
          } else {
            await SystemSettingsManager.instance.speakAndWait('Bạn đang ở trang chủ, không thể quay về trước.');
          }
          break;
        }

        if (target.isNotEmpty) {
          if (_delegate != null) {
            _delegate!.onNavigateTo(target);
          } else {
            await SystemSettingsManager.instance.speakAndWait(
              result.speechResponse.isNotEmpty
                  ? result.speechResponse
                  : 'Đã chuyển đến giao diện ${_getFriendlyScreenName(target)}.',
            );
          }
        }
        break;

      case 'open_topic_list':
        if (HomeTab.isTopicModalOpen) {
          await SystemSettingsManager.instance.speakAndWait('Danh sách chọn chủ đề đang được mở trên màn hình.');
        } else {
          HomeTab.activeOpenTopicListHandler?.call();
          await SystemSettingsManager.instance.speakAndWait('Đã mở danh sách chọn chủ đề.');
        }
        break;

      case 'close_topic_list':
        if (!HomeTab.isTopicModalOpen) {
          await SystemSettingsManager.instance.speakAndWait('Danh sách chọn chủ đề chưa được mở.');
        } else {
          HomeTab.activeCloseTopicListHandler?.call();
        }
        break;

      case 'play_lesson_by_name':
        final query = params['query']?.toString().trim() ?? '';
        if (query.isNotEmpty) {
          final normQuery = _normalizeText(query);
          final lessons = AppContextCollector.instance.collectPayload()['visibleAudioTitles'] as List?;
          int matchedIndex = -1;
          if (lessons != null) {
            for (int i = 0; i < lessons.length; i++) {
              final title = lessons[i]?.toString() ?? '';
              if (_normalizeText(title).contains(normQuery) || normQuery.contains(_normalizeText(title))) {
                matchedIndex = i;
                break;
              }
            }
          }

          if (matchedIndex >= 0) {
            final handled = GlobalAudioController.instance.playIndex(matchedIndex);
            if (!handled) {
              _delegate?.onPlayIndex(matchedIndex);
            }
            final titleStr = lessons![matchedIndex];
            await SystemSettingsManager.instance.speakAndWait('Đang mở audio $titleStr.');
          } else {
            _delegate?.onSearch(query);
            await SystemSettingsManager.instance.speakAndWait('Đang tìm kiếm bài học $query.');
          }
        }
        break;

      case 'open_creator_channel':
        final channelName = params['channel_name']?.toString().trim() ?? '';
        final index = params['index'] is int ? params['index'] as int : int.tryParse(params['index']?.toString() ?? '-1') ?? -1;
        final activeLesson = AppContextCollector.instance.activePlayingLesson;
        final followedChannels = AppContextCollector.instance.followedChannels;

        // Trường hợp người dùng chọn số thứ tự kênh nhưng vượt quá giới hạn
        if (index >= 0 && followedChannels.isNotEmpty && index >= followedChannels.length) {
          await HapticFeedback.vibrate();
          await SystemSettingsManager.instance.speakAndWait(
            'Danh sách kênh bạn đang theo dõi chỉ có ${followedChannels.length} kênh. Vui lòng chọn số thứ tự từ 1 đến ${followedChannels.length}.',
          );
          return;
        }

        if (ChannelTab.activeOpenChannelHandler != null && (index >= 0 || channelName.isNotEmpty)) {
          ChannelTab.activeOpenChannelHandler!(index, channelName);
          return;
        }

        String? creatorId;
        String? creatorName;

        if (index >= 0 && index < followedChannels.length) {
          creatorId = followedChannels[index]['id']?.toString();
          creatorName = followedChannels[index]['name']?.toString();
        }

        if (creatorId == null && channelName.isNotEmpty) {
          final normalizedSearch = _normalizeText(channelName);
          for (final ch in followedChannels) {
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
              await SystemSettingsManager.instance.speakAndWait('Đã mở trang kênh nội dung của tác giả ${creatorName ?? ''}.');
            }
            return;
          }
        }

        if (!isPartOfMultiAction) {
          if (followedChannels.isEmpty) {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait('Bạn chưa theo dõi kênh nội dung nào. Hãy sử dụng tính năng Tìm kiếm để theo dõi các giảng viên yêu thích.');
          } else {
            await SystemSettingsManager.instance.speakAndWait(
              channelName.isNotEmpty
                  ? 'Không tìm thấy kênh tác giả $channelName trong hệ thống.'
                  : 'Không tìm thấy thông tin kênh tác giả.',
            );
          }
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
        await SystemSettingsManager.instance.speakAndWait(
          result.speechResponse.isNotEmpty
              ? result.speechResponse
              : 'Chưa thể thực hiện thao tác này.',
        );
        break;

      case 'search':
        final query = params['query']?.toString().trim() ?? params['keyword']?.toString().trim() ?? '';
        if (query.isEmpty) {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng đọc rõ từ khóa bạn muốn tìm kiếm, ví dụ: "tìm kiếm lập trình Python".');
          return;
        }
        GlobalSearchController.instance.performSearch(query);
        if (!isPartOfMultiAction) {
          await SystemSettingsManager.instance.speakAndWait(
            result.speechResponse.isNotEmpty
                ? result.speechResponse
                : 'Đang thực hiện tìm kiếm bài học cho từ khóa "$query".',
          );
        }
        break;

      case 'clear_search':
      case 'reset_search':
      case 'clear_filter':
        GlobalSearchController.instance.clearSearch();
        await SystemSettingsManager.instance.speakAndWait('Đã xóa từ khóa tìm kiếm và quay về trang chủ.');
        break;

      case 'switch_channel_tab':
      case 'select_channel_tab':
        final tabIndex = params['tab_index'] is int
            ? params['tab_index'] as int
            : (int.tryParse(params['tab_index']?.toString() ?? '0') ?? 0);
        CreatorChannelDetailScreen.activeSwitchTabHandler?.call(tabIndex);
        await HapticFeedback.lightImpact();
        final tabNames = ['Lộ trình và Chặng nhiệm vụ', 'Bảng xếp hạng đua top', 'Bài học và Danh sách phát'];
        final friendlyName = tabIndex >= 0 && tabIndex < 3 ? tabNames[tabIndex] : 'mới';
        await SystemSettingsManager.instance.speakAndWait(
          result.speechResponse.isNotEmpty
              ? result.speechResponse
              : 'Đã chuyển sang tab $friendlyName.',
        );
        break;

      case 'play_mission':
      case 'open_mission':
        final roadmapIdx = params['roadmap_index'] is int
            ? params['roadmap_index'] as int
            : (int.tryParse(params['roadmap_index']?.toString() ?? '0') ?? 0);
        final missionIdx = params['mission_index'] is int
            ? params['mission_index'] as int
            : (int.tryParse(params['mission_index']?.toString() ?? '0') ?? 0);
        final missionTitle = params['mission_title']?.toString() ?? '';

        final roadmaps = AppContextCollector.instance.creatorChannelRoadmaps;
        Map<String, dynamic>? targetMission;
        Map<String, dynamic>? targetRoadmap;

        if (roadmapIdx >= 0 && roadmapIdx < roadmaps.length) {
          targetRoadmap = roadmaps[roadmapIdx];
          final missions = targetRoadmap['missions'] as List?;
          if (missions != null && missionIdx >= 0 && missionIdx < missions.length) {
            targetMission = missions[missionIdx] as Map<String, dynamic>;
          }
        }

        if (targetMission == null && missionTitle.isNotEmpty && roadmaps.isNotEmpty) {
          final normSearch = _normalizeText(missionTitle);
          for (final rm in roadmaps) {
            final missions = rm['missions'] as List?;
            if (missions != null) {
              for (final m in missions) {
                final title = m['title']?.toString() ?? '';
                if (_normalizeText(title).contains(normSearch)) {
                  targetMission = m as Map<String, dynamic>;
                  targetRoadmap = rm;
                  break;
                }
              }
            }
          }
        }

        if (targetMission != null) {
          final isLocked = targetMission['isLocked'] == true || targetRoadmap?['isLocked'] == true;
          if (isLocked) {
            await HapticFeedback.vibrate();
            final reason = targetMission['lockReason'] ?? targetRoadmap?['lockReason'] ?? 'Bạn cần hoàn thành tất cả các chặng trước đó để mở khóa chặng này.';
            await SystemSettingsManager.instance.speakAndWait(
              'Chặng bài học ${targetMission['title']} đang bị khóa. $reason',
            );
            return;
          }

          final lessonId = targetMission['lessonId']?.toString();
          final rmId = targetRoadmap?['id']?.toString() ?? '';
          if (lessonId != null && lessonId.isNotEmpty) {
            final navState = AppNavigator.navigatorKey.currentState;
            if (navState != null) {
              navState.push(
                MaterialPageRoute(
                  builder: (_) => CommunityAudioScreenWidget(
                    lessonId: lessonId,
                    roadmapId: rmId,
                    missionTitle: targetMission!['title']?.toString(),
                  ),
                ),
              );
              await SystemSettingsManager.instance.speakAndWait(
                'Đang mở chặng nhiệm vụ ${targetMission['title']}.',
              );
              return;
            }
          }
        }

        await HapticFeedback.vibrate();
        if (roadmaps.isEmpty) {
          await SystemSettingsManager.instance.speakAndWait('Kênh này hiện chưa có lộ trình chặng nhiệm vụ nào.');
        } else {
          await SystemSettingsManager.instance.speakAndWait('Không tìm thấy chặng nhiệm vụ phù hợp.');
        }
        break;

      case 'join_channel_community':
        final community = AppContextCollector.instance.creatorChannelCommunity;
        if (community == null) {
          await SystemSettingsManager.instance.speakAndWait('Kênh này chưa lập cộng đồng thi đua.');
          return;
        }

        if (community['isFrozen'] == true) {
          await HapticFeedback.vibrate();
          final reason = community['freezeReason'] ?? 'Vi phạm quy chế hệ thống.';
          await SystemSettingsManager.instance.speakAndWait(
            'Không thể gia nhập. Cộng đồng thi đua của kênh hiện đang bị khóa. Lý do: $reason',
          );
          return;
        }

        final communityId = community['id']?.toString();
        if (communityId != null) {
          try {
            await CommunityService.instance.joinCommunity(communityId);
            await SystemSettingsManager.instance.speakAndWait('Đã gia nhập cộng đồng thi đua ${community['name']} thành công!');
          } catch (e) {
            await SystemSettingsManager.instance.speakAndWait('Không thể gia nhập cộng đồng: $e');
          }
        }
        break;

      case 'clear_history':
      case 'delete_history':
        final userId = SupabaseService.currentUserId;
        if (userId == null) {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng đăng nhập để thực hiện xóa lịch sử nghe.');
          return;
        }
        try {
          await SupabaseService.client
              .from('listening_history')
              .delete()
              .eq('user_id', userId);

          HistoryTab.activeClearHistoryHandler?.call();
          await HapticFeedback.mediumImpact();
          await SystemSettingsManager.instance.speakAndWait('Đã xóa toàn bộ lịch sử nghe bài học của bạn thành công.');
        } catch (e) {
          await HapticFeedback.vibrate();
          await SystemSettingsManager.instance.speakAndWait('Không thể xóa lịch sử nghe: $e');
        }
        break;

      case 'remove_history_item':
      case 'delete_history_item':
        final lessonName = params['lesson_name']?.toString().trim() ?? params['query']?.toString().trim() ?? '';
        final index = params['index'] is int ? params['index'] as int : int.tryParse(params['index']?.toString() ?? '-1') ?? -1;

        final recentHistory = AppContextCollector.instance.recentHistory;
        String? targetId;
        String? targetTitle;

        if (index >= 0 && index < recentHistory.length) {
          targetId = recentHistory[index]['id']?.toString();
          targetTitle = recentHistory[index]['title']?.toString();
        } else if (lessonName.isNotEmpty) {
          final normSearch = _normalizeText(lessonName);
          for (final h in recentHistory) {
            final t = h['title']?.toString() ?? '';
            if (_normalizeText(t).contains(normSearch)) {
              targetId = h['id']?.toString();
              targetTitle = t;
              break;
            }
          }
        }

        if (targetId != null) {
          final userId = SupabaseService.currentUserId;
          if (userId != null) {
            try {
              await SupabaseService.client
                  .from('listening_history')
                  .delete()
                  .eq('user_id', userId)
                  .eq('lesson_id', targetId);

              HistoryTab.activeRemoveItemHandler?.call(targetId);
              await HapticFeedback.mediumImpact();
              await SystemSettingsManager.instance.speakAndWait('Đã xóa bài ${targetTitle ?? lessonName} khỏi lịch sử nghe thành công.');
              return;
            } catch (e) {
              await HapticFeedback.vibrate();
              await SystemSettingsManager.instance.speakAndWait('Không thể xóa bài học khỏi lịch sử: $e');
              return;
            }
          }
        }

        await HapticFeedback.vibrate();
        if (recentHistory.isEmpty) {
          await SystemSettingsManager.instance.speakAndWait('Lịch sử nghe bài học của bạn hiện đang trống.');
        } else {
          await SystemSettingsManager.instance.speakAndWait('Không tìm thấy bài học $lessonName trong lịch sử nghe.');
        }
        break;

      case 'read_history_by_date':
        final dateQuery = params['date_query']?.toString().trim().toLowerCase() ?? 'hôm nay';
        final payload = AppContextCollector.instance.collectPayload();
        final historyGrouped = payload['historyGrouped'] as Map?;

        if (historyGrouped == null || historyGrouped.isEmpty) {
          await SystemSettingsManager.instance.speakAndWait('Lịch sử nghe bài học của bạn hiện đang trống.');
          return;
        }

        String targetKey = 'Hôm nay';
        if (dateQuery.contains('qua') || dateQuery.contains('yesterday')) {
          targetKey = 'Hôm qua';
        }

        List? matchedItems;
        historyGrouped.forEach((key, val) {
          if (key.toString().toLowerCase().contains(dateQuery) || (targetKey == key.toString())) {
            if (val is List) matchedItems = val;
          }
        });

        if (matchedItems != null && matchedItems!.isNotEmpty) {
          final titles = matchedItems!.map((item) => item['title']?.toString() ?? '').where((t) => t.isNotEmpty).toList();
          await SystemSettingsManager.instance.speakAndWait(
            'Lịch sử nghe phần $targetKey của bạn gồm ${titles.length} bài: ${titles.join(", ")}.',
          );
        } else {
          await SystemSettingsManager.instance.speakAndWait('Không tìm thấy lịch sử nghe nào cho mốc thời gian $dateQuery.');
        }
        break;

      case 'play_index':
        final index = params['index'] is int
            ? params['index'] as int
            : int.tryParse(params['index']?.toString() ?? '0') ?? 0;

        final currentScreen = AppContextCollector.instance.currentScreen;
        final visibleItems = AppContextCollector.instance.visibleAudioItems;

        // Kiểm tra giới hạn chỉ số index (Tránh gọi số thứ tự vượt quá danh sách kết quả tìm kiếm)
        if (index < 0 || (visibleItems.isNotEmpty && index >= visibleItems.length)) {
          if (visibleItems.isNotEmpty) {
            await SystemSettingsManager.instance.speakAndWait(
              'Danh sách hiển thị hiện tại chỉ có ${visibleItems.length} bài học. Vui lòng chọn số thứ tự từ 1 đến ${visibleItems.length}.',
            );
          } else {
            await SystemSettingsManager.instance.speakAndWait('Hiện không có bài học nào trong danh sách tìm kiếm để chọn phát.');
          }
          return;
        }

        final targetLessonId = AppContextCollector.instance.getLessonIdAtIndex(index);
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
              await SystemSettingsManager.instance.speakAndWait(result.speechResponse);
            }
            return;
          }
        }

        final handled = GlobalAudioController.instance.playIndex(index);
        if (!handled) {
          _delegate?.onPlayIndex(index);
        }
        if (!isPartOfMultiAction) {
          await SystemSettingsManager.instance.speakAndWait(result.speechResponse);
        }
        break;

      case 'control_player':
        final action = params['action']?.toString() ?? '';
        final value = params['value'];

        final currentScreen = AppContextCollector.instance.currentScreen;
        final isCommunityAudio = currentScreen == 'community_audio_screen' || currentScreen == 'community_roadmap_lesson';

        if (isCommunityAudio && (action == 'forward' || action == 'rewind' || action == 'seek')) {
          if (!isPartOfMultiAction) {
            await SystemSettingsManager.instance.speakAndWait(
              'Bài học trong chặng nhiệm vụ cộng đồng cấm tua âm thanh để đảm bảo tính công bằng trong tích lũy XP thi đua. Vui lòng nghe hết bài học để nhận thưởng XP.',
            );
          }
          return;
        }

        if (isCommunityAudio && (action == 'next' || action == 'previous')) {
          if (!isPartOfMultiAction) {
            await SystemSettingsManager.instance.speakAndWait(
              'Trong chặng nhiệm vụ cộng đồng, hệ thống sẽ tự động chuyển sang chặng tiếp theo khi bạn nghe hết bài học hiện tại.',
            );
          }
          return;
        }

        bool handled = false;
        if (action == 'pause' || action == 'stop') {
          GlobalVoiceWrapper.wasPlayingBeforeVoiceCommand = false;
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
                  await SystemSettingsManager.instance.speakAndWait(result.speechResponse);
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
          handled = GlobalAudioController.instance.seekBy(Duration(seconds: secs));
        } else if (action == 'rewind') {
          final secs = value is num ? value.toInt() : (int.tryParse(value?.toString() ?? '10') ?? 10);
          handled = GlobalAudioController.instance.seekBy(Duration(seconds: -secs));
        } else if (action == 'seek') {
          final secs = value is num ? value.toInt() : (int.tryParse(value?.toString() ?? '0') ?? 0);
          if (secs < 0) {
            if (!isPartOfMultiAction) {
              await SystemSettingsManager.instance.speakAndWait(
                'Thời gian tua không hợp lệ. Vui lòng chọn thời gian bắt đầu từ 0 giây.',
              );
            }
            return;
          }
          handled = GlobalAudioController.instance.seekTo(Duration(seconds: secs));
        } else if (action == 'speed') {
          final spd = value is num ? value.toDouble() : (double.tryParse(value?.toString() ?? '1.0') ?? 1.0);
          const validSpeeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
          if (!validSpeeds.contains(spd)) {
            if (!isPartOfMultiAction) {
              await SystemSettingsManager.instance.speakAndWait(
                'Tốc độ phát audio ${spd}x không hợp lệ. Ứng dụng chỉ hỗ trợ các mức tốc độ phát: 0.5x, 0.75x, 1.0x, 1.25x, 1.5x và 2.0x.',
              );
            }
            return;
          }
          handled = GlobalAudioController.instance.setSpeed(spd);
          if (!isPartOfMultiAction) {
            await SystemSettingsManager.instance.speakAndWait('Đã chỉnh tốc độ phát bài học audio sang ${spd}x.');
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
            await SystemSettingsManager.instance.speakAndWait('Không có bài học audio nào đang phát để thực hiện thao tác.');
          }
        } else if (action != 'forward' && action != 'rewind' && action != 'seek') {
          if (!isPartOfMultiAction && result.speechResponse.isNotEmpty) {
            await SystemSettingsManager.instance.speakAndWait(result.speechResponse);
          }
        }
        _delegate?.onControlPlayer(action, value);
        break;

      case 'add_favorite':
        if (GlobalAudioController.instance.isFavorite) {
          await SystemSettingsManager.instance.speakAndWait('Bài học này đã có trong danh sách yêu thích của bạn trước đây.');
        } else {
          final handled = GlobalAudioController.instance.toggleFavorite(setFavorite: true);
          if (handled) {
            await HapticFeedback.mediumImpact();
            await SystemSettingsManager.instance.speakAndWait('Đã thêm bài học vào danh sách yêu thích.');
          } else {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait('Không có bài học audio nào đang phát để thêm vào yêu thích.');
          }
        }
        _delegate?.onToggleFavorite();
        break;

      case 'remove_favorite':
        if (!GlobalAudioController.instance.isFavorite) {
          await SystemSettingsManager.instance.speakAndWait('Bài học này chưa có trong danh sách yêu thích của bạn.');
        } else {
          final handled = GlobalAudioController.instance.toggleFavorite(setFavorite: false);
          if (handled) {
            await HapticFeedback.mediumImpact();
            await SystemSettingsManager.instance.speakAndWait('Đã bỏ bài học khỏi danh sách yêu thích.');
          } else {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait('Không có bài học audio nào đang phát.');
          }
        }
        break;

      case 'follow_channel':
      case 'follow_creator':
        if (CreatorChannelDetailScreen.activeToggleFollowWithParamHandler != null) {
          CreatorChannelDetailScreen.activeToggleFollowWithParamHandler!(true);
          break;
        }
        if (GlobalAudioController.instance.hasDelegate) {
          GlobalAudioController.instance.toggleFollow(follow: true);
          break;
        }
        await SystemSettingsManager.instance.speakAndWait('Không tìm thấy thông tin kênh tác giả để theo dõi.');
        break;

      case 'unfollow_creator':
      case 'unfollow_channel':
        if (CreatorChannelDetailScreen.activeToggleFollowWithParamHandler != null) {
          CreatorChannelDetailScreen.activeToggleFollowWithParamHandler!(false);
          break;
        }
        if (GlobalAudioController.instance.hasDelegate) {
          GlobalAudioController.instance.toggleFollow(follow: false);
          break;
        }
        final channelName = params['channel_name']?.toString().trim() ?? '';
        final userId = SupabaseService.currentUserId;
        if (userId != null && channelName.isNotEmpty) {
          final normalizedSearch = _normalizeText(channelName);
          String? targetId;
          String? targetName;
          for (final ch in AppContextCollector.instance.followedChannels) {
            final name = ch['name']?.toString() ?? '';
            final norm = _normalizeText(name);
            if (norm.contains(normalizedSearch) || normalizedSearch.contains(norm)) {
              targetId = ch['id']?.toString();
              targetName = name;
              break;
            }
          }

          if (targetId != null) {
            try {
              await SupabaseService.client
                  .from('follows')
                  .delete()
                  .eq('follower_id', userId)
                  .eq('following_id', targetId);

              ChannelTab.markDirty();
              await SystemSettingsManager.instance.speakAndWait('Đã bỏ theo dõi kênh tác giả ${targetName ?? ''} thành công.');
              break;
            } catch (e) {
              debugPrint('Error deleting follow record: $e');
            }
          } else {
            await SystemSettingsManager.instance.speakAndWait('Không tìm thấy kênh tác giả $channelName trong danh sách bạn đang theo dõi.');
            break;
          }
        }
        await SystemSettingsManager.instance.speakAndWait('Bạn chưa theo dõi kênh của tác giả này.');
        break;

      case 'check_follow_status':
        if (CreatorChannelDetailScreen.activeToggleFollowWithParamHandler != null) {
          final payload = AppContextCollector.instance.collectPayload();
          final summary = payload['creatorChannelSummary'] as Map?;
          final isFollowing = summary?['isFollowing'] == true;
          final name = summary?['name']?.toString() ?? 'tác giả';
          if (isFollowing) {
            await SystemSettingsManager.instance.speakAndWait('Bạn đang theo dõi kênh $name.');
          } else {
            await SystemSettingsManager.instance.speakAndWait('Bạn chưa theo dõi kênh $name.');
          }
          break;
        }
        if (GlobalAudioController.instance.hasDelegate) {
          final isFollowing = GlobalAudioController.instance.isFollowing;
          final activeLesson = AppContextCollector.instance.activePlayingLesson;
          final name = activeLesson?['creatorName']?.toString() ?? 'tác giả';
          if (isFollowing) {
            await SystemSettingsManager.instance.speakAndWait('Bạn đang theo dõi kênh của $name.');
          } else {
            await SystemSettingsManager.instance.speakAndWait('Bạn chưa theo dõi kênh của $name.');
          }
          break;
        }
        await SystemSettingsManager.instance.speakAndWait('Vui lòng mở giao diện kênh hoặc bài học audio để kiểm tra trạng thái theo dõi.');
        break;

      case 'open_playlist':
        final playlistName = params['playlist_name']?.toString().trim() ?? '';
        final index = params['index'] is int ? params['index'] as int : int.tryParse(params['index']?.toString() ?? '-1') ?? -1;

        String? playlistId;
        String? targetTitle;

        final visiblePlaylists = AppContextCollector.instance.visiblePlaylists;
        if (index >= 0) {
          if (index < visiblePlaylists.length) {
            playlistId = visiblePlaylists[index]['id']?.toString();
            targetTitle = visiblePlaylists[index]['name']?.toString();
          } else {
            await SystemSettingsManager.instance.speakAndWait(
              visiblePlaylists.isNotEmpty
                  ? 'Bạn hiện chỉ có ${visiblePlaylists.length} danh sách phát. Vui lòng chọn số thứ tự từ 1 đến ${visiblePlaylists.length}.'
                  : 'Bạn chưa có danh sách phát nào.',
            );
            return;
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
            await SystemSettingsManager.instance.speakAndWait('Đã mở danh sách phát ${targetTitle ?? playlistName}.');
            return;
          }
        }
        await SystemSettingsManager.instance.speakAndWait('Không tìm thấy danh sách phát phù hợp.');
        break;

      case 'create_playlist':
        final name = params['name']?.toString().trim() ?? params['playlist_name']?.toString().trim() ?? '';
        if (name.isEmpty) {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng đọc tên danh sách phát bạn muốn tạo.');
          return;
        }

        final userId = SupabaseService.currentUserId;
        if (userId == null) {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng đăng nhập để tạo danh sách phát.');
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
            await SystemSettingsManager.instance.speakAndWait('Đã tạo danh sách phát "$name" và lưu bài học vào danh sách.');
          } else {
            await SystemSettingsManager.instance.speakAndWait('Đã tạo danh sách phát "$name" mới thành công.');
          }
          AudioScreenWidget.closePlaylistSheetIfOpen();
          FavoriteTab.markDirty();
        } catch (e) {
          await SystemSettingsManager.instance.speakAndWait('Không thể tạo danh sách phát: $e');
        }
        break;

      case 'read_playlists':
      case 'get_playlists':
      case 'list_playlists':
        final userId = SupabaseService.currentUserId;
        if (userId == null) {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng đăng nhập để đọc danh sách phát.');
          break;
        }
        try {
          final res = await SupabaseService.client
              .from('playlists')
              .select('name')
              .eq('owner_id', userId)
              .eq('is_default_favorite', false)
              .order('created_at', ascending: false);

          final customNames = (res as List)
              .map((e) => (e['name'] ?? '').toString())
              .where((n) => n.isNotEmpty && n.toLowerCase() != 'bài học yêu thích')
              .toList();

          if (customNames.isNotEmpty) {
            await SystemSettingsManager.instance.speakAndWait(
              'Các danh sách phát hiện có của bạn gồm: ${customNames.join(", ")}.',
            );
          } else {
            await SystemSettingsManager.instance.speakAndWait('Bạn hiện chưa có danh sách phát riêng nào.');
          }
        } catch (e) {
          debugPrint('Error reading playlists: $e');
          await SystemSettingsManager.instance.speakAndWait('Không thể lấy danh sách phát: $e');
        }
        break;

      case 'add_playlist':
        final targetName = params['playlist_name']?.toString().trim() ?? '';
        final activeLesson = AppContextCollector.instance.activePlayingLesson;

        if (activeLesson == null || activeLesson['id'] == null) {
          await SystemSettingsManager.instance.speakAndWait('Không có bài học audio nào đang phát để lưu vào danh sách phát.');
          return;
        }

        final lessonId = activeLesson['id'].toString();
        final userId = SupabaseService.currentUserId;

        if (userId == null) {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng đăng nhập để lưu vào danh sách phát.');
          return;
        }

        if (targetName.isEmpty) {
          AudioScreenWidget.closePlaylistSheetIfOpen();
          final handled = GlobalAudioController.instance.openPlaylistDialog();
          if (handled) {
            final visiblePlaylists = AppContextCollector.instance.visiblePlaylists
                .where((pl) => pl['isDefaultFavorite'] != true && (pl['name'] ?? '').toString().toLowerCase() != 'bài học yêu thích')
                .toList();

            if (visiblePlaylists.isNotEmpty) {
              final names = visiblePlaylists.map((p) => (p['name'] ?? '').toString()).where((n) => n.isNotEmpty).toList();
              await SystemSettingsManager.instance.speakAndWait(
                'Đã mở cửa sổ chọn danh sách phát. Vui lòng chọn hoặc đọc tên danh sách phát bạn muốn lưu bài học vào. Các danh sách phát hiện có của bạn gồm: ${names.join(", ")}.',
              );
            } else {
              await SystemSettingsManager.instance.speakAndWait(
                'Đã mở cửa sổ chọn danh sách phát. Bạn chưa có danh sách phát riêng nào. Bạn có thể ra lệnh "tạo danh sách phát mới [tên]" để tạo danh sách phát.',
              );
            }
          } else {
            await SystemSettingsManager.instance.speakAndWait('Vui lòng mở giao diện bài học audio để lưu vào danh sách phát.');
          }
          return;
        }

        try {
          final res = await SupabaseService.client
              .from('playlists')
              .select('id, name, is_default_favorite')
              .eq('owner_id', userId)
              .ilike('name', '%$targetName%')
              .limit(1)
              .maybeSingle();

          if (res != null) {
            if (res['is_default_favorite'] == true) {
              await SystemSettingsManager.instance.speakAndWait('Danh sách Bài học yêu thích được tự động lưu khi bấm nút Yêu thích bài học. Vui lòng chọn một danh sách phát cá nhân khác.');
              return;
            }

            final plId = res['id'].toString();
            final plName = res['name'].toString();

            final existing = await SupabaseService.client
                .from('playlist_items')
                .select('id')
                .eq('playlist_id', plId)
                .eq('lesson_id', lessonId)
                .maybeSingle();

            if (existing != null) {
              AudioScreenWidget.closePlaylistSheetIfOpen();
              await SystemSettingsManager.instance.speakAndWait('Bài học này đã có sẵn trong danh sách phát $plName.');
              return;
            }

            await SupabaseService.client.from('playlist_items').insert({
              'playlist_id': plId,
              'lesson_id': lessonId,
            });

            AudioScreenWidget.closePlaylistSheetIfOpen();
            FavoriteTab.markDirty();
            await SystemSettingsManager.instance.speakAndWait('Đã lưu bài học vào danh sách phát $plName thành công.');
            return;
          } else {
            await SystemSettingsManager.instance.speakAndWait(
              'Không tìm thấy danh sách phát $targetName trong hệ thống của bạn.'
            );
            return;
          }
        } catch (e) {
          debugPrint('Error adding to playlist: $e');
          await SystemSettingsManager.instance.speakAndWait('Không thể lưu vào danh sách phát: $e');
        }
        break;

      case 'adjust_setting':
        final setting = params['setting']?.toString() ?? '';
        final value = params['value'];

        if (setting == 'tts_speed' || setting == 'speech_rate') {
          final spd = value is num ? value.toDouble() : (double.tryParse(value?.toString() ?? '1.0') ?? 1.0);
          if (spd < 0.75 || spd > 2.0) {
            await SystemSettingsManager.instance.speakAndWait(
              'Tốc độ giọng đọc AI chỉ hỗ trợ từ 0.75x đến 2.0x. Vui lòng chọn trong khoảng này.',
            );
            return;
          }
          await SystemSettingsManager.instance.setSpeechRate(spd);
          await SystemSettingsManager.instance.speakAndWait('Đã chỉnh tốc độ giọng đọc phản hồi AI sang ${spd}x.');
        } else if (setting == 'audio_speed' || setting == 'player_speed') {
          final spd = value is num ? value.toDouble() : (double.tryParse(value?.toString() ?? '1.0') ?? 1.0);
          const validSpeeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
          if (!validSpeeds.contains(spd)) {
            await SystemSettingsManager.instance.speakAndWait(
              'Tốc độ phát audio ${spd}x không hợp lệ. Ứng dụng chỉ hỗ trợ các mức tốc độ phát: 0.5x, 0.75x, 1.0x, 1.25x, 1.5x và 2.0x.',
            );
            return;
          }
          GlobalAudioController.instance.setSpeed(spd);
          await SystemSettingsManager.instance.speakAndWait('Đã chỉnh tốc độ phát bài học audio sang ${spd}x.');
        } else if (setting == 'ai_voice' || setting == 'ai_voice_enabled' || setting == 'tts_enabled') {
          final str = value?.toString().toLowerCase().trim() ?? '';
          final enabled = value == true || value == 1 || str == 'true' || str == '1' || str == 'on' || str == 'enable';
          if (!enabled) {
            await SystemSettingsManager.instance.speakAndWait('Đã tắt giọng phản hồi AI.');
            await SystemSettingsManager.instance.setAiVoiceEnabled(false);
          } else {
            await SystemSettingsManager.instance.setAiVoiceEnabled(true);
            await SystemSettingsManager.instance.speakAndWait('Đã bật giọng phản hồi AI thành công.');
          }
        } else if (setting == 'floating_mic' || setting == 'mic_button') {
          final str = value?.toString().toLowerCase().trim() ?? '';
          final enabled = value == true || value == 1 || str == 'true' || str == '1' || str == 'on' || str == 'enable';
          await SystemSettingsManager.instance.setShowFloatingMic(enabled);
          await SystemSettingsManager.instance.speakAndWait(
            enabled ? 'Đã bật hiển thị nút Mic AI trên thanh điều hướng.' : 'Đã ẩn nút Mic AI trên thanh điều hướng.',
          );
        } else if (setting == 'notifications' || setting == 'notification_enabled') {
          final str = value?.toString().toLowerCase().trim() ?? '';
          final enabled = value == true || value == 1 || str == 'true' || str == '1' || str == 'on' || str == 'enable';
          await SystemSettingsManager.instance.setNotificationsEnabled(enabled);
          await SystemSettingsManager.instance.speakAndWait(
            enabled ? 'Đã bật thông báo ứng dụng.' : 'Đã tắt thông báo ứng dụng.',
          );
        } else {
          await SystemSettingsManager.instance.speakAndWait(result.speechResponse);
        }

        _delegate?.onAdjustSetting(setting, value);
        break;

      case 'logout':
      case 'sign_out':
        final userId = SupabaseService.currentUserId;
        if (userId == null) {
          await SystemSettingsManager.instance.speakAndWait('Bạn chưa đăng nhập tài khoản.');
          return;
        }
        await SystemSettingsManager.instance.speakAndWait('Đã đăng xuất tài khoản thành công.');
        try {
          await SupabaseService.client.auth.signOut();
        } catch (e) {
          debugPrint('Error during sign out: $e');
        }
        final navState = AppNavigator.navigatorKey.currentState;
        if (navState != null) {
          navState.pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
        }
        break;

      case 'rename_account':
      case 'change_name':
        final newName = params['name']?.toString().trim() ?? params['new_name']?.toString().trim() ?? '';
        if (newName.isEmpty) {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng đọc rõ tên mới bạn muốn đổi.');
          return;
        }
        final userId = SupabaseService.currentUserId;
        if (userId == null) {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng đăng nhập để thực hiện đổi tên.');
          return;
        }
        try {
          await SupabaseService.client.from('profiles').update({'full_name': newName}).eq('id', userId);
          SettingsTab.activeRenameHandler?.call(newName);
          await SystemSettingsManager.instance.speakAndWait('Đã đổi tên tài khoản thành "$newName" thành công.');
        } catch (e) {
          await SystemSettingsManager.instance.speakAndWait('Không thể đổi tên tài khoản: $e');
        }
        break;
      case 'join_community':
        final commNameJoin = params['community_name']?.toString().trim() ?? params['name']?.toString().trim() ?? '';
        final indexJoin = params['index'] is int ? params['index'] as int : int.tryParse(params['index']?.toString() ?? '-1') ?? -1;

        final userIdJoin = SupabaseService.currentUserId;
        if (userIdJoin == null) {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng đăng nhập để gia nhập cộng đồng.');
          return;
        }

        String? targetCommIdJoin;
        String? targetCommNameJoin;

        final visibleItemsJoin = AppContextCollector.instance.visibleAudioItems;
        if (indexJoin >= 0) {
          if (indexJoin < visibleItemsJoin.length) {
            targetCommIdJoin = visibleItemsJoin[indexJoin]['id']?.toString();
            targetCommNameJoin = visibleItemsJoin[indexJoin]['title']?.toString();
          } else {
            await SystemSettingsManager.instance.speakAndWait(
              visibleItemsJoin.isNotEmpty
                  ? 'Danh sách hiển thị hiện tại chỉ có ${visibleItemsJoin.length} cộng đồng. Vui lòng chọn số thứ tự từ 1 đến ${visibleItemsJoin.length}.'
                  : 'Hiện không có cộng đồng nào trong danh sách.',
            );
            return;
          }
        }

        if (targetCommIdJoin == null && commNameJoin.isNotEmpty) {
          final normalizedSearch = _normalizeText(commNameJoin);
          for (final item in visibleItemsJoin) {
            final title = item['title']?.toString() ?? '';
            final norm = _normalizeText(title);
            if (norm.contains(normalizedSearch) || normalizedSearch.contains(norm)) {
              targetCommIdJoin = item['id']?.toString();
              targetCommNameJoin = title;
              break;
            }
          }

          if (targetCommIdJoin == null) {
            try {
              final res = await SupabaseService.client
                  .from('communities')
                  .select('id, name')
                  .ilike('name', '%$commNameJoin%')
                  .limit(1)
                  .maybeSingle();
              if (res != null) {
                targetCommIdJoin = res['id']?.toString();
                targetCommNameJoin = res['name']?.toString();
              }
            } catch (e) {
              debugPrint('Error finding community: $e');
            }
          }
        }

        if (targetCommIdJoin != null) {
          final result = await CommunityService.instance.joinCommunity(targetCommIdJoin);
          if (result['success'] == true) {
            await HapticFeedback.mediumImpact();
            await SystemSettingsManager.instance.speakAndWait(
              result['message']?.toString() ?? 'Gia nhập cộng đồng ${targetCommNameJoin ?? commNameJoin} thành công!',
            );
          } else {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait(
              result['error']?.toString() ?? 'Không thể gia nhập cộng đồng.',
            );
          }
        } else {
          await HapticFeedback.vibrate();
          await SystemSettingsManager.instance.speakAndWait(
            commNameJoin.isNotEmpty
                ? 'Không tìm thấy cộng đồng $commNameJoin trong hệ thống.'
                : 'Vui lòng đọc tên hoặc số thứ tự cộng đồng bạn muốn gia nhập.',
          );
        }
        break;

      case 'leave_community':
        final commNameLeave = params['community_name']?.toString().trim() ?? params['name']?.toString().trim() ?? '';
        final indexLeave = params['index'] is int ? params['index'] as int : int.tryParse(params['index']?.toString() ?? '-1') ?? -1;

        final userIdLeave = SupabaseService.currentUserId;
        if (userIdLeave == null) {
          await HapticFeedback.vibrate();
          await SystemSettingsManager.instance.speakAndWait('Vui lòng đăng nhập để thực hiện rời khỏi cộng đồng.');
          return;
        }

        String? targetCommIdLeave;
        String? targetCommNameLeave;

        final visibleItemsLeave = AppContextCollector.instance.visibleAudioItems;
        if (indexLeave >= 0) {
          if (indexLeave < visibleItemsLeave.length) {
            targetCommIdLeave = visibleItemsLeave[indexLeave]['id']?.toString();
            targetCommNameLeave = visibleItemsLeave[indexLeave]['title']?.toString();
          } else {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait(
              visibleItemsLeave.isNotEmpty
                  ? 'Danh sách hiển thị hiện tại chỉ có ${visibleItemsLeave.length} cộng đồng. Vui lòng chọn số thứ tự từ 1 đến ${visibleItemsLeave.length}.'
                  : 'Hiện không có cộng đồng nào trong danh sách.',
            );
            return;
          }
        }

        if (targetCommIdLeave == null && commNameLeave.isNotEmpty) {
          final normalizedSearch = _normalizeText(commNameLeave);
          for (final item in visibleItemsLeave) {
            final title = item['title']?.toString() ?? '';
            final norm = _normalizeText(title);
            if (norm.contains(normalizedSearch) || normalizedSearch.contains(norm)) {
              targetCommIdLeave = item['id']?.toString();
              targetCommNameLeave = title;
              break;
            }
          }

          if (targetCommIdLeave == null) {
            try {
              final res = await SupabaseService.client
                  .from('communities')
                  .select('id, name')
                  .ilike('name', '%$commNameLeave%')
                  .limit(1)
                  .maybeSingle();
              if (res != null) {
                targetCommIdLeave = res['id']?.toString();
                targetCommNameLeave = res['name']?.toString();
              }
            } catch (e) {
              debugPrint('Error finding community to leave: $e');
            }
          }
        }

        if (targetCommIdLeave != null) {
          final result = await CommunityService.instance.leaveCommunity(targetCommIdLeave);
          if (result['success'] == true) {
            await HapticFeedback.mediumImpact();
            await SystemSettingsManager.instance.speakAndWait(
              'Đã rời khỏi cộng đồng ${targetCommNameLeave ?? commNameLeave}.',
            );
          } else {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait(
              result['error']?.toString() ?? 'Không thể rời khỏi cộng đồng.',
            );
          }
        } else {
          await HapticFeedback.vibrate();
          await SystemSettingsManager.instance.speakAndWait(
            commNameLeave.isNotEmpty
                ? 'Không tìm thấy cộng đồng $commNameLeave trong hệ thống.'
                : 'Vui lòng đọc tên hoặc số thứ tự cộng đồng bạn muốn rời khỏi.',
          );
        }
        break;

      case 'delete_playlist':
        final playlistName = params['playlist_name']?.toString().trim() ?? '';
        final index = params['index'] is int ? params['index'] as int : int.tryParse(params['index']?.toString() ?? '-1') ?? -1;

        final userId = SupabaseService.currentUserId;
        if (userId == null) {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng đăng nhập để xóa danh sách phát.');
          return;
        }

        String? targetId;
        String? targetTitle;

        final visiblePlaylists = AppContextCollector.instance.visiblePlaylists;
        if (index >= 0) {
          if (index < visiblePlaylists.length) {
            targetId = visiblePlaylists[index]['id']?.toString();
            targetTitle = visiblePlaylists[index]['name']?.toString();
          } else {
            await SystemSettingsManager.instance.speakAndWait(
              visiblePlaylists.isNotEmpty
                  ? 'Bạn hiện chỉ có ${visiblePlaylists.length} danh sách phát. Vui lòng chọn số thứ tự từ 1 đến ${visiblePlaylists.length}.'
                  : 'Bạn chưa có danh sách phát nào để xóa.',
            );
            return;
          }
        }

        if (targetId == null && playlistName.isNotEmpty) {
          final normalizedSearch = _normalizeText(playlistName);
          for (final pl in AppContextCollector.instance.visiblePlaylists) {
            final name = pl['name']?.toString() ?? '';
            final norm = _normalizeText(name);
            if (norm.contains(normalizedSearch) || normalizedSearch.contains(norm)) {
              if (pl['isDefaultFavorite'] == true) {
                await SystemSettingsManager.instance.speakAndWait('Không thể xóa danh sách bài học Yêu thích mặc định.');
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
                  await SystemSettingsManager.instance.speakAndWait('Không thể xóa danh sách bài học Yêu thích mặc định.');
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
            await SystemSettingsManager.instance.speakAndWait('Đã xóa danh sách phát ${targetTitle ?? playlistName} thành công.');
            FavoriteTab.markDirty();
            return;
          } catch (e) {
            await SystemSettingsManager.instance.speakAndWait('Không thể xóa danh sách phát: $e');
            return;
          }
        }

        await SystemSettingsManager.instance.speakAndWait(
          playlistName.isNotEmpty
              ? 'Không tìm thấy danh sách phát $playlistName để xóa.'
              : 'Không tìm thấy danh sách phát phù hợp để xóa.',
        );
        break;

      case 'delete_playlist_item':
        final lessonName = params['lesson_name']?.toString().trim() ?? '';
        final index = params['index'] is int ? params['index'] as int : int.tryParse(params['index']?.toString() ?? '-1') ?? -1;
        final targetPlaylistName = params['playlist_name']?.toString().trim() ?? AppContextCollector.instance.activePlaylistName ?? '';

        final userId = SupabaseService.currentUserId;
        if (userId == null) {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng đăng nhập để thực hiện xóa bài học khỏi danh sách phát.');
          return;
        }

        String? targetPlaylistId = AppContextCollector.instance.activePlaylistId;
        String? resolvedPlaylistName = targetPlaylistName;

        // 0. Nếu có targetPlaylistName nhưng chưa có targetPlaylistId, tìm playlist_id theo tên
        if (targetPlaylistName.isNotEmpty) {
          try {
            final plRes = await SupabaseService.client
                .from('playlists')
                .select('id, name')
                .eq('owner_id', userId)
                .ilike('name', '%$targetPlaylistName%')
                .limit(1)
                .maybeSingle();
            if (plRes != null) {
              targetPlaylistId = plRes['id']?.toString();
              resolvedPlaylistName = plRes['name']?.toString() ?? targetPlaylistName;
            }
          } catch (e) {
            debugPrint('Error finding target playlist for item deletion: $e');
          }
        }

        String? targetLessonId;
        String? targetLessonTitle;

        // 1. Tìm trong activePlaylistItems của màn hình chi tiết playlist đang mở
        final activeItems = AppContextCollector.instance.activePlaylistItems;
        if (index >= 0) {
          if (index < activeItems.length) {
            targetLessonId = activeItems[index]['id']?.toString();
            targetLessonTitle = activeItems[index]['title']?.toString();
          } else {
            await SystemSettingsManager.instance.speakAndWait(
              activeItems.isNotEmpty
                  ? 'Danh sách phát hiện tại chỉ có ${activeItems.length} bài học. Vui lòng chọn số thứ tự từ 1 đến ${activeItems.length}.'
                  : 'Danh sách phát này hiện chưa có bài học nào.',
            );
            return;
          }
        } else if (lessonName.isNotEmpty && activeItems.isNotEmpty) {
          final normalizedSearch = _normalizeText(lessonName);
          for (final item in activeItems) {
            final title = item['title']?.toString() ?? item['name']?.toString() ?? '';
            final norm = _normalizeText(title);
            if (norm.contains(normalizedSearch) || normalizedSearch.contains(norm)) {
              targetLessonId = item['id']?.toString();
              targetLessonTitle = title;
              break;
            }
          }
        }

        // 2. Nếu chưa tìm thấy, truy vấn Supabase tìm lesson_id theo lessonName
        if (targetLessonId == null && lessonName.isNotEmpty) {
          try {
            final lessonRes = await SupabaseService.client
                .from('lessons')
                .select('id, title')
                .ilike('title', '%$lessonName%')
                .limit(1)
                .maybeSingle();

            if (lessonRes != null) {
              targetLessonId = lessonRes['id']?.toString();
              targetLessonTitle = lessonRes['title']?.toString();
            }
          } catch (e) {
            debugPrint('Error finding lesson for deletion: $e');
          }
        }

        if (targetLessonId != null) {
          try {
            // Kiểm tra xem bài học có nằm trong playlist_id đó không (nếu có targetPlaylistId)
            if (targetPlaylistId != null && targetPlaylistId.isNotEmpty) {
              final checkItem = await SupabaseService.client
                  .from('playlist_items')
                  .select('id')
                  .eq('playlist_id', targetPlaylistId)
                  .eq('lesson_id', targetLessonId)
                  .maybeSingle();

              if (checkItem == null) {
                final playlistLabel = (resolvedPlaylistName != null && resolvedPlaylistName.isNotEmpty) ? ' $resolvedPlaylistName' : '';
                await HapticFeedback.vibrate();
                await SystemSettingsManager.instance.speakAndWait('Bài ${targetLessonTitle ?? lessonName} không có trong danh sách phát$playlistLabel.');
                return;
              }

              await SupabaseService.client
                  .from('playlist_items')
                  .delete()
                  .eq('playlist_id', targetPlaylistId)
                  .eq('lesson_id', targetLessonId);
            } else {
              await SupabaseService.client
                  .from('playlist_items')
                  .delete()
                  .eq('lesson_id', targetLessonId);
            }

            final playlistLabel = (resolvedPlaylistName != null && resolvedPlaylistName.isNotEmpty) ? ' $resolvedPlaylistName' : '';
            await HapticFeedback.mediumImpact();
            await SystemSettingsManager.instance.speakAndWait('Đã xóa bài ${targetLessonTitle ?? lessonName} khỏi danh sách phát$playlistLabel thành công.');
            FavoriteTab.markDirty();
            return;
          } catch (e) {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait('Không thể xóa bài học khỏi danh sách phát: $e');
            return;
          }
        }

        await HapticFeedback.vibrate();
        final playlistText = (resolvedPlaylistName != null && resolvedPlaylistName.isNotEmpty) ? ' trong danh sách phát $resolvedPlaylistName' : '';
        await SystemSettingsManager.instance.speakAndWait('Không tìm thấy bài học $lessonName$playlistText.');
        break;

      case 'chit_chat':
        await SystemSettingsManager.instance.speakAndWait(
          result.speechResponse.isNotEmpty
              ? result.speechResponse
              : 'Tôi là trợ lý học tập Audify, sẵn sàng hỗ trợ bạn.',
        );
        break;

      case 'do_quiz':
        var option = params['option']?.toString().toUpperCase() ?? '';
        final matchedText = params['matched_text']?.toString().trim() ?? '';

        // Tự đối chiếu nội dung đáp án với activeQuiz nếu option rỗng
        final activeQuiz = AppContextCollector.instance.collectPayload()['activeQuiz'];
        if (option.isEmpty && matchedText.isNotEmpty && activeQuiz is Map) {
          final options = activeQuiz['options'];
          if (options is Map) {
            final normSearch = _normalizeText(matchedText);
            options.forEach((key, val) {
              final normVal = _normalizeText(val.toString());
              if (normVal.contains(normSearch) || normSearch.contains(normVal)) {
                option = key.toString().toUpperCase();
              }
            });
          } else if (options is List) {
            final normSearch = _normalizeText(matchedText);
            for (int i = 0; i < options.length; i++) {
              final normVal = _normalizeText(options[i].toString());
              if (normVal.contains(normSearch) || normSearch.contains(normVal)) {
                option = String.fromCharCode(65 + i);
                break;
              }
            }
          }
        }

        int optionIdx = -1;
        if (option.length == 1 && option.codeUnitAt(0) >= 65 && option.codeUnitAt(0) <= 70) {
          optionIdx = option.codeUnitAt(0) - 65;
        }

        // Tự động kích hoạt tap chọn trên giao diện UI thực tế
        if (optionIdx >= 0) {
          InteractiveQuizDialog.activeQuizOptionHandler?.call(optionIdx);
          QuizScreenWidget.activeQuizOptionHandler?.call(optionIdx);
          _delegate?.onSelectQuizOption(option);
          await HapticFeedback.mediumImpact();
          if (!isPartOfMultiAction) {
            await SystemSettingsManager.instance.speakAndWait(
              result.speechResponse.isNotEmpty
                  ? result.speechResponse
                  : 'Đã chọn đáp án $option.',
            );
          }
        } else {
          await HapticFeedback.vibrate();
          await SystemSettingsManager.instance.speakAndWait(
            result.speechResponse.isNotEmpty
                ? result.speechResponse
                : 'Không nhận diện được đáp án bạn chọn. Vui lòng chọn đáp án A, B, C hoặc D.',
          );
        }
        break;

      case 'read_quiz':
      case 'read_question':
      case 'repeat_question':
        if (InteractiveQuizDialog.activeQuizReadHandler != null) {
          InteractiveQuizDialog.activeQuizReadHandler!();
        } else if (QuizScreenWidget.activeQuizReadHandler != null) {
          QuizScreenWidget.activeQuizReadHandler!();
        } else {
          final activeQuiz = AppContextCollector.instance.collectPayload()['activeQuiz'];
          if (activeQuiz is Map && activeQuiz['questionText'] != null) {
            final questionText = activeQuiz['questionText'];
            final options = activeQuiz['options'];
            final sb = StringBuffer('Câu hỏi: $questionText. ');
            if (options is Map) {
              options.forEach((k, v) => sb.write('Đáp án $k: $v. '));
            } else if (options is List) {
              for (int i = 0; i < options.length; i++) {
                sb.write('Đáp án ${String.fromCharCode(65 + i)}: ${options[i]}. ');
              }
            }
            await SystemSettingsManager.instance.speakAndWait(sb.toString());
          } else {
            await SystemSettingsManager.instance.speakAndWait('Không có câu hỏi trắc nghiệm nào đang hiển thị trên màn hình.');
          }
        }
        break;

      case 'skip_quiz':
      case 'skip_question':
        final activeQuiz = AppContextCollector.instance.collectPayload()['activeQuiz'];
        final allowSkip = (activeQuiz is Map) ? activeQuiz['allowSkip'] == true : false;

        if (InteractiveQuizDialog.activeQuizSkipHandler != null || allowSkip) {
          if (allowSkip && InteractiveQuizDialog.activeQuizSkipHandler != null) {
            InteractiveQuizDialog.activeQuizSkipHandler!.call();
          } else {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait('Đây là câu hỏi kiểm tra bắt buộc của bài học, bạn không thể bỏ qua.');
          }
        } else {
          await SystemSettingsManager.instance.speakAndWait('Hiện không có câu hỏi kiểm tra nào có thể bỏ qua.');
        }
        break;

      case 'select_topic':
        final rawTopicName = params['topic_name']?.toString().trim() ?? params['query']?.toString().trim() ?? '';
        final index = params['index'] is int ? params['index'] as int : int.tryParse(params['index']?.toString() ?? '-1') ?? -1;

        final topics = AppContextCollector.instance.visibleTopics;
        String? targetId;
        String targetName = rawTopicName;

        final normRaw = _normalizeText(rawTopicName);

        if (index == 0 ||
            normRaw.contains('de xuat') ||
            normRaw.contains('goi y') ||
            normRaw.contains('tat ca') ||
            normRaw.contains('danh cho ban') ||
            normRaw.contains('mac dinh') ||
            rawTopicName.toLowerCase().contains('đề xuất') ||
            rawTopicName.toLowerCase().contains('tất cả')) {
          targetId = null;
          targetName = 'Tất cả';
        } else if (index > 0 && (index - 1) < topics.length) {
          targetId = topics[index - 1]['id']?.toString();
          targetName = topics[index - 1]['name']?.toString() ?? rawTopicName;
        } else if (rawTopicName.isNotEmpty) {
          for (final t in topics) {
            final name = t['name']?.toString() ?? '';
            final normName = _normalizeText(name);
            if (normName.contains(normRaw) || normRaw.contains(normName)) {
              targetId = t['id']?.toString();
              targetName = name;
              break;
            }
          }

          if (targetId == null &&
              !normRaw.contains('de xuat') &&
              !normRaw.contains('goi y') &&
              !normRaw.contains('tat ca') &&
              !rawTopicName.toLowerCase().contains('đề xuất') &&
              !rawTopicName.toLowerCase().contains('tất cả')) {
            final existingNames = topics
                .map((t) => t['name']?.toString() ?? '')
                .where((n) => n.isNotEmpty && n != 'Tất cả')
                .join(", ");
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait(
              existingNames.isNotEmpty
                  ? 'Không tìm thấy chủ đề $rawTopicName. Bạn có thể chọn các chủ đề: $existingNames.'
                  : 'Không tìm thấy chủ đề $rawTopicName trong hệ thống.',
            );
            return;
          }
        }

        final displayName = (targetId == null || targetName == 'Tất cả' || _normalizeText(targetName).contains('de xuat'))
            ? 'đề xuất dành cho bạn'
            : targetName;

        if (HomeTab.activeSelectTopicHandler != null) {
          HomeTab.activeSelectTopicHandler!(targetId, targetName);
          await SystemSettingsManager.instance.speakAndWait('Đã chọn chủ đề $displayName.');
        } else {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng quay về trang chủ để lọc chủ đề $displayName.');
        }
        break;

      case 'read_topics':
        final topics = AppContextCollector.instance.visibleTopics;
        if (topics.isNotEmpty) {
          final names = topics.map((t) => t['name']?.toString() ?? '').where((n) => n.isNotEmpty && n != 'Tất cả').toList();
          await SystemSettingsManager.instance.speakAndWait('Danh sách các chủ đề gồm: đề xuất dành cho bạn, ${names.join(", ")}.');
        } else {
          await SystemSettingsManager.instance.speakAndWait('Đang tải danh sách chủ đề.');
        }
        break;

      case 'play_continue_listening':
        if (HomeTab.activeContinueListeningHandler != null) {
          HomeTab.activeContinueListeningHandler!();
          await SystemSettingsManager.instance.speakAndWait('Đang phát tiếp bài học nghe dở của bạn.');
        } else {
          final history = AppContextCollector.instance.collectPayload()['recentHistory'] as List?;
          if (history != null && history.isNotEmpty) {
            final lessonId = history[0]['id']?.toString();
            if (lessonId != null) {
              final navState = AppNavigator.navigatorKey.currentState;
              navState?.push(
                MaterialPageRoute(
                  builder: (_) => AudioScreenWidget(lessonId: lessonId),
                ),
              );
              await SystemSettingsManager.instance.speakAndWait('Đang mở bài học nghe gần nhất: ${history[0]['title']}.');
              return;
            }
          }
          await SystemSettingsManager.instance.speakAndWait('Bạn chưa có bài học nghe dở nào.');
        }
        break;

      case 'qa':
      default:
        final speech = result.speechResponse.trim();
        if (speech.isEmpty || speech == 'Không thể xử lý' || speech == 'Chưa hỗ trợ') {
          await SystemSettingsManager.instance.speakAndWait('Chưa thể thực hiện thao tác này.');
        } else {
          await SystemSettingsManager.instance.speakAndWait(speech);
        }
        break;
    }

    if (!isPartOfMultiAction && GlobalVoiceWrapper.wasPlayingBeforeVoiceCommand) {
      if (GlobalAudioController.instance.hasDelegate && !GlobalAudioController.instance.isPlaying) {
        GlobalAudioController.instance.play();
      }
      GlobalVoiceWrapper.wasPlayingBeforeVoiceCommand = false;
    }
  }

  String _getFriendlyScreenName(String target) {
    if (target == 'playlist_detail' || target == 'playlist_detail_screen') {
      final plName = AppContextCollector.instance.activePlaylistName;
      if (plName != null && plName.isNotEmpty) {
        return 'danh sách phát $plName';
      }
      return 'danh sách phát';
    }
    const map = {
      'home_tab': 'Trang chủ',
      'home': 'Trang chủ',
      'community_tab': 'Cộng đồng',
      'community': 'Cộng đồng',
      'favorite_tab': 'Bài học Yêu thích và Danh sách phát',
      'favorite': 'Bài học Yêu thích và Danh sách phát',
      'channel_tab': 'Kênh nội dung Tác giả',
      'channel': 'Kênh nội dung Tác giả',
      'history_tab': 'Lịch sử nghe bài',
      'history': 'Lịch sử nghe bài',
      'profile_tab': 'Tài khoản cá nhân',
      'notification_tab': 'Thông báo hệ thống',
      'settings_tab': 'Cài đặt ứng dụng',
      'settings': 'Cài đặt ứng dụng',
      'search_tab': 'Tìm kiếm bài học',
      'playlist_tab': 'Danh sách phát',
      'playlist': 'Danh sách phát',
      'quiz_tab': 'Trắc nghiệm kiểm tra',
      'lesson_tab': 'Chi tiết bài học Audio',
      '/lesson': 'Chi tiết bài học Audio',
      '/history': 'Lịch sử nghe bài',
      '/playlist': 'Danh sách phát',
      '/settings': 'Cài đặt ứng dụng',
      '/profile': 'Tài khoản cá nhân',
      '/notification': 'Thông báo hệ thống',
      '/search': 'Tìm kiếm bài học',
    };
    return map[target] ?? target;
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
        await SystemSettingsManager.instance.speakAndWait(speechText);
        return;
      }
    }

    await SystemSettingsManager.instance.speakAndWait(
      'Không tìm thấy bài học phù hợp trong lịch sử nghe của bạn.',
    );
  }

  String _getScreenLocationDescription(Map<String, dynamic> payload) {
    final screen = payload['currentScreen']?.toString() ?? 'home_tab';

    if (screen == 'home_topic_modal' || HomeTab.isTopicModalOpen) {
      return 'Bạn đang ở bảng chọn chủ đề bài học.';
    }
    if (screen == 'playlist_detail' || screen == 'playlist_detail_screen') {
      final plName = payload['activePlaylistName']?.toString() ?? 'danh sách phát';
      return 'Bạn đang ở màn hình chi tiết danh sách phát $plName.';
    }
    if (screen == 'favorite_tab' || screen == 'favorite') {
      return 'Bạn đang ở trang Yêu thích.';
    }
    if (screen == 'history_tab' || screen == 'history') {
      return 'Bạn đang ở trang Lịch sử nghe bài.';
    }
    if (screen == 'community_tab' || screen == 'community') {
      return 'Bạn đang ở trang Cộng đồng.';
    }
    if (screen == 'channel_tab' || screen == 'channel' || screen == 'channel_detail_screen' || screen == 'creator_channel') {
      final channelName = payload['channelName']?.toString() ?? 'tác giả';
      return 'Bạn đang ở trang Kênh tác giả $channelName.';
    }
    if (screen == 'settings_tab' || screen == 'settings') {
      return 'Bạn đang ở trang Cài đặt.';
    }
    if (screen == 'audio_screen' || screen == 'lesson_tab' || screen == '/lesson') {
      final active = payload['activePlayingLesson'];
      if (active is Map && active['title'] != null && active['title'].toString().isNotEmpty) {
        return 'Bạn đang ở màn hình Đang phát audio bài giảng ${active['title']}.';
      }
      return 'Bạn đang ở màn hình Đang phát audio bài giảng.';
    }
    if (screen == 'community_audio_screen' || screen == 'community_roadmap_lesson') {
      final active = payload['activePlayingLesson'];
      if (active is Map && active['title'] != null && active['title'].toString().isNotEmpty) {
        return 'Bạn đang ở màn hình Đang phát audio chặng nhiệm vụ cộng đồng ${active['title']}.';
      }
      return 'Bạn đang ở màn hình Đang phát audio chặng nhiệm vụ cộng đồng.';
    }
    if (screen == 'search_tab' || screen == 'search') {
      final query = payload['searchQuery']?.toString();
      if (query != null && query.isNotEmpty) {
        return 'Bạn đang ở trang Kết quả tìm kiếm cho từ khóa "$query".';
      }
      return 'Bạn đang ở trang Tìm kiếm bài học.';
    }
    return 'Bạn đang ở Trang chủ.';
  }

  String _readScreenInfoDescription(Map<String, dynamic> payload) {
    final screen = payload['currentScreen']?.toString() ?? 'home_tab';
    final sb = StringBuffer();

    if (screen == 'home_topic_modal' || HomeTab.isTopicModalOpen) {
      final topics = AppContextCollector.instance.visibleTopics;
      final names = topics
          .map((t) => t['name']?.toString() ?? '')
          .where((n) => n.isNotEmpty && n != 'Tất cả')
          .toList();
      return 'Bảng chọn chủ đề đang hiển thị các chủ đề gồm: Đề xuất dành cho bạn, ${names.take(5).join(", ")}.';
    }

    if (screen == 'playlist_detail' || screen == 'playlist_detail_screen') {
      final plName = payload['activePlaylistName']?.toString() ?? 'danh sách phát';
      final items = payload['activePlaylistItems'] as List?;
      sb.write('Màn hình chi tiết danh sách phát $plName. ');
      if (items != null && items.isNotEmpty) {
        final titles = items.map((i) => (i['title'] ?? i['lesson_title'] ?? i['name'] ?? '').toString()).where((t) => t.isNotEmpty).toList();
        sb.write('Đang hiển thị tổng cộng ${items.length} bài học gồm: ${titles.take(5).join(", ")}.');
      } else {
        sb.write('Danh sách phát này hiện chưa có bài học nào.');
      }
      return sb.toString();
    }

    if (screen == 'favorite_tab' || screen == 'favorite') {
      sb.write('Giao diện Yêu thích. ');
      final customPlaylists = (payload['visiblePlaylists'] as List?)
          ?.where((p) => p['isDefaultFavorite'] != true && (p['name'] ?? '').toString().toLowerCase() != 'bài học yêu thích')
          .map((p) => (p['name'] ?? '').toString())
          .where((n) => n.isNotEmpty)
          .toList() ?? [];

      if (customPlaylists.isNotEmpty) {
        sb.write('Hiện đang hiển thị ${customPlaylists.length} danh sách phát gồm: ${customPlaylists.join(", ")}.');
      } else {
        sb.write('Bạn chưa có danh sách phát riêng nào.');
      }
      return sb.toString();
    }

    if (screen == 'history_tab' || screen == 'history') {
      sb.write('Giao diện Lịch sử nghe bài.');
      final history = payload['recentHistory'] as List?;
      if (history != null && history.isNotEmpty) {
        final titles = history.map((h) => (h['title'] ?? '').toString()).where((t) => t.isNotEmpty).toList();
        sb.write(' Hiện đang hiển thị ${history.length} bài đã nghe. Bài mới nhất là "${titles.first}". Các bài tiếp theo gồm: ${titles.skip(1).take(4).join(", ")}.');
      } else {
        sb.write(' Lịch sử nghe của bạn hiện đang trống.');
      }
      return sb.toString();
    }

    if (screen == 'community_tab' || screen == 'community') {
      sb.write('Giao diện Cộng đồng. ');
      final titles = payload['visibleAudioTitles'] as List?;
      if (titles != null && titles.isNotEmpty) {
        sb.write('Các nhóm cộng đồng thi đua đang hiển thị gồm: ${titles.take(4).join(", ")}.');
      } else {
        sb.write('Chưa có danh sách cộng đồng nào hiển thị.');
      }
      return sb.toString();
    }

    if (screen == 'settings_tab' || screen == 'settings') {
      final rate = SystemSettingsManager.instance.speechRate;
      final aiVoice = SystemSettingsManager.instance.isAiVoiceEnabled ? 'Đang bật' : 'Đang tắt';
      final micState = SystemSettingsManager.instance.showFloatingMic ? 'Đang bật' : 'Đang tắt';
      final notifState = SystemSettingsManager.instance.isNotificationsEnabled ? 'Đang bật' : 'Đang tắt';
      return 'Giao diện Cài đặt đang hiển thị các mục: 1. Hồ sơ cá nhân. 2. Thẻ Kênh nội dung đang theo dõi. 3. Thẻ Lịch sử nghe. 4. Cụm cài đặt giọng nói phản hồi gồm Tốc độ đọc AI (${rate}x), Phản hồi giọng AI ($aiVoice), Nút Mic AI ($micState) và Thông báo bài học mới ($notifState).';
    }

    if (screen == 'audio_screen' || screen == 'lesson_tab' || screen == '/lesson' || screen == 'community_audio_screen') {
      final active = payload['activePlayingLesson'];
      final playerState = payload['playerState'] as Map?;
      final isPlayingStr = playerState?['isPlaying'] == true ? 'Đang phát' : 'Đang tạm dừng';
      final posSecs = (playerState?['positionSeconds'] as num?)?.toInt() ?? 0;
      final durSecs = (playerState?['durationSeconds'] as num?)?.toInt() ?? 0;
      final posStr = _formatSecondsToMinutes(posSecs);
      final durStr = _formatSecondsToMinutes(durSecs);
      final speed = playerState?['speed'] ?? 1.0;

      if (active is Map && active['title'] != null && active['title'].toString().isNotEmpty) {
        final creator = active['creatorName'] ?? 'Tác giả';
        return 'Màn hình Trình phát audio đang hiển thị bài học "${active['title']}" của $creator. Trạng thái $isPlayingStr ở thời điểm $posStr trên tổng thời lượng $durStr, tốc độ phát ${speed}x.';
      }
      return 'Màn hình trình phát audio bài học đang sẵn sàng.';
    }

    if (screen == 'search_tab' || screen == 'search') {
      final query = payload['searchQuery']?.toString();
      if (query != null && query.isNotEmpty) {
        sb.write('Giao diện Kết quả tìm kiếm cho từ khóa "$query": ');
        final titles = payload['visibleAudioTitles'] as List?;
        if (titles != null && titles.isNotEmpty) {
          sb.write('Các bài giảng audio hiển thị gồm: ${titles.take(4).join(", ")}.');
        } else {
          sb.write('Không có bài giảng audio nào phù hợp.');
        }
      } else {
        sb.write('Giao diện Tìm kiếm bài học đang sẵn sàng.');
      }
      return sb.toString();
    }

    // Default / Home Tab
    sb.write('Giao diện Trang chủ đang hiển thị các mục: ');
    sb.write('1. Ô tìm kiếm bài học và kênh tác giả ở phía trên. ');
    sb.write('2. Nút Mic Trợ lý AI màu vàng ở giữa thanh điều hướng. ');

    final selectedTopic = payload['selectedTopicName']?.toString();
    final displayTopic = (selectedTopic == null || selectedTopic == 'Tất cả' || selectedTopic == 'tat_ca')
        ? 'Đề xuất dành cho bạn'
        : selectedTopic;
    sb.write('3. Bảng chọn chủ đề, hiện đang lọc theo chủ đề "$displayTopic". ');

    int itemIdx = 4;
    final activeLesson = payload['activePlayingLesson'];
    if (activeLesson is Map && activeLesson['title'] != null && activeLesson['title'].toString().isNotEmpty) {
      sb.write('$itemIdx. Thẻ Bài học đang nghe dở bài "${activeLesson['title']}". ');
      itemIdx++;
    }
    final titles = payload['visibleAudioTitles'] as List?;
    if (titles != null && titles.isNotEmpty) {
      sb.write('$itemIdx. Các thẻ bài học gợi ý đang hiển thị trên màn hình gồm: ${titles.take(4).join(", ")}.');
    } else {
      sb.write('$itemIdx. Danh sách các bài học gợi ý.');
    }
    return sb.toString();
  }

  String _describeScreenPurpose(Map<String, dynamic> payload) {
    final screen = payload['currentScreen']?.toString() ?? 'home_tab';

    if (screen == 'home_topic_modal' || HomeTab.isTopicModalOpen) {
      return 'Bảng chọn chủ đề giúp bạn xem và lọc các bài học theo lĩnh vực yêu thích.';
    }
    if (screen == 'playlist_detail' || screen == 'playlist_detail_screen') {
      final plName = payload['activePlaylistName']?.toString() ?? 'danh sách phát';
      return 'Bạn đang ở trang Chi tiết danh sách phát $plName. Tại đây bạn có thể xem lại các audio bài học trong danh sách phát $plName hoặc tạo và xóa bài học khỏi danh sách.';
    }
    if (screen == 'favorite_tab' || screen == 'favorite') {
      return 'Bạn đang ở trang Yêu thích. Tại đây bạn có thể xem lại các audio bài học bạn đã thích hoặc tạo các danh sách phát để lưu audio bài học.';
    }
    if (screen == 'history_tab' || screen == 'history') {
      return 'Bạn đang ở trang Lịch sử nghe bài. Tại đây bạn có thể xem lại toàn bộ bài giảng audio bạn đã nghe gần đây và chọn nghe tiếp.';
    }
    if (screen == 'community_tab' || screen == 'community') {
      return 'Bạn đang ở trang Cộng đồng. Tại đây bạn có thể tham gia các nhóm cộng đồng thi đua tích lũy điểm XP và xem bảng xếp hạng mùa giải.';
    }
    if (screen == 'channel_tab' || screen == 'channel' || screen == 'channel_detail_screen' || screen == 'creator_channel') {
      final channelName = payload['channelName']?.toString() ?? 'tác giả';
      return 'Bạn đang ở trang Kênh tác giả $channelName. Tại đây bạn có thể theo dõi kênh và nghe các bài giảng do tác giả này phát hành.';
    }
    if (screen == 'settings_tab' || screen == 'settings') {
      return 'Bạn đang ở trang Cài đặt. Tại đây bạn có thể xem các kênh nội dung đang theo dõi, xem lại lịch sử nghe, tùy chỉnh tốc độ giọng AI và quản lý cài đặt ứng dụng.';
    }
    if (screen == 'audio_screen' || screen == 'lesson_tab' || screen == '/lesson' || screen == 'community_audio_screen') {
      return 'Bạn đang ở màn hình Đang phát audio. Tại đây bạn có thể lắng nghe bài giảng, tạm dừng, tua thời gian, thay đổi tốc độ phát, thêm bài học vào danh sách yêu thích và viết bình luận.';
    }
    if (screen == 'search_tab' || screen == 'search') {
      return 'Bạn đang ở trang Tìm kiếm. Tại đây bạn có thể tra cứu bài giảng audio hoặc kênh tác giả theo từ khóa.';
    }
    return 'Bạn đang ở Trang chủ. Tại đây bạn có thể xem bài học đang nghe dở, lọc bài học theo chủ đề và khám phá các audio bài học đề xuất.';
  }
}
