import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../config/routes/app_routes.dart';
import '../core/services/community_service.dart';
import '../core/services/notification_service.dart';
import '../core/services/supabase_service.dart';
import '../core/services/voice_command_service.dart';
import '../core/utils/app_navigator.dart';
import '../data/models/lesson_model.dart';
import '../data/models/notification_model.dart';
import '../presentation/screens/audio/audio_screen.dart';
import '../presentation/screens/audio/community_audio_screen.dart';
import '../presentation/screens/channel/channel_detail_screen.dart';
import '../presentation/screens/channel/channel_tab.dart';
import '../presentation/screens/community/community_detail_screen.dart';
import '../presentation/screens/community/community_tab.dart';
import '../presentation/screens/favorite/favorite_tab.dart';
import '../presentation/screens/history/history_tab.dart';
import '../presentation/screens/home/home_tab.dart';
import '../presentation/screens/notification/notification_screen.dart';
import '../presentation/screens/playlist/playlist_detail_screen.dart';

import '../presentation/screens/quiz/quiz_screen.dart';
import '../presentation/screens/settings/settings_tab.dart';
import '../presentation/screens/onboarding/interactive_onboarding_screen.dart';
import '../presentation/widgets/interactive_quiz_dialog.dart';
import '../presentation/widgets/report_audio_dialog.dart';
import '../presentation/widgets/report_community_dialog.dart';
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
  bool _wasAudioPlayingBeforeReport = false;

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
      } else if (normTranscript.contains('hien thi gi') ||
          normTranscript.contains('thong tin man hinh') ||
          normTranscript.contains('man hinh co gi') ||
          normTranscript.contains('doc man hinh') ||
          normTranscript.contains('doc thong tin') ||
          normTranscript.contains('doc tung') ||
          normTranscript.contains('doc noi dung') ||
          normTranscript.contains('doc danh sach') ||
          normTranscript.contains('doc bai')) {
        intent = 'read_screen_info';
      } else if (normTranscript.contains('danh sach phat') && (normTranscript.contains('co') || normTranscript.contains('hien co') || normTranscript.contains('doc') || normTranscript.contains('xem') || normTranscript.contains('liet ke') || normTranscript.contains('dang co'))) {
        intent = 'read_playlists';
      } else if ((normTranscript.contains('theo doi') || normTranscript.contains('follow')) && (normTranscript.contains('chua') || normTranscript.contains('co') || normTranscript.contains('trang thai') || normTranscript.contains('kiem tra'))) {
        intent = 'check_follow_status';
      }
    }

    // 2. Thực thi hành động tương ứng với Intent
    switch (intent) {
      case 'scroll_down':
        final scrolled = await AppContextCollector.instance.scrollDown();
        await HapticFeedback.lightImpact();
        if (!isPartOfMultiAction) {
          await SystemSettingsManager.instance.speakAndWait(
            scrolled ? 'Đã cuộn xuống dưới.' : 'Đã ở cuối trang, không thể cuộn thêm.',
          );
        }
        break;

      case 'scroll_up':
        final scrolled = await AppContextCollector.instance.scrollUp();
        await HapticFeedback.lightImpact();
        if (!isPartOfMultiAction) {
          await SystemSettingsManager.instance.speakAndWait(
            scrolled ? 'Đã cuộn lên trên.' : 'Đã ở đầu trang, không thể cuộn thêm.',
          );
        }
        break;

      case 'scroll_top':
        final scrolled = await AppContextCollector.instance.scrollToTop();
        await HapticFeedback.lightImpact();
        if (!isPartOfMultiAction) {
          await SystemSettingsManager.instance.speakAndWait(
            scrolled ? 'Đã cuộn về đầu trang.' : 'Đang ở ngay đầu trang.',
          );
        }
        break;

      case 'scroll_bottom':
        final scrolled = await AppContextCollector.instance.scrollToBottom();
        await HapticFeedback.lightImpact();
        if (!isPartOfMultiAction) {
          await SystemSettingsManager.instance.speakAndWait(
            scrolled ? 'Đã cuộn xuống cuối trang.' : 'Đang ở ngay cuối trang.',
          );
        }
        break;

      case 'read_visible_items':
      case 'read_visible_lessons':
      case 'list_lessons':
        final payload = AppContextCollector.instance.collectPayload();
        final mode = params['mode']?.toString() ?? 'default';
        final description = _readVisibleItemsDescription(payload, mode: mode);
        await SystemSettingsManager.instance.speakAndWait(description);
        break;

      case 'get_screen_location':
      case 'get_screen_state':
        if (result.speechResponse.isNotEmpty) {
          await SystemSettingsManager.instance.speakAndWait(result.speechResponse);
        } else {
          final payload = AppContextCollector.instance.collectPayload();
          final description = _getScreenLocationDescription(payload);
          await SystemSettingsManager.instance.speakAndWait(description);
        }
        break;

      case 'read_screen_info':
        if (result.speechResponse.isNotEmpty) {
          await SystemSettingsManager.instance.speakAndWait(result.speechResponse);
        } else {
          final payload = AppContextCollector.instance.collectPayload();
          final description = _readScreenInfoDescription(payload);
          await SystemSettingsManager.instance.speakAndWait(description);
        }
        break;

      case 'describe_screen_purpose':
      case 'get_screen_purpose':
        if (result.speechResponse.isNotEmpty) {
          await SystemSettingsManager.instance.speakAndWait(result.speechResponse);
        } else {
          final payload = AppContextCollector.instance.collectPayload();
          final description = _describeScreenPurpose(payload);
          await SystemSettingsManager.instance.speakAndWait(description);
        }
        break;

      case 'go_back':
      case 'pop':
      case 'navigate':
        final target = params['target']?.toString().trim() ?? '';
        final isHome = target == 'home_tab' || target == 'home' || target == 'main' || target == 'home_screen';

        final isBack = !isHome && (
            intent == 'go_back' ||
            intent == 'pop' ||
            target == 'back' ||
            target == 'previous' ||
            target == 'go_back' ||
            target == 'trở về' ||
            target == 'quay về' ||
            target.contains('trước')
        );

        if (isBack) {
          final navState = AppNavigator.navigatorKey.currentState;
          if (navState != null && navState.canPop()) {
            navState.pop();
            await SystemSettingsManager.instance.speakAndWait('Đã quay về giao diện trước.');
          } else if (context != null && Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
            await SystemSettingsManager.instance.speakAndWait('Đã quay về giao diện trước.');
          } else if (GlobalSearchController.instance.isSearchActive.value) {
            GlobalSearchController.instance.clearSearch();
            await SystemSettingsManager.instance.speakAndWait('Đã đóng kết quả tìm kiếm và quay về trang chủ.');
          } else {
            await SystemSettingsManager.instance.speakAndWait('Bạn đang ở trang chủ, không thể quay về trước.');
          }
          break;
        }

        if (target.isNotEmpty) {
          if (target == 'onboarding' || target == 'guide' || target == 'huong_dan') {
            final navState = AppNavigator.navigatorKey.currentState;
            if (navState != null) {
              navState.push(
                MaterialPageRoute(
                  settings: const RouteSettings(name: AppRoutes.onboarding),
                  builder: (_) => const InteractiveOnboardingScreen(),
                ),
              );
            }
            if (!isPartOfMultiAction) {
              await SystemSettingsManager.instance.speakAndWait(
                result.speechResponse.isNotEmpty
                    ? result.speechResponse
                    : 'Đang mở lại hướng dẫn sử dụng ứng dụng.',
              );
            }
            break;
          }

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

      case 'open_onboarding':
      case 'open_guide':
      case 'replay_onboarding':
        final navState = AppNavigator.navigatorKey.currentState;
        if (navState != null) {
          navState.push(
            MaterialPageRoute(
              settings: const RouteSettings(name: AppRoutes.onboarding),
              builder: (_) => const InteractiveOnboardingScreen(),
            ),
          );
        }
        if (!isPartOfMultiAction) {
          await SystemSettingsManager.instance.speakAndWait(
            result.speechResponse.isNotEmpty
                ? result.speechResponse
                : 'Đang mở lại hướng dẫn sử dụng ứng dụng.',
          );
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
            if (navState.canPop()) {
              navState.popUntil((route) => route.settings.name == AppRoutes.home || route.isFirst);
            }
            navState.push(
              MaterialPageRoute(
                settings: const RouteSettings(name: 'channel_detail_screen'),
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

      case 'play_recent_history':
        final currentScreen = AppContextCollector.instance.currentScreen;
        final isCommunityAudio = currentScreen == 'community_audio_screen' || currentScreen == 'community_roadmap_lesson';
        if (isCommunityAudio) {
          if (!isPartOfMultiAction) {
            await SystemSettingsManager.instance.speakAndWait(
              'Trong chặng nhiệm vụ cộng đồng, bài học phát tuyến tính theo lộ trình. Bạn vui lòng hoàn thành hoặc thoát chặng trước khi mở lại bài học cũ.',
            );
          }
          return;
        }

        final index = params['index'] is int
            ? params['index'] as int
            : int.tryParse(params['index']?.toString() ?? '0') ?? 0;
        await _playHistoryAtIndex(index, customSpeech: result.speechResponse);
        break;

      case 'open_notifications':
        await HapticFeedback.mediumImpact();
        final navState = AppNavigator.navigatorKey.currentState;
        if (navState != null) {
          navState.push(
            MaterialPageRoute(
              builder: (_) => const NotificationScreen(),
            ),
          );
          final unread = NotificationService.instance.unreadCountNotifier.value;
          final speech = unread > 0
              ? 'Đang mở danh sách thông báo. Bạn có $unread thông báo chưa đọc.'
              : 'Đang mở danh sách thông báo. Hiện tại bạn không có thông báo mới.';
          await SystemSettingsManager.instance.speakAndWait(speech);
        } else {
          await SystemSettingsManager.instance.speakAndWait('Không thể mở màn hình thông báo lúc này.');
        }
        break;

      case 'mark_all_notifications_read':
      case 'mark_notifications_read':
        await HapticFeedback.mediumImpact();
        if (NotificationScreen.activeMarkAllReadHandler != null) {
          NotificationScreen.activeMarkAllReadHandler!();
        } else {
          await NotificationService.instance.markAllAsRead();
        }
        await SystemSettingsManager.instance.speakAndWait('Đã đánh dấu tất cả thông báo thành đã đọc.');
        break;

      case 'read_unread_notifications':
        await HapticFeedback.mediumImpact();
        List<NotificationModel>? list;
        if (NotificationScreen.activeGetNotificationsHandler != null) {
          list = NotificationScreen.activeGetNotificationsHandler!();
        } else {
          list = await NotificationService.instance.fetchNotifications();
        }

        final unreadList = list.where((n) => !n.isRead).toList();
        if (unreadList.isEmpty) {
          await SystemSettingsManager.instance.speakAndWait('Bạn không có thông báo mới chưa đọc nào.');
          break;
        }

        final sb = StringBuffer('Bạn có ${unreadList.length} thông báo chưa đọc: ');
        for (int i = 0; i < unreadList.length; i++) {
          final item = unreadList[i];
          final bodyText = item.body != null && item.body!.isNotEmpty ? ': ${item.body}' : '';
          sb.write('Thông báo ${i + 1}: ${item.title}$bodyText. ');
        }
        await SystemSettingsManager.instance.speakAndWait(sb.toString());
        break;

      case 'clear_all_notifications':
      case 'clear_notifications':
        await HapticFeedback.mediumImpact();
        if (NotificationScreen.activeClearAllHandler != null) {
          await NotificationScreen.activeClearAllHandler!();
        } else {
          await NotificationService.instance.clearAllNotifications();
        }
        await SystemSettingsManager.instance.speakAndWait('Đã xóa toàn bộ lịch sử thông báo.');
        break;

      case 'read_notification_index':
      case 'read_single_notification':
        await HapticFeedback.mediumImpact();
        final indexVal = params['index'];
        int idx = 0;
        if (indexVal is num) {
          idx = indexVal.toInt();
        } else if (indexVal != null) {
          idx = int.tryParse(indexVal.toString()) ?? 0;
        }

        List<NotificationModel>? list;
        if (NotificationScreen.activeGetNotificationsHandler != null) {
          list = NotificationScreen.activeGetNotificationsHandler!();
        } else {
          list = await NotificationService.instance.fetchNotifications();
        }

        if (list.isEmpty) {
          await SystemSettingsManager.instance.speakAndWait('Danh sách thông báo hiện đang trống.');
          break;
        }

        if (idx < 0 || idx >= list.length) {
          await SystemSettingsManager.instance.speakAndWait(
            'Bạn hiện có ${list.length} thông báo. Vui lòng chọn vị trí từ 1 đến ${list.length}.',
          );
          break;
        }

        final item = list[idx];
        final readStatus = item.isRead ? 'Đã đọc' : 'Chưa đọc';
        final bodyText = item.body != null && item.body!.isNotEmpty ? '. Nội dung: ${item.body}' : '';
        await SystemSettingsManager.instance.speakAndWait(
          'Thông báo thứ ${idx + 1}: ${item.title}. Trạng thái: $readStatus$bodyText.',
        );
        break;

      case 'read_notifications':
      case 'get_notifications':
        await HapticFeedback.mediumImpact();
        List<NotificationModel>? list;
        if (NotificationScreen.activeGetNotificationsHandler != null) {
          list = NotificationScreen.activeGetNotificationsHandler!();
        } else {
          list = await NotificationService.instance.fetchNotifications();
        }

        if (list.isEmpty) {
          await SystemSettingsManager.instance.speakAndWait('Danh sách thông báo của bạn hiện đang trống.');
          break;
        }

        final count = math.min(5, list.length);
        final sb = StringBuffer('Danh sách thông báo gồm ${list.length} mục. Dưới đây là $count thông báo mới nhất: ');
        for (int i = 0; i < count; i++) {
          final item = list[i];
          final readStatus = item.isRead ? '' : 'chưa đọc ';
          final bodyText = item.body != null && item.body!.isNotEmpty ? ': ${item.body}' : '';
          sb.write('Thông báo $readStatus${i + 1}: ${item.title}$bodyText. ');
        }
        await SystemSettingsManager.instance.speakAndWait(sb.toString());
        break;

      case 'report_audio':
        await HapticFeedback.mediumImpact();
        if (AudioScreenWidget.activeReportAudioHandler == null && CommunityAudioScreenWidget.activeReportAudioHandler == null) {
          await HapticFeedback.vibrate();
          await SystemSettingsManager.instance.speakAndWait('Vui lòng mở giao diện phát bài học audio để thực hiện báo cáo vi phạm.');
          break;
        }

        if (GlobalAudioController.instance.isPlaying) {
          _wasAudioPlayingBeforeReport = true;
          GlobalAudioController.instance.pause();
        }

        final reasonIdx = params['index'] is int ? params['index'] as int : int.tryParse(params['index']?.toString() ?? params['reason_index']?.toString() ?? '-1') ?? -1;
        final reasonTxt = params['reason']?.toString().trim() ?? params['content']?.toString().trim();

        if (ReportAudioDialog.activeSubmitReportHandler != null) {
          if ((reasonIdx >= 1) || (reasonTxt != null && reasonTxt.isNotEmpty)) {
            final res = await ReportAudioDialog.activeSubmitReportHandler!(reasonIndex: reasonIdx >= 1 ? reasonIdx : null, reasonText: reasonTxt);
            if (res['status'] == 'success') {
              await SystemSettingsManager.instance.speakAndWait('Đã chọn lý do "${res['reason']}" và gửi báo cáo vi phạm bài học thành công! Ban Quản Trị sẽ tiến hành kiểm duyệt.');
              if (_wasAudioPlayingBeforeReport) {
                _wasAudioPlayingBeforeReport = false;
                GlobalAudioController.instance.play();
              }
            } else {
              await SystemSettingsManager.instance.speakAndWait('Không tìm thấy lý do phù hợp. Vui lòng chọn lại.');
            }
          } else {
            final reasons = ReportAudioDialog.activeGetReasonsHandler?.call() ?? [];
            final sb = StringBuffer('Cửa sổ báo cáo bài học đang mở gồm ${reasons.length} lý do: ');
            for (int i = 0; i < reasons.length; i++) {
              sb.write('${i + 1}: ${reasons[i]}. ');
            }
            sb.write('Bạn chọn lý do thứ mấy?');
            await SystemSettingsManager.instance.speakAndWait(sb.toString());
          }
          break;
        }

        final openHandler = AudioScreenWidget.activeReportAudioHandler ?? CommunityAudioScreenWidget.activeReportAudioHandler;
        final futureRes = openHandler!();

        await Future.delayed(const Duration(milliseconds: 350));
        if ((reasonIdx >= 1) || (reasonTxt != null && reasonTxt.isNotEmpty)) {
          if (ReportAudioDialog.activeSubmitReportHandler != null) {
            final res = await ReportAudioDialog.activeSubmitReportHandler!(reasonIndex: reasonIdx >= 1 ? reasonIdx : null, reasonText: reasonTxt);
            if (res['status'] == 'success') {
              await SystemSettingsManager.instance.speakAndWait('Đã chọn lý do "${res['reason']}" và gửi báo cáo vi phạm bài học thành công!');
              if (_wasAudioPlayingBeforeReport) {
                _wasAudioPlayingBeforeReport = false;
                GlobalAudioController.instance.play();
              }
              break;
            }
          }
        }

        final reasons = ReportAudioDialog.activeGetReasonsHandler?.call() ?? [];
        if (reasons.isNotEmpty) {
          final sb = StringBuffer('Đã mở cửa sổ báo cáo vi phạm bài học. Gồm ${reasons.length} lý do: ');
          for (int i = 0; i < reasons.length; i++) {
            sb.write('${i + 1}: ${reasons[i]}. ');
          }
          sb.write('Vui lòng đọc số thứ tự hoặc lý do bạn chọn để gửi báo cáo.');
          await SystemSettingsManager.instance.speakAndWait(sb.toString());
        } else {
          final status = await futureRes;
          if (status == 'already_reported') {
            await SystemSettingsManager.instance.speakAndWait('Bạn đã gửi báo cáo vi phạm cho bài học này trước đó rồi.');
          } else if (status == 'unauthenticated') {
            await SystemSettingsManager.instance.speakAndWait('Vui lòng đăng nhập để gửi báo cáo vi phạm bài học.');
          }
          if (_wasAudioPlayingBeforeReport) {
            _wasAudioPlayingBeforeReport = false;
            GlobalAudioController.instance.play();
          }
        }
        break;

      case 'report_channel':
        await HapticFeedback.mediumImpact();
        if (CreatorChannelDetailScreen.activeReportChannelHandler != null) {
          CreatorChannelDetailScreen.activeReportChannelHandler!();
          await SystemSettingsManager.instance.speakAndWait('Đã mở cửa sổ báo cáo vi phạm kênh tác giả.');
        } else {
          await HapticFeedback.vibrate();
          await SystemSettingsManager.instance.speakAndWait('Vui lòng mở trang chi tiết kênh tác giả để thực hiện báo cáo kênh.');
        }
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
        AppNavigator.switchTab(0);
        GlobalSearchController.instance.performSearch(query);
        break;

      case 'clear_community_search':
        if (CommunityTab.activeSearchCommunityHandler != null) {
          CommunityTab.activeSearchCommunityHandler!('', 'Tất cả');
          await HapticFeedback.lightImpact();
          await SystemSettingsManager.instance.speakAndWait('Đã xóa từ khóa tìm kiếm và hiển thị tất cả các cộng đồng.');
        } else {
          await SystemSettingsManager.instance.speakAndWait('Đã xóa từ khóa tìm kiếm tại Tab Cộng đồng.');
        }
        break;

      case 'clear_search':
      case 'reset_search':
      case 'clear_filter':
        final scope = params['scope']?.toString().toLowerCase().trim() ?? '';
        final currentScreen = AppContextCollector.instance.currentScreen;
        if (scope == 'community' || currentScreen == 'community_tab' || currentScreen == 'community') {
          if (CommunityTab.activeSearchCommunityHandler != null) {
            CommunityTab.activeSearchCommunityHandler!('', 'Tất cả');
            await HapticFeedback.lightImpact();
            await SystemSettingsManager.instance.speakAndWait('Đã xóa từ khóa tìm kiếm và hiển thị tất cả các cộng đồng.');
          } else {
            await SystemSettingsManager.instance.speakAndWait('Đã xóa từ khóa tìm kiếm tại Tab Cộng đồng.');
          }
        } else {
          GlobalSearchController.instance.clearSearch();
          await SystemSettingsManager.instance.speakAndWait('Đã xóa từ khóa tìm kiếm bài học và quay về trang chủ.');
        }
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
        final playHandler = CommunityDetailScreen.activePlayMissionHandler;
        if (playHandler != null) {
          final res = await playHandler(
            roadmapIndex: roadmapIdx >= 0 ? roadmapIdx : null,
            missionIndex: missionIdx >= 0 ? missionIdx : null,
            missionTitle: missionTitle.isNotEmpty ? missionTitle : null,
          );
          if (res['success'] == true) {
            await HapticFeedback.mediumImpact();
            await SystemSettingsManager.instance.speakAndWait(
              'Đang mở chặng bài học ${res['missionTitle']} thuộc lộ trình ${res['roadmapTitle']}.',
            );
            return;
          } else if (res['isLocked'] == true) {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait(
              res['error']?.toString() ?? 'Chặng nhiệm vụ hiện đang bị khóa.',
            );
            return;
          } else {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait(
              res['error']?.toString() ?? 'Không thể mở chặng nhiệm vụ.',
            );
            return;
          }
        }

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

      case 'search_community':
      case 'filter_community':
      case 'filter_tier':
        final query = params['query']?.toString().trim() ?? params['keyword']?.toString().trim() ?? '';
        final rawTier = params['tier']?.toString().trim() ?? params['filter']?.toString().trim();
        final normalizedTier = _normalizeCommunityTier(rawTier);

        final currentScreen = AppContextCollector.instance.currentScreen;
        if (currentScreen != 'community_tab' && currentScreen != 'community') {
          AppNavigator.switchTab(1);
          await Future.delayed(const Duration(milliseconds: 300));
        }

        if (CommunityTab.activeSearchCommunityHandler != null) {
          CommunityTab.activeSearchCommunityHandler!(query, rawTier != null && rawTier.isNotEmpty ? normalizedTier : null);
          await HapticFeedback.lightImpact();
          final sb = StringBuffer();
          if (query.isNotEmpty) {
            sb.write('Đã tìm kiếm cộng đồng theo từ khóa "$query"');
            if (rawTier != null && rawTier.isNotEmpty && normalizedTier != 'Tất cả') {
              sb.write(' thuộc hạng $normalizedTier.');
            } else {
              sb.write('.');
            }
          } else if (rawTier != null && rawTier.isNotEmpty) {
            if (normalizedTier == 'Tất cả') {
              sb.write('Đã chọn hiển thị tất cả các cộng đồng.');
            } else {
              sb.write('Đã chọn bộ lọc cộng đồng hạng $normalizedTier.');
            }
          } else {
            sb.write('Đã chọn hiển thị tất cả các cộng đồng.');
          }
          await SystemSettingsManager.instance.speakAndWait(sb.toString());
        } else {
          await SystemSettingsManager.instance.speakAndWait('Đã chuyển sang tab Cộng đồng.');
        }
        break;

      case 'open_community':
      case 'enter_community':
      case 'open_joined_community':
        final name = params['name']?.toString().trim() ?? params['community_name']?.toString().trim() ?? '';
        final index = params['index'] is int ? params['index'] as int : int.tryParse(params['index']?.toString() ?? '-1') ?? -1;
        final onlyJoined = params['only_joined'] == true || intent == 'open_joined_community';

        if (CommunityTab.activeOpenCommunityDetailHandler != null) {
          final ok = CommunityTab.activeOpenCommunityDetailHandler!(name, index >= 0 ? index : null, onlyJoined);
          if (ok) {
            await HapticFeedback.mediumImpact();
            await SystemSettingsManager.instance.speakAndWait('Đang mở thông tin kênh cộng đồng.');
          } else {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait('Không tìm thấy cộng đồng phù hợp trong danh sách.');
          }
        } else {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng mở tab Cộng đồng để truy cập các kênh cộng đồng.');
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
          await HapticFeedback.mediumImpact();
          await SystemSettingsManager.instance.speakAndWait(
            result.speechResponse.isNotEmpty ? result.speechResponse : 'Đã theo dõi kênh tác giả thành công.',
          );
          break;
        }
        if (GlobalAudioController.instance.hasDelegate) {
          GlobalAudioController.instance.toggleFollow(follow: true);
          await HapticFeedback.mediumImpact();
          await SystemSettingsManager.instance.speakAndWait(
            result.speechResponse.isNotEmpty ? result.speechResponse : 'Đã theo dõi kênh tác giả thành công.',
          );
          break;
        }
        await SystemSettingsManager.instance.speakAndWait('Không tìm thấy thông tin kênh tác giả để theo dõi.');
        break;

      case 'unfollow_creator':
      case 'unfollow_channel':
        if (CreatorChannelDetailScreen.activeToggleFollowWithParamHandler != null) {
          CreatorChannelDetailScreen.activeToggleFollowWithParamHandler!(false);
          await HapticFeedback.mediumImpact();
          await SystemSettingsManager.instance.speakAndWait(
            result.speechResponse.isNotEmpty ? result.speechResponse : 'Đã hủy theo dõi kênh tác giả.',
          );
          break;
        }
        if (GlobalAudioController.instance.hasDelegate) {
          GlobalAudioController.instance.toggleFollow(follow: false);
          await HapticFeedback.mediumImpact();
          await SystemSettingsManager.instance.speakAndWait(
            result.speechResponse.isNotEmpty ? result.speechResponse : 'Đã hủy theo dõi kênh tác giả.',
          );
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
          final normSearch = _normalizeText(playlistName);
          for (final pl in visiblePlaylists) {
            final name = (pl['name'] ?? '').toString();
            final normName = _normalizeText(name);
            final isFav = pl['isDefaultFavorite'] == true;
            if (normName.contains(normSearch) || normSearch.contains(normName) ||
                (normSearch.contains('yeu thich') && isFav)) {
              playlistId = pl['id']?.toString();
              targetTitle = isFav ? 'Yêu thích' : name;
              break;
            }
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
            if (navState.canPop()) {
              navState.popUntil((route) => route.settings.name == AppRoutes.home || route.isFirst);
            }
            navState.push(
              MaterialPageRoute(
                settings: const RouteSettings(name: 'playlist_detail'),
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
      case 'create_playlist_and_save':
        final name = params['name']?.toString().trim() ?? params['playlist_name']?.toString().trim() ?? '';
        final shouldSaveCurrent = intent == 'create_playlist_and_save' ||
            params['save_current'] == true ||
            params['save_current'] == 'true' ||
            params['save'] == true;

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

          if (shouldSaveCurrent && activeLesson != null && activeLesson['id'] != null && newId != null) {
            await SupabaseService.client.from('playlist_items').insert({
              'playlist_id': newId,
              'lesson_id': activeLesson['id'],
            });
            GlobalAudioController.instance.notifyPlaylistSaved(newId);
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
              .select('name, is_default_favorite')
              .eq('owner_id', userId)
              .order('is_default_favorite', ascending: false)
              .order('created_at', ascending: false);

          final playlistList = List<Map<String, dynamic>>.from(res as List);

          if (playlistList.isNotEmpty) {
            final names = playlistList
                .map((e) {
                  final isFav = e['is_default_favorite'] == true;
                  final rawName = (e['name'] ?? '').toString();
                  return isFav ? 'Yêu thích' : rawName;
                })
                .where((n) => n.isNotEmpty)
                .toList();

            await SystemSettingsManager.instance.speakAndWait(
              'Các danh sách phát hiện có của bạn gồm: ${names.join(", ")}.',
            );
          } else {
            await SystemSettingsManager.instance.speakAndWait('Bạn hiện có danh sách phát Yêu thích mặc định.');
          }
        } catch (e) {
          debugPrint('Error reading playlists: $e');
          await SystemSettingsManager.instance.speakAndWait('Không thể lấy danh sách phát: $e');
        }
        break;

      case 'read_playlist_items':
      case 'get_playlist_items':
      case 'list_playlist_items':
      case 'read_playlist_lessons':
        final activePlaylistName = AppContextCollector.instance.activePlaylistName;
        final activeItems = AppContextCollector.instance.activePlaylistItems;
        final targetPlaylistName = params['playlist_name']?.toString().trim() ?? activePlaylistName ?? '';

        if (activeItems.isNotEmpty && (targetPlaylistName.isEmpty || _normalizeText(targetPlaylistName) == _normalizeText(activePlaylistName ?? ''))) {
          final countStr = params['count']?.toString();
          int limit = activeItems.length;
          if (countStr != null && int.tryParse(countStr) != null) {
            limit = math.min(int.parse(countStr), activeItems.length);
          } else {
            limit = math.min(5, activeItems.length);
          }
          final plName = activePlaylistName ?? 'này';
          final sb = StringBuffer('Danh sách phát $plName đang có ${activeItems.length} bài học. Dưới đây là $limit bài đầu tiên: ');
          for (int i = 0; i < limit; i++) {
            final title = (activeItems[i]['title'] ?? activeItems[i]['name'] ?? '').toString();
            final creator = activeItems[i]['creatorName']?.toString();
            if (creator != null && creator.isNotEmpty && creator != 'Tác giả') {
              sb.write('Bài thứ ${i + 1}: $title của tác giả $creator. ');
            } else {
              sb.write('Bài thứ ${i + 1}: $title. ');
            }
          }
          await SystemSettingsManager.instance.speakAndWait(sb.toString());
          break;
        }

        if (targetPlaylistName.isNotEmpty) {
          final userId = SupabaseService.currentUserId;
          if (userId != null) {
            try {
              final plRes = await SupabaseService.client
                  .from('playlists')
                  .select('id, name')
                  .eq('owner_id', userId)
                  .ilike('name', '%$targetPlaylistName%')
                  .limit(1)
                  .maybeSingle();

              if (plRes != null) {
                final plId = plRes['id'].toString();
                final plName = plRes['name'].toString();

                final itemsRes = await SupabaseService.client
                    .from('playlist_items')
                    .select('lessons(title, profiles!lessons_creator_id_fkey(full_name))')
                    .eq('playlist_id', plId)
                    .order('added_at', ascending: false)
                    .limit(5);

                final fetchedItems = List<Map<String, dynamic>>.from(itemsRes as List);
                if (fetchedItems.isNotEmpty) {
                  final sb = StringBuffer('Danh sách phát $plName có ${fetchedItems.length} bài học: ');
                  for (int i = 0; i < fetchedItems.length; i++) {
                    final l = fetchedItems[i]['lessons'];
                    if (l is Map) {
                      final t = l['title'] ?? '';
                      final c = l['profiles'] is Map ? l['profiles']['full_name'] : null;
                      if (c != null) {
                        sb.write('Bài thứ ${i + 1}: $t của $c. ');
                      } else {
                        sb.write('Bài thứ ${i + 1}: $t. ');
                      }
                    }
                  }
                  await SystemSettingsManager.instance.speakAndWait(sb.toString());
                  break;
                } else {
                  await SystemSettingsManager.instance.speakAndWait('Danh sách phát $plName hiện chưa có bài học nào.');
                  break;
                }
              }
            } catch (e) {
              debugPrint('Error reading playlist items by name: $e');
            }
          }
        }

        await SystemSettingsManager.instance.speakAndWait(
          targetPlaylistName.isNotEmpty
              ? 'Không tìm thấy bài học trong danh sách phát $targetPlaylistName.'
              : 'Danh sách phát hiện tại chưa có bài học nào.',
        );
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
            List<String> playlistNames = [];
            try {
              final res = await SupabaseService.client
                  .from('playlists')
                  .select('name, is_default_favorite')
                  .eq('owner_id', userId)
                  .order('is_default_favorite', ascending: false)
                  .order('created_at', ascending: false);
              final list = List<Map<String, dynamic>>.from(res as List);
              playlistNames = list
                  .map((p) => p['is_default_favorite'] == true ? 'Yêu thích' : (p['name'] ?? '').toString())
                  .where((n) => n.isNotEmpty)
                  .toList();
            } catch (e) {
              debugPrint('Error loading playlist names for speech: $e');
            }

            if (playlistNames.isEmpty) {
              final visible = AppContextCollector.instance.visiblePlaylists;
              if (visible.isNotEmpty) {
                playlistNames = visible
                    .map((p) => p['isDefaultFavorite'] == true ? 'Yêu thích' : (p['name'] ?? '').toString())
                    .where((n) => n.isNotEmpty)
                    .toList();
              }
            }

            if (playlistNames.isEmpty) {
              playlistNames = ['Yêu thích'];
            }

            await SystemSettingsManager.instance.speakAndWait(
              'Đã mở cửa sổ chọn danh sách phát. Các danh sách phát hiện có của bạn gồm: ${playlistNames.join(", ")}. Bạn có thể chọn trên màn hình hoặc đọc tên danh sách phát để lưu.',
            );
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

          Map<String, dynamic>? matchedPlaylist = res != null ? Map<String, dynamic>.from(res) : null;

          if (matchedPlaylist == null) {
            final visiblePlaylists = AppContextCollector.instance.visiblePlaylists;
            final normSearch = _normalizeText(targetName);
            for (final pl in visiblePlaylists) {
              final name = pl['name']?.toString() ?? '';
              final normName = _normalizeText(name);
              final isFav = pl['isDefaultFavorite'] == true;
              if (normName.contains(normSearch) || normSearch.contains(normName) || (normSearch.contains('yeu thich') && isFav)) {
                matchedPlaylist = {
                  'id': pl['id'],
                  'name': isFav ? 'Yêu thích' : name,
                  'is_default_favorite': isFav,
                };
                break;
              }
            }
          }

          if (matchedPlaylist == null && _normalizeText(targetName).contains('yeu thich')) {
            final favRes = await SupabaseService.client
                .from('playlists')
                .select('id, name, is_default_favorite')
                .eq('owner_id', userId)
                .eq('is_default_favorite', true)
                .limit(1)
                .maybeSingle();
            if (favRes != null) {
              matchedPlaylist = Map<String, dynamic>.from(favRes);
            }
          }

          if (matchedPlaylist != null) {
            final plId = matchedPlaylist['id'].toString();
            final isFav = matchedPlaylist['is_default_favorite'] == true;
            final plName = isFav ? 'Yêu thích' : (matchedPlaylist['name']?.toString() ?? 'Yêu thích');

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
            GlobalAudioController.instance.notifyPlaylistSaved(plId);
            if (isFav) {
              GlobalAudioController.instance.toggleFavorite(setFavorite: true);
            }
            FavoriteTab.markDirty();
            await SystemSettingsManager.instance.speakAndWait('Đã lưu bài học vào danh sách phát $plName thành công.');
            return;
          } else {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait(
              'Không tìm thấy danh sách phát $targetName trong hệ thống của bạn.',
            );
            return;
          }
        } catch (e) {
          debugPrint('Error adding to playlist: $e');
          await SystemSettingsManager.instance.speakAndWait('Không thể lưu vào danh sách phát: $e');
        }
        break;

      case 'ai_comment':
      case 'generate_comment':
        final mainIdea = params['main_idea']?.toString().trim() ?? params['content']?.toString().trim() ?? 'Bài học này rất bổ ích và dễ hiểu.';
        if (AudioScreenWidget.activeGenerateAiCommentHandler != null) {
          final generatedText = await AudioScreenWidget.activeGenerateAiCommentHandler!(mainIdea);
          if (generatedText != null && generatedText.isNotEmpty) {
            await HapticFeedback.mediumImpact();
            await SystemSettingsManager.instance.speakAndWait('Tôi đã dùng AI hoàn thiện nội dung bình luận cho bạn: "$generatedText". Bạn chọn bấm gửi ngay hay viết lại?');
          } else {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait('Không thể tạo gợi ý bình luận bằng AI. Vui lòng thử lại.');
          }
        } else {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng mở bài học audio để tạo gợi ý bình luận bằng AI.');
        }
        break;

      case 'read_draft_comment':
      case 'get_draft_comment':
        final draft = AudioScreenWidget.activeGetDraftCommentHandler?.call();
        if (draft != null && draft.trim().isNotEmpty) {
          await SystemSettingsManager.instance.speakAndWait('Bình luận bạn đang soạn là: "$draft".');
        } else {
          await SystemSettingsManager.instance.speakAndWait('Bạn chưa viết nội dung bình luận nào.');
        }
        break;

      case 'clear_draft_comment':
      case 'cancel_comment':
        AudioScreenWidget.activeClearCommentHandler?.call();
        await HapticFeedback.lightImpact();
        await SystemSettingsManager.instance.speakAndWait('Đã xóa nội dung bình luận đang soạn.');
        break;

      case 'read_comments':
      case 'get_comments':
        final comments = AudioScreenWidget.activeGetCommentsHandler?.call();
        if (comments == null || comments.isEmpty) {
          await SystemSettingsManager.instance.speakAndWait('Bài học này chưa có bình luận nào.');
        } else {
          final countStr = params['count']?.toString();
          int limit = comments.length;
          if (countStr != null && int.tryParse(countStr) != null) {
            limit = math.min(int.parse(countStr), comments.length);
          } else {
            limit = math.min(3, comments.length);
          }
          final sb = StringBuffer('Bài học hiện có ${comments.length} bình luận. Dưới đây là $limit bình luận đầu tiên: ');
          for (int i = 0; i < limit; i++) {
            final c = comments[i];
            sb.write('Bình luận thứ ${i + 1} của ${c['author']}: ${c['content']}. ');
          }
          await SystemSettingsManager.instance.speakAndWait(sb.toString());
        }
        break;

      case 'reply_comment':
        final index = params['index'] is int ? params['index'] as int : int.tryParse(params['index']?.toString() ?? '1') ?? 1;
        final content = params['content']?.toString().trim() ?? '';
        if (content.isEmpty) {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng đọc nội dung câu trả lời bình luận.');
          break;
        }
        if (AudioScreenWidget.activeReplyCommentHandler != null) {
          final ok = await AudioScreenWidget.activeReplyCommentHandler!(index, content);
          if (ok) {
            await HapticFeedback.mediumImpact();
            await SystemSettingsManager.instance.speakAndWait('Đã gửi phản hồi cho bình luận thứ $index thành công.');
          } else {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait('Không tìm thấy bình luận thứ $index để phản hồi.');
          }
        } else {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng mở giao diện bài học audio để phản hồi bình luận.');
        }
        break;

      case 'delete_comment':
        final index = params['index'] is int ? params['index'] as int : int.tryParse(params['index']?.toString() ?? '-1') ?? -1;
        final content = params['content']?.toString().trim() ?? params['comment']?.toString().trim() ?? '';
        final deleteAll = params['delete_all'] == true || params['all'] == true;

        if (AudioScreenWidget.activeDeleteCommentHandler != null) {
          final res = await AudioScreenWidget.activeDeleteCommentHandler!(
            index: index >= 1 ? index : null,
            content: content.isNotEmpty ? content : null,
            deleteAll: deleteAll,
          );
          final status = res['status']?.toString();
          if (status == 'no_own_comments') {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait('Bạn chưa đăng bình luận nào trong bài học này để xóa.');
          } else if (status == 'multiple_own_comments') {
            await HapticFeedback.lightImpact();
            final count = res['count'];
            final latest = res['latestContent'];
            await SystemSettingsManager.instance.speakAndWait('Bạn đang có $count bình luận trong bài học này. Bình luận mới nhất là "$latest". Bạn muốn xóa bình luận thứ mấy hay muốn xóa tất cả bình luận của bạn?');
          } else if (status == 'deleted_all_success') {
            await HapticFeedback.mediumImpact();
            final count = res['count'];
            await SystemSettingsManager.instance.speakAndWait('Đã xóa tất cả $count bình luận của bạn trong bài học này thành công!');
          } else if (status == 'content_not_found') {
            await HapticFeedback.vibrate();
            final q = res['query'];
            await SystemSettingsManager.instance.speakAndWait('Không tìm thấy bình luận nào của bạn có nội dung "$q".');
          } else if (status == 'not_owner') {
            await HapticFeedback.vibrate();
            final author = res['author'] ?? 'người khác';
            final idx = res['index'] ?? index;
            await SystemSettingsManager.instance.speakAndWait('Bình luận thứ $idx là của $author. Bạn chỉ có thể xóa bình luận do chính mình đã đăng.');
          } else if (status == 'success') {
            await HapticFeedback.mediumImpact();
            final deletedContent = res['content'];
            if (deletedContent != null && deletedContent.toString().isNotEmpty) {
              await SystemSettingsManager.instance.speakAndWait('Đã xóa bình luận của bạn thành công: "$deletedContent".');
            } else {
              await SystemSettingsManager.instance.speakAndWait('Đã xóa bình luận của bạn thành công.');
            }
          } else {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait('Không tìm thấy bình luận phù hợp để xóa.');
          }
        } else {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng mở giao diện bài học audio để xóa bình luận.');
        }
        break;

      case 'report_comment':
        final index = params['index'] is int ? params['index'] as int : int.tryParse(params['index']?.toString() ?? '-1') ?? -1;
        final authorOrContent = params['target']?.toString().trim() ?? params['author']?.toString().trim() ?? params['content']?.toString().trim() ?? '';
        final reason = params['reason']?.toString().trim();
        if (AudioScreenWidget.activeReportCommentHandler != null) {
          final res = await AudioScreenWidget.activeReportCommentHandler!(
            index: index >= 1 ? index : null,
            authorOrContent: authorOrContent.isNotEmpty ? authorOrContent : null,
            reason: (reason != null && reason.isNotEmpty) ? reason : null,
          );
          final status = res['status']?.toString();
          final author = res['author'] ?? 'người dùng';
          final idx = res['index'] ?? 1;

          if (status == 'own_comment') {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait('Bạn không thể báo cáo bình luận do chính mình đã đăng.');
          } else if (status == 'already_reported') {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait('Bạn đã báo cáo bình luận này trước đó.');
          } else if (status == 'modal_opened') {
            await HapticFeedback.lightImpact();
            await SystemSettingsManager.instance.speakAndWait('Đã mở cửa sổ chọn lý do báo cáo cho bình luận thứ $idx của $author. Bạn vui lòng chọn hoặc nói lý do báo cáo.');
          } else if (status == 'success') {
            await HapticFeedback.mediumImpact();
            await SystemSettingsManager.instance.speakAndWait('Đã gửi báo cáo vi phạm cho bình luận thứ $idx thành công. Cảm ơn bạn đã phản hồi!');
          } else {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait('Không tìm thấy bình luận phù hợp để báo cáo.');
          }
        } else {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng mở giao diện bài học audio để báo cáo bình luận.');
        }
        break;

      case 'open_recommended_audios':
      case 'open_related_audios':
        final currentScreen = AppContextCollector.instance.currentScreen;
        if (currentScreen == 'audio' || currentScreen == 'community_audio') {
          if (AudioScreenWidget.activeSwitchTabHandler != null) {
            AudioScreenWidget.activeSwitchTabHandler!(1);
            await HapticFeedback.lightImpact();
            await SystemSettingsManager.instance.speakAndWait('Đã mở tab Audio gợi ý liên quan.');
          } else {
            await SystemSettingsManager.instance.speakAndWait('Đã chuyển sang tab Audio gợi ý.');
          }
        } else {
          AppNavigator.switchTab(0);
          await Future.delayed(const Duration(milliseconds: 300));
          if (HomeTab.activeSelectTopicHandler != null) {
            HomeTab.activeSelectTopicHandler!(null, 'Đề xuất dành cho bạn');
          }
          await HapticFeedback.lightImpact();
          await SystemSettingsManager.instance.speakAndWait('Đã chuyển về Trang chủ và chọn danh sách bài học Audio đề xuất.');
        }
        break;

      case 'read_report_reasons':
      case 'get_report_reasons':
        final reasons = ReportAudioDialog.activeGetReasonsHandler?.call() ??
            ReportCommunityDialog.activeGetReasonsHandler?.call() ??
            AudioScreenWidget.activeGetReportReasonsHandler?.call();
        if (reasons != null && reasons.isNotEmpty) {
          final sb = StringBuffer('Cửa sổ báo cáo đang mở gồm ${reasons.length} lý do: ');
          for (int i = 0; i < reasons.length; i++) {
            sb.write('${i + 1}: ${reasons[i]}. ');
          }
          sb.write('Bạn chọn lý do thứ mấy?');
          await SystemSettingsManager.instance.speakAndWait(sb.toString());
        } else {
          await SystemSettingsManager.instance.speakAndWait('Chưa mở cửa sổ chọn lý do báo cáo trên màn hình.');
        }
        break;

      case 'select_report_reason':
      case 'submit_report_reason':
        final index = params['index'] is int ? params['index'] as int : int.tryParse(params['index']?.toString() ?? params['reason_index']?.toString() ?? '-1') ?? -1;
        final reasonText = params['reason']?.toString().trim() ?? params['content']?.toString().trim();

        if (ReportAudioDialog.activeSubmitReportHandler != null) {
          final res = await ReportAudioDialog.activeSubmitReportHandler!(
            reasonIndex: index >= 1 ? index : null,
            reasonText: reasonText,
          );
          final status = res['status']?.toString();
          final reasonName = res['reason'] ?? 'đã chọn';
          if (status == 'success') {
            await HapticFeedback.mediumImpact();
            await SystemSettingsManager.instance.speakAndWait('Đã chọn lý do "$reasonName" và gửi báo cáo vi phạm bài học thành công! Ban Quản Trị sẽ tiến hành kiểm duyệt.');
            if (_wasAudioPlayingBeforeReport) {
              _wasAudioPlayingBeforeReport = false;
              GlobalAudioController.instance.play();
            }
          } else {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait('Không tìm thấy lý do báo cáo bài học phù hợp. Vui lòng chọn lại.');
          }
        } else if (ReportCommunityDialog.activeSubmitReportHandler != null) {
          final res = await ReportCommunityDialog.activeSubmitReportHandler!(
            reasonIndex: index >= 1 ? index : null,
            reasonText: reasonText,
          );
          final status = res['status']?.toString();
          final reasonName = res['reason'] ?? 'đã chọn';
          if (status == 'success') {
            await HapticFeedback.mediumImpact();
            await SystemSettingsManager.instance.speakAndWait('Đã chọn lý do "$reasonName" và gửi báo cáo vi phạm cộng đồng thành công! Ban Quản Trị sẽ tiến hành kiểm duyệt.');
          } else {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait('Không tìm thấy lý do báo cáo cộng đồng phù hợp. Vui lòng chọn lại.');
          }
        } else if (AudioScreenWidget.activeSubmitActiveReportHandler != null) {
          final res = await AudioScreenWidget.activeSubmitActiveReportHandler!(
            reasonIndex: index >= 1 ? index : null,
            reasonText: reasonText,
          );
          final status = res['status']?.toString();
          final reasonName = res['reason'] ?? 'đã chọn';
          if (status == 'success') {
            await HapticFeedback.mediumImpact();
            await SystemSettingsManager.instance.speakAndWait('Đã chọn lý do "$reasonName" và gửi báo cáo vi phạm bình luận thành công!');
          } else if (status == 'already_reported') {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait('Bạn đã báo cáo bình luận này trước đó.');
          } else {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait('Không thể gửi báo cáo vi phạm. Vui lòng thử lại.');
          }
        } else {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng mở cửa sổ báo cáo để thực hiện chọn lý do.');
        }
        break;

      case 'switch_audio_tab':
      case 'switch_tab':
        final tabStr = params['tab']?.toString().toLowerCase().trim() ?? params['target']?.toString().toLowerCase().trim() ?? '';
        int tabIdx = 0;
        if (tabStr.contains('gợi ý') || tabStr.contains('liên quan') || tabStr.contains('related') || tabStr == '1') {
          tabIdx = 1;
        }
        if (AudioScreenWidget.activeSwitchTabHandler != null) {
          AudioScreenWidget.activeSwitchTabHandler!(tabIdx);
          await HapticFeedback.lightImpact();
          await SystemSettingsManager.instance.speakAndWait(
            tabIdx == 1 ? 'Đã chuyển sang tab Audio gợi ý liên quan.' : 'Đã chuyển sang tab Bình luận.',
          );
        } else {
          await SystemSettingsManager.instance.speakAndWait(
            tabIdx == 1 ? 'Đang chuyển sang tab Audio gợi ý.' : 'Đang chuyển sang tab Bình luận.',
          );
        }
        break;

      case 'read_related_audios':
      case 'get_related_audios':
        final related = AudioScreenWidget.activeGetRelatedAudiosHandler?.call();
        if (related == null || related.isEmpty) {
          await SystemSettingsManager.instance.speakAndWait('Chưa có danh sách audio gợi ý cho bài học này.');
        } else {
          final countStr = params['count']?.toString();
          int limit = related.length;
          if (countStr != null && int.tryParse(countStr) != null) {
            limit = math.min(int.parse(countStr), related.length);
          } else {
            limit = math.min(3, related.length);
          }
          final sb = StringBuffer('Danh sách có ${related.length} audio gợi ý liên quan. Dưới đây là $limit bài đầu tiên: ');
          for (int i = 0; i < limit; i++) {
            final r = related[i];
            sb.write('Bài thứ ${i + 1}: ${r['title']} của tác giả ${r['creatorName']}. ');
          }
          await SystemSettingsManager.instance.speakAndWait(sb.toString());
        }
        break;

      case 'read_history_by_date':
      case 'read_history':
      case 'get_history':
        await HapticFeedback.mediumImpact();

        final historyMap = AppContextCollector.instance.collectPayload()['historyGrouped'];
        final recentHistory = AppContextCollector.instance.recentHistoryList;
        final dateQuery = params['date_query']?.toString().toLowerCase().trim() ?? '';

        final now = DateTime.now();
        DateTime? targetDate;
        String dateLabel = '';

        if (dateQuery.contains('hom nay') || dateQuery == 'hôm nay') {
          targetDate = now;
          dateLabel = 'Hôm nay';
        } else if (dateQuery.contains('hom qua') || dateQuery == 'hôm qua') {
          targetDate = now.subtract(const Duration(days: 1));
          dateLabel = 'Hôm qua';
        } else if (dateQuery.isNotEmpty) {
          final regex = RegExp(r'(\d{1,2})\s*(?:thang|\/|\-)\s*(\d{1,2})(?:\s*(?:nam|\/|\-)\s*(\d{2,4}))?');
          final m = regex.firstMatch(dateQuery);
          if (m != null) {
            final day = int.tryParse(m.group(1) ?? '');
            final month = int.tryParse(m.group(2) ?? '');
            final yearStr = m.group(3);
            int year = now.year;
            if (yearStr != null && yearStr.isNotEmpty) {
              final parsedYr = int.tryParse(yearStr);
              if (parsedYr != null) {
                year = parsedYr < 100 ? 2000 + parsedYr : parsedYr;
              }
            }
            if (day != null && month != null && month >= 1 && month <= 12 && day >= 1 && day <= 31) {
              targetDate = DateTime(year, month, day);
              dateLabel = 'Ngày $day tháng $month';
            }
          } else {
            final singleDayMatch = RegExp(r'(\d{1,2})').firstMatch(dateQuery);
            if (singleDayMatch != null) {
              final day = int.tryParse(singleDayMatch.group(1) ?? '');
              if (day != null && day >= 1 && day <= 31) {
                targetDate = DateTime(now.year, now.month, day);
                dateLabel = 'Ngày $day tháng ${now.month}';
              }
            }
          }
        }

        // 1. Kiểm tra mốc ngày với cache historyMap
        List<dynamic>? matchedLocalList;
        if (targetDate != null && historyMap is Map && historyMap.isNotEmpty) {
          final isTodayTarget = targetDate.year == now.year && targetDate.month == now.month && targetDate.day == now.day;
          final yesterday = now.subtract(const Duration(days: 1));
          final isYesterdayTarget = targetDate.year == yesterday.year && targetDate.month == yesterday.month && targetDate.day == yesterday.day;

          if (isTodayTarget && historyMap['Hôm nay'] is List) {
            matchedLocalList = historyMap['Hôm nay'];
          } else if (isYesterdayTarget && historyMap['Hôm qua'] is List) {
            matchedLocalList = historyMap['Hôm qua'];
          } else {
            final tDay = targetDate.day.toString().padLeft(2, '0');
            final tMonth = targetDate.month.toString().padLeft(2, '0');
            for (final entry in historyMap.entries) {
              final key = entry.key.toString().toLowerCase();
              if (key.contains('$tDay/$tMonth') || key.contains('${targetDate.day}/${targetDate.month}')) {
                if (entry.value is List) {
                  matchedLocalList = entry.value;
                  break;
                }
              }
            }
          }
        }

        if (matchedLocalList != null && matchedLocalList.isNotEmpty) {
          final seenTitles = <String>{};
          final uniqueList = <dynamic>[];
          for (final item in matchedLocalList) {
            final t = (item['title'] ?? item['name'] ?? '').toString().trim();
            if (t.isNotEmpty && !seenTitles.contains(t.toLowerCase())) {
              seenTitles.add(t.toLowerCase());
              uniqueList.add(item);
            }
          }

          if (uniqueList.isNotEmpty) {
            final sb = StringBuffer('$dateLabel bạn đã nghe ${uniqueList.length} bài khác nhau gồm: ');
            final countToRead = math.min(uniqueList.length, 5);
            for (int i = 0; i < countToRead; i++) {
              final item = uniqueList[i];
              final t = (item['title'] ?? item['name'] ?? '').toString();
              final c = item['channelName'] ?? item['creatorName'];
              if (c != null && c.toString().isNotEmpty && c.toString() != 'Kênh chưa rõ') {
                sb.write('Bài ${i + 1}: $t của ${c.toString()}. ');
              } else {
                sb.write('Bài ${i + 1}: $t. ');
              }
            }
            if (uniqueList.length > 5) {
              sb.write('và còn ${uniqueList.length - 5} bài khác trong lịch sử.');
            }
            await SystemSettingsManager.instance.speakAndWait(sb.toString());
            break;
          }
        }

        // 2. Nếu cache chưa có, truy vấn Supabase DB bao quát múi giờ local
        final userId = SupabaseService.currentUserId;
        if (userId != null && targetDate != null) {
          try {
            final startLocal = DateTime(targetDate.year, targetDate.month, targetDate.day, 0, 0, 0);
            final endLocal = DateTime(targetDate.year, targetDate.month, targetDate.day, 23, 59, 59);

            final startUtc = startLocal.toUtc().toIso8601String();
            final endUtc = endLocal.add(const Duration(hours: 12)).toUtc().toIso8601String();

            final res = await SupabaseService.client
                .from('listening_history')
                .select('listened_at, lessons(id, title, profiles!lessons_creator_id_fkey(full_name))')
                .eq('user_id', userId)
                .gte('listened_at', startUtc)
                .lte('listened_at', endUtc)
                .order('listened_at', ascending: false)
                .limit(50);

            final rawList = List<Map<String, dynamic>>.from(res as List);
            final seenIds = <String>{};
            final uniqueList = <Map<String, dynamic>>[];

            for (final row in rawList) {
              final listenedAtStr = row['listened_at']?.toString();
              if (listenedAtStr != null) {
                final listenedAt = DateTime.tryParse(listenedAtStr)?.toLocal();
                if (listenedAt != null &&
                    listenedAt.year == targetDate.year &&
                    listenedAt.month == targetDate.month &&
                    listenedAt.day == targetDate.day) {
                  final l = row['lessons'];
                  final id = l is Map ? (l['id']?.toString() ?? l['title']?.toString()) : null;
                  if (id != null && id.isNotEmpty) {
                    if (!seenIds.contains(id.toLowerCase())) {
                      seenIds.add(id.toLowerCase());
                      uniqueList.add(row);
                    }
                  } else {
                    uniqueList.add(row);
                  }
                }
              }
            }

            if (uniqueList.isNotEmpty) {
              final sb = StringBuffer('$dateLabel bạn đã nghe ${uniqueList.length} bài gồm: ');
              final countToRead = math.min(uniqueList.length, 5);
              for (int i = 0; i < countToRead; i++) {
                final l = uniqueList[i]['lessons'];
                if (l is Map) {
                  final title = (l['title'] ?? '').toString();
                  final creator = l['profiles'] is Map ? l['profiles']['full_name'] : null;
                  if (creator != null && creator.toString().isNotEmpty) {
                    sb.write('Bài ${i + 1}: $title của $creator. ');
                  } else {
                    sb.write('Bài ${i + 1}: $title. ');
                  }
                }
              }
              if (uniqueList.length > 5) {
                sb.write('và còn ${uniqueList.length - 5} bài khác.');
              }
              await SystemSettingsManager.instance.speakAndWait(sb.toString());
              break;
            } else {
              await SystemSettingsManager.instance.speakAndWait('$dateLabel bạn không nghe bài học nào.');
              break;
            }
          } catch (e) {
            debugPrint('Error reading history DB by date: $e');
          }
        }

        if (result.speechResponse.isNotEmpty) {
          await SystemSettingsManager.instance.speakAndWait(result.speechResponse);
          break;
        }

        if (targetDate == null && recentHistory.isNotEmpty) {
          final limit = math.min(10, recentHistory.length);
          final sb = StringBuffer('Lịch sử nghe gần đây của bạn gồm $limit bài: ');
          for (int i = 0; i < limit; i++) {
            final t = (recentHistory[i]['title'] ?? recentHistory[i]['name'] ?? '').toString();
            final c = recentHistory[i]['creatorName']?.toString();
            if (c != null && c.isNotEmpty && c != 'Kênh chưa rõ') {
              sb.write('Bài ${i + 1}: $t của $c. ');
            } else {
              sb.write('Bài ${i + 1}: $t. ');
            }
          }
          await SystemSettingsManager.instance.speakAndWait(sb.toString());
          break;
        }

        await SystemSettingsManager.instance.speakAndWait(
          targetDate != null ? '$dateLabel bạn không nghe bài học nào.' : 'Lịch sử nghe hiện tại chưa có dữ liệu.',
        );
        break;

      case 'read_history_item_info':
      case 'read_item_info':
      case 'get_lesson_info':
        await HapticFeedback.mediumImpact();

        final recentHistory = AppContextCollector.instance.recentHistoryList;
        final indexVal = params['index'];
        int? idx;
        if (indexVal is num) {
          idx = indexVal.toInt();
        } else if (indexVal != null && indexVal.toString().isNotEmpty) {
          idx = int.tryParse(indexVal.toString());
        }

        final lessonName = (params['lesson_name'] ?? params['title'] ?? '').toString().toLowerCase().trim();

        Map<String, dynamic>? foundItem;

        if (idx != null && idx >= 0 && idx < recentHistory.length) {
          foundItem = recentHistory[idx];
        } else if (lessonName.isNotEmpty) {
          for (final item in recentHistory) {
            final t = (item['title'] ?? item['name'] ?? '').toString().toLowerCase();
            if (t.contains(lessonName)) {
              foundItem = item;
              break;
            }
          }
        } else if (recentHistory.isNotEmpty) {
          foundItem = recentHistory[0];
        }

        if (foundItem != null) {
          final title = (foundItem['title'] ?? foundItem['name'] ?? 'Bài audio').toString();
          final creator = (foundItem['creatorName'] ?? 'Kênh chưa rõ').toString();
          final durSecs = (foundItem['durationSeconds'] as num?)?.toInt() ?? (foundItem['lastPositionSeconds'] as num?)?.toInt() ?? 0;

          final mins = durSecs ~/ 60;
          final secs = durSecs % 60;
          String durText = '';
          if (mins > 0 && secs > 0) {
            durText = '$mins phút $secs giây';
          } else if (mins > 0) {
            durText = '$mins phút';
          } else {
            durText = '$secs giây';
          }

          await SystemSettingsManager.instance.speakAndWait(
            'Thông tin bài học: $title của tác giả $creator. Thời lượng $durText.',
          );
          break;
        }

        final userId = SupabaseService.currentUserId;
        if (userId != null) {
          try {
            final res = await SupabaseService.client
                .from('listening_history')
                .select('last_position_seconds, lessons(id, title, description, duration_seconds, profiles!lessons_creator_id_fkey(full_name))')
                .eq('user_id', userId)
                .order('listened_at', ascending: false)
                .limit(10);

            final list = List<Map<String, dynamic>>.from(res as List);
            if (list.isNotEmpty) {
              Map<String, dynamic>? dbMatch;
              if (idx != null && idx >= 0 && idx < list.length) {
                dbMatch = list[idx];
              } else if (lessonName.isNotEmpty) {
                for (final item in list) {
                  final l = item['lessons'];
                  if (l is Map) {
                    final t = (l['title'] ?? '').toString().toLowerCase();
                    if (t.contains(lessonName)) {
                      dbMatch = item;
                      break;
                    }
                  }
                }
              } else {
                dbMatch = list[0];
              }

              if (dbMatch != null && dbMatch['lessons'] is Map) {
                final lesson = dbMatch['lessons'] as Map;
                final title = (lesson['title'] ?? 'Bài audio').toString();
                final creator = (lesson['profiles'] is Map ? lesson['profiles']['full_name'] : 'Kênh chưa rõ') ?? 'Kênh chưa rõ';
                final durSecs = (lesson['duration_seconds'] as num?)?.toInt() ?? (dbMatch['last_position_seconds'] as num?)?.toInt() ?? 0;
                final mins = durSecs ~/ 60;
                final secs = durSecs % 60;
                String durText = '';
                if (mins > 0 && secs > 0) {
                  durText = '$mins phút $secs giây';
                } else if (mins > 0) {
                  durText = '$mins phút';
                } else {
                  durText = '$secs giây';
                }

                await SystemSettingsManager.instance.speakAndWait(
                  'Thông tin bài học: $title của tác giả $creator. Thời lượng $durText.',
                );
                break;
              }
            }
          } catch (e) {
            debugPrint('Error reading history item info DB: $e');
          }
        }

        await HapticFeedback.vibrate();
        await SystemSettingsManager.instance.speakAndWait('Không tìm thấy thông tin bài học chỉ định trong lịch sử nghe.');
        break;

      case 'play_lesson':
      case 'play_audio':
      case 'play_history_index':
      case 'play_history_item':
        final indexVal = params['index'];
        int? idx;
        if (indexVal is num) {
          idx = indexVal.toInt();
        } else if (indexVal != null && indexVal.toString().isNotEmpty) {
          idx = int.tryParse(indexVal.toString());
        }

        final lessonName = (params['lesson_name'] ?? params['title'] ?? params['name'] ?? '').toString().trim();
        final normSearch = _normalizeText(lessonName);

        String? targetLessonId;
        String? targetTitle;

        // ─── TRƯỜNG HỢP 1: NGƯỜI DÙNG CHỈ ĐỊNH TÊN BÀI HỌC CỤ THỂ ───
        if (normSearch.isNotEmpty) {
          // 1. Tìm trong visibleAudioItems (danh sách bài học đang hiển thị trên màn hình hiện tại)
          final visibleItems = AppContextCollector.instance.visibleAudioItems;
          for (final item in visibleItems) {
            final t = (item['title'] ?? item['name'] ?? '').toString();
            final normTitle = _normalizeText(t);
            if (normTitle == normSearch || normTitle.contains(normSearch) || normSearch.contains(normTitle)) {
              targetLessonId = item['id']?.toString();
              targetTitle = t;
              break;
            }
          }

          // 2. Tìm trực tiếp trong CSDL Supabase (bảng lessons)
          if (targetLessonId == null) {
            try {
              final lessonRes = await SupabaseService.client
                  .from('lessons')
                  .select('id, title')
                  .eq('is_approved', true)
                  .eq('is_hidden', false)
                  .ilike('title', '%$lessonName%')
                  .limit(1)
                  .maybeSingle();

              if (lessonRes != null) {
                targetLessonId = lessonRes['id']?.toString();
                targetTitle = lessonRes['title']?.toString() ?? lessonName;
              }
            } catch (e) {
              debugPrint('Error searching lessons table in Supabase: $e');
            }
          }

          // 3. Tìm trong activePlaylistItems (nếu đang ở màn hình playlist)
          if (targetLessonId == null) {
            final activePlaylistItems = AppContextCollector.instance.activePlaylistItems;
            for (final item in activePlaylistItems) {
              final t = (item['title'] ?? item['name'] ?? '').toString();
              final normTitle = _normalizeText(t);
              if (normTitle.contains(normSearch) || normSearch.contains(normTitle)) {
                targetLessonId = item['id']?.toString();
                targetTitle = t;
                break;
              }
            }
          }

          // 4. Tìm trong recentHistoryList (Lịch sử nghe gần đây)
          if (targetLessonId == null) {
            final recentHistory = AppContextCollector.instance.recentHistoryList;
            for (final item in recentHistory) {
              final t = (item['title'] ?? item['name'] ?? '').toString();
              final normTitle = _normalizeText(t);
              if (normTitle.contains(normSearch) || normSearch.contains(normTitle)) {
                targetLessonId = item['id']?.toString();
                targetTitle = t;
                break;
              }
            }
          }

          // 5. Tìm trong database listening_history
          final userId = SupabaseService.currentUserId;
          if (targetLessonId == null && userId != null) {
            try {
              final res = await SupabaseService.client
                .from('listening_history')
                .select('lesson_id, lessons(id, title)')
                .eq('user_id', userId)
                .order('listened_at', ascending: false)
                .limit(20);

              final list = List<Map<String, dynamic>>.from(res as List);
              for (final item in list) {
                final l = item['lessons'];
                if (l is Map) {
                  final t = (l['title'] ?? '').toString();
                  final normTitle = _normalizeText(t);
                  if (normTitle.contains(normSearch) || normSearch.contains(normTitle)) {
                    targetLessonId = item['lesson_id']?.toString() ?? l['id']?.toString();
                    targetTitle = t;
                    break;
                  }
                }
              }
            } catch (e) {
              debugPrint('Error searching listening_history: $e');
            }
          }
        }
        // ─── TRƯỜNG HỢP 2: NGƯỜI DÙNG CHỈ ĐỊNH SỐ THỨ TỰ (ví dụ: "mở bài số 1") ───
        else if (idx != null && idx >= 0) {
          final visibleItems = AppContextCollector.instance.visibleAudioItems;
          if (idx < visibleItems.length) {
            targetLessonId = visibleItems[idx]['id']?.toString();
            targetTitle = visibleItems[idx]['title']?.toString();
          } else {
            final activePlaylistItems = AppContextCollector.instance.activePlaylistItems;
            if (idx < activePlaylistItems.length) {
              targetLessonId = activePlaylistItems[idx]['id']?.toString();
              targetTitle = activePlaylistItems[idx]['title']?.toString();
            } else {
              final recentHistory = AppContextCollector.instance.recentHistoryList;
              if (idx < recentHistory.length) {
                targetLessonId = recentHistory[idx]['id']?.toString();
                targetTitle = recentHistory[idx]['title']?.toString();
              }
            }
          }
        }
        // ─── TRƯỜNG HỢP 3: PHÁT TIẾP / PHÁT AUDIO GẦN NHẤT ───
        else {
          final recentHistory = AppContextCollector.instance.recentHistoryList;
          if (recentHistory.isNotEmpty) {
            targetLessonId = recentHistory.first['id']?.toString();
            targetTitle = recentHistory.first['title']?.toString();
          } else {
            final userId = SupabaseService.currentUserId;
            if (userId != null) {
              try {
                final res = await SupabaseService.client
                    .from('listening_history')
                    .select('lesson_id, lessons(id, title)')
                    .eq('user_id', userId)
                    .order('listened_at', ascending: false)
                    .limit(1)
                    .maybeSingle();
                if (res != null) {
                  targetLessonId = res['lesson_id']?.toString();
                  targetTitle = (res['lessons'] is Map ? res['lessons']['title'] : null)?.toString();
                }
              } catch (e) {
                debugPrint('Error fetching latest history item: $e');
              }
            }
          }
        }

        if (targetLessonId != null && targetLessonId.isNotEmpty) {
          final finalTitle = (targetTitle != null && targetTitle.isNotEmpty) ? targetTitle : (lessonName.isNotEmpty ? lessonName : 'Bài học');
          await HapticFeedback.mediumImpact();
          await SystemSettingsManager.instance.speakAndWait('Đang mở phát bài học $finalTitle.');
          final navState = AppNavigator.navigatorKey.currentState;
          if (navState != null) {
            navState.push(
              MaterialPageRoute<void>(
                builder: (_) => AudioScreenWidget(lessonId: targetLessonId!),
              ),
            );
          }
          break;
        }

        await HapticFeedback.vibrate();
        await SystemSettingsManager.instance.speakAndWait(
          lessonName.isNotEmpty
              ? 'Không tìm thấy audio $lessonName để phát.'
              : 'Không tìm thấy audio để phát.',
        );
        break;

      case 'submit_comment':
      case 'send_comment':
      case 'post_comment':
        final content = params['content']?.toString().trim() ?? params['comment']?.toString().trim() ?? '';
        if (AudioScreenWidget.activeSubmitCommentHandler != null) {
          final status = await AudioScreenWidget.activeSubmitCommentHandler!(content.isNotEmpty ? content : null);
          if (status == 'success') {
            await HapticFeedback.mediumImpact();
            await SystemSettingsManager.instance.speakAndWait('Đã đăng bình luận của bạn thành công!');
          } else if (status == 'empty') {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait('Bạn chưa nhập nội dung bình luận trong ô soạn thảo.');
          } else if (status == 'banned_user') {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait('Tài khoản của bạn đã bị tạm khóa chức năng bình luận.');
          } else if (status.startsWith('banned_word:')) {
            await HapticFeedback.vibrate();
            final word = status.split(':').last;
            await SystemSettingsManager.instance.speakAndWait('Bình luận chứa từ ngữ không phù hợp ("$word"). Vui lòng chỉnh sửa lại.');
          } else {
            await HapticFeedback.vibrate();
            await SystemSettingsManager.instance.speakAndWait('Không thể đăng bình luận. Vui lòng thử lại sau.');
          }
        } else {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng mở giao diện bài học audio để gửi bình luận.');
        }
        break;

      case 'adjust_setting':
      case 'toggle_setting':
      case 'set_setting':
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

      case 'read_account_info':
      case 'get_account_info':
      case 'read_profile':
        final currentUser = SupabaseService.currentUser;
        final profileName = AppContextCollector.instance.userProfileName ?? currentUser?.userMetadata?['full_name'] ?? currentUser?.email?.split('@')[0] ?? 'Người dùng';
        final email = currentUser?.email ?? '';

        await HapticFeedback.mediumImpact();
        if (email.isNotEmpty) {
          await SystemSettingsManager.instance.speakAndWait(
            'Thông tin tài khoản của bạn: Tên hiển thị là $profileName, địa chỉ email là $email.',
          );
        } else {
          await SystemSettingsManager.instance.speakAndWait(
            'Tên tài khoản của bạn là $profileName.',
          );
        }
        break;

      case 'rename_account':
      case 'change_name':
        final newName = params['name']?.toString().trim() ?? params['new_name']?.toString().trim() ?? '';
        if (newName.isEmpty) {
          await HapticFeedback.vibrate();
          await SystemSettingsManager.instance.speakAndWait('Vui lòng đọc rõ tên mới bạn muốn đổi.');
          return;
        }
        final userId = SupabaseService.currentUserId;
        if (userId == null) {
          await HapticFeedback.vibrate();
          await SystemSettingsManager.instance.speakAndWait('Vui lòng đăng nhập để thực hiện đổi tên.');
          return;
        }
        try {
          await SupabaseService.client.from('profiles').update({'full_name': newName}).eq('id', userId);
          SettingsTab.activeRenameHandler?.call(newName);
          AppContextCollector.instance.setUserProfileName(newName);
          await HapticFeedback.mediumImpact();
          await SystemSettingsManager.instance.speakAndWait('Đã đổi tên tài khoản thành "$newName" thành công.');
        } catch (e) {
          await HapticFeedback.vibrate();
          await SystemSettingsManager.instance.speakAndWait('Không thể đổi tên tài khoản: $e');
        }
        break;

      case 'report_community':
      case 'report_group':
        await HapticFeedback.mediumImpact();
        if (CommunityDetailScreen.activeReportCommunityHandler == null) {
          await HapticFeedback.vibrate();
          await SystemSettingsManager.instance.speakAndWait('Vui lòng mở giao diện xem chi tiết cộng đồng để gửi báo cáo vi phạm.');
          break;
        }

        final reasonIdx = params['index'] is int ? params['index'] as int : int.tryParse(params['index']?.toString() ?? params['reason_index']?.toString() ?? '-1') ?? -1;
        final reasonTxt = params['reason']?.toString().trim() ?? params['content']?.toString().trim();

        if (ReportCommunityDialog.activeSubmitReportHandler != null) {
          if ((reasonIdx >= 1) || (reasonTxt != null && reasonTxt.isNotEmpty)) {
            final res = await ReportCommunityDialog.activeSubmitReportHandler!(reasonIndex: reasonIdx >= 1 ? reasonIdx : null, reasonText: reasonTxt);
            if (res['status'] == 'success') {
              await SystemSettingsManager.instance.speakAndWait('Đã chọn lý do "${res['reason']}" và gửi báo cáo vi phạm cộng đồng thành công! Ban Quản Trị sẽ tiến hành kiểm duyệt.');
            } else {
              await SystemSettingsManager.instance.speakAndWait('Không tìm thấy lý do phù hợp. Vui lòng chọn lại.');
            }
          } else {
            final reasons = ReportCommunityDialog.activeGetReasonsHandler?.call() ?? [];
            final sb = StringBuffer('Cửa sổ báo cáo cộng đồng đang mở gồm ${reasons.length} lý do: ');
            for (int i = 0; i < reasons.length; i++) {
              sb.write('${i + 1}: ${reasons[i]}. ');
            }
            sb.write('Bạn chọn lý do thứ mấy?');
            await SystemSettingsManager.instance.speakAndWait(sb.toString());
          }
          break;
        }

        final futureRes = CommunityDetailScreen.activeReportCommunityHandler!();

        await Future.delayed(const Duration(milliseconds: 350));
        if ((reasonIdx >= 1) || (reasonTxt != null && reasonTxt.isNotEmpty)) {
          if (ReportCommunityDialog.activeSubmitReportHandler != null) {
            final res = await ReportCommunityDialog.activeSubmitReportHandler!(reasonIndex: reasonIdx >= 1 ? reasonIdx : null, reasonText: reasonTxt);
            if (res['status'] == 'success') {
              await SystemSettingsManager.instance.speakAndWait('Đã chọn lý do "${res['reason']}" và gửi báo cáo vi phạm cộng đồng thành công!');
              break;
            }
          }
        }

        final reasons = ReportCommunityDialog.activeGetReasonsHandler?.call() ?? [];
        if (reasons.isNotEmpty) {
          final sb = StringBuffer('Đã mở cửa sổ báo cáo vi phạm cộng đồng. Gồm ${reasons.length} lý do: ');
          for (int i = 0; i < reasons.length; i++) {
            sb.write('${i + 1}: ${reasons[i]}. ');
          }
          sb.write('Vui lòng đọc số thứ tự hoặc lý do bạn chọn để gửi báo cáo.');
          await SystemSettingsManager.instance.speakAndWait(sb.toString());
        } else {
          final res = await futureRes;
          final status = res['status']?.toString();
          if (status == 'already_reported') {
            await SystemSettingsManager.instance.speakAndWait('Bạn đã gửi báo cáo vi phạm cho cộng đồng này trước đó rồi.');
          } else if (status == 'self_report') {
            await SystemSettingsManager.instance.speakAndWait('Bạn không thể tự báo cáo cộng đồng do chính mình tạo ra.');
          } else if (status == 'unauthenticated') {
            await SystemSettingsManager.instance.speakAndWait('Vui lòng đăng nhập để gửi báo cáo vi phạm cộng đồng.');
          }
        }
        break;

      case 'check_in_community':
      case 'daily_check_in':
      case 'check_in':
      case 'diem_danh':
      case 'diemdanh':
        // 1. Ưu tiên màn hình chi tiết cộng đồng hiện tại
        if (CommunityDetailScreen.activeCheckInHandler != null) {
          await CommunityDetailScreen.activeCheckInHandler!();
          break;
        }

        // 2. Ưu tiên tab cộng đồng
        if (CommunityTab.activeCheckInHandler != null) {
          await CommunityTab.activeCheckInHandler!();
          break;
        }

        // 3. Fallback xử lý trực tiếp trên cộng đồng đã tham gia
        final userIdCheckIn = SupabaseService.currentUserId;
        if (userIdCheckIn == null) {
          await HapticFeedback.vibrate();
          await SystemSettingsManager.instance.speakAndWait('Vui lòng đăng nhập để thực hiện điểm danh.');
          return;
        }

        final joinedList = await CommunityService.instance.getJoinedCommunitiesWithStatus();
        if (joinedList.isEmpty) {
          await HapticFeedback.vibrate();
          await SystemSettingsManager.instance.speakAndWait(
            'Bạn chưa gia nhập cộng đồng nào. Hãy gia nhập một cộng đồng để bắt đầu điểm danh nhận thưởng nhé.',
          );
          return;
        }

        final activeJoinedList = joinedList.where((j) => !j.community.isFrozen).toList();
        if (activeJoinedList.isEmpty) {
          await HapticFeedback.vibrate();
          await SystemSettingsManager.instance.speakAndWait(
            'Tất cả cộng đồng bạn tham gia hiện đang bị tạm khóa nên không thể điểm danh.',
          );
          return;
        }

        final uncheckedList = activeJoinedList.where((j) => !j.memberStatus.hasCheckedInToday).toList();
        if (uncheckedList.isEmpty) {
          await HapticFeedback.vibrate();
          await SystemSettingsManager.instance.speakAndWait('Bạn đã điểm danh hôm nay rồi.');
          return;
        }

        int totalXpEarned = 0;
        int successCount = 0;
        bool hasStreakBonus = false;
        String lastMessage = '';

        for (final item in uncheckedList) {
          final res = await CommunityService.instance.checkIn(item.community.id);
          if (res.success) {
            successCount++;
            totalXpEarned += res.xpEarned;
            if (res.isStreakBonus) hasStreakBonus = true;
            lastMessage = res.message ?? '';
          }
        }

        if (successCount > 0) {
          await HapticFeedback.heavyImpact();
          final msg = successCount == 1 && lastMessage.isNotEmpty
              ? lastMessage
              : (hasStreakBonus
                  ? 'Điểm danh thành công $successCount cộng đồng! Nhận x2 thưởng: +$totalXpEarned XP!'
                  : 'Điểm danh thành công $successCount cộng đồng! Nhận +$totalXpEarned XP!');
          await SystemSettingsManager.instance.speakAndWait(msg);
        } else {
          await HapticFeedback.vibrate();
          await SystemSettingsManager.instance.speakAndWait('Không thể điểm danh do các cộng đồng đang bị tạm khóa.');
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
            await CommunityTab.activeReloadDataHandler?.call();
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

        if (CommunityTab.activeLeaveCommunityHandler != null) {
          final targetQuery = commNameLeave.isNotEmpty ? commNameLeave : indexLeave.toString();
          final res = await CommunityTab.activeLeaveCommunityHandler!(targetQuery);
          if (res['success'] == true) {
            await HapticFeedback.mediumImpact();
            await SystemSettingsManager.instance.speakAndWait(
              res['message']?.toString() ?? 'Đã rời khỏi cộng đồng ${commNameLeave.isNotEmpty ? commNameLeave : ""}.',
            );
            break;
          }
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
            await CommunityTab.activeReloadDataHandler?.call();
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

      case 'read_discovery_communities':
      case 'read_discovery':
        await HapticFeedback.mediumImpact();
        final list = CommunityTab.activeGetDiscoveryCommunitiesHandler?.call();
        if (list == null || list.isEmpty) {
          await SystemSettingsManager.instance.speakAndWait('Phần khám phá hiện chưa có cộng đồng nào.');
          break;
        }
        final count = math.min(5, list.length);
        final sb = StringBuffer('Phần khám phá đang hiển thị ${list.length} cộng đồng. Dưới đây là $count cộng đồng đầu tiên: ');
        for (int i = 0; i < count; i++) {
          final c = list[i];
          final tierStr = c.tier.isNotEmpty ? 'Hạng ${c.tier}, ' : '';
          sb.write('Cộng đồng ${i + 1}: ${c.name}, $tierStr${c.memberCount} thành viên. ');
        }
        await SystemSettingsManager.instance.speakAndWait(sb.toString());
        break;

      case 'read_community_leaderboard':
      case 'read_top_communities':
        await HapticFeedback.mediumImpact();
        final list = CommunityTab.activeGetTopLeaderboardHandler?.call();
        if (list == null || list.isEmpty) {
          await SystemSettingsManager.instance.speakAndWait('Bảng xếp hạng top cộng đồng hiện chưa có dữ liệu.');
          break;
        }
        final count = math.min(5, list.length);
        final sb = StringBuffer('Bảng xếp hạng top cộng đồng gồm ${list.length} nhóm. Dưới đây là top $count dẫn đầu: ');
        for (int i = 0; i < count; i++) {
          final c = list[i];
          sb.write('Vị trí ${i + 1}: ${c.name} với ${c.memberCount} thành viên. ');
        }
        await SystemSettingsManager.instance.speakAndWait(sb.toString());
        break;

      case 'read_streak_leaderboard':
      case 'read_streak_leaders':
        await HapticFeedback.mediumImpact();
        final list = CommunityTab.activeGetStreakLeaderboardHandler?.call();
        if (list == null || list.isEmpty) {
          await SystemSettingsManager.instance.speakAndWait('Bảng xếp hạng chuỗi ngày điểm danh hiện chưa có dữ liệu.');
          break;
        }
        final count = math.min(5, list.length);
        final sb = StringBuffer('Bảng xếp hạng chiến thần điểm danh gồm top $count xuất sắc nhất: ');
        for (int i = 0; i < count; i++) {
          final leader = list[i];
          sb.write('Vị trí ${i + 1}: ${leader.fullName} với chuỗi ${leader.streakCount} ngày điểm danh liên tiếp. ');
        }
        await SystemSettingsManager.instance.speakAndWait(sb.toString());
        break;

      case 'read_joined_communities':
        await HapticFeedback.mediumImpact();
        final list = CommunityTab.activeGetJoinedCommunitiesHandler?.call();
        if (list == null || list.isEmpty) {
          await SystemSettingsManager.instance.speakAndWait('Bạn chưa gia nhập cộng đồng nào.');
          break;
        }
        final sb = StringBuffer('Bạn đã gia nhập ${list.length} cộng đồng gồm: ');
        for (int i = 0; i < list.length; i++) {
          final j = list[i];
          sb.write('Cộng đồng ${i + 1}: ${j.community.name}. ');
        }
        await SystemSettingsManager.instance.speakAndWait(sb.toString());
        break;

      case 'switch_community_tab':
        await HapticFeedback.mediumImpact();
        final indexVal = params['tab_index'] ?? params['index'];
        int idx = 0;
        if (indexVal is num) {
          idx = indexVal.toInt();
        } else if (indexVal != null) {
          idx = int.tryParse(indexVal.toString()) ?? 0;
        }
        if (CommunityDetailScreen.activeSwitchTabHandler != null) {
          CommunityDetailScreen.activeSwitchTabHandler!(idx);
          final label = idx == 1 ? 'Đua top hội viên' : 'Lộ trình & Chặng nhiệm vụ';
          await SystemSettingsManager.instance.speakAndWait('Đã chuyển sang tab $label.');
        } else {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng mở trang chi tiết cộng đồng để chuyển tab.');
        }
        break;

      case 'read_current_roadmap':
        await HapticFeedback.mediumImpact();
        if (CommunityDetailScreen.activeReadCurrentRoadmapHandler != null) {
          await CommunityDetailScreen.activeReadCurrentRoadmapHandler!();
        } else {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng mở chi tiết cộng đồng để xem lộ trình đang học.');
        }
        break;

      case 'read_current_mission':
        await HapticFeedback.mediumImpact();
        if (CommunityDetailScreen.activeReadCurrentMissionHandler != null) {
          await CommunityDetailScreen.activeReadCurrentMissionHandler!();
        } else {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng mở chi tiết cộng đồng để xem chặng bài học.');
        }
        break;

      case 'play_current_mission':
        await HapticFeedback.mediumImpact();
        if (CommunityDetailScreen.activePlayMissionHandler != null) {
          final res = await CommunityDetailScreen.activePlayMissionHandler!();
          if (res['success'] == true) {
            await SystemSettingsManager.instance.speakAndWait('Đang mở phát chặng bài học của bạn.');
          } else {
            await SystemSettingsManager.instance.speakAndWait(res['error']?.toString() ?? 'Không thể mở chặng bài học.');
          }
        } else {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng mở chi tiết cộng đồng để phát chặng bài học.');
        }
        break;

      case 'read_community_leaderboard_points':
      case 'read_points_leaderboard':
        await HapticFeedback.mediumImpact();
        if (CommunityDetailScreen.activeReadLeaderboardHandler != null) {
          await CommunityDetailScreen.activeReadLeaderboardHandler!('points');
        } else {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng mở chi tiết cộng đồng để xem bảng đóng góp XP.');
        }
        break;

      case 'read_community_leaderboard_streak':
      case 'read_streak_member_leaderboard':
        await HapticFeedback.mediumImpact();
        if (CommunityDetailScreen.activeReadLeaderboardHandler != null) {
          await CommunityDetailScreen.activeReadLeaderboardHandler!('streak');
        } else {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng mở chi tiết cộng đồng để xem chuỗi điểm danh.');
        }
        break;

      case 'check_in_current_community':
        await HapticFeedback.mediumImpact();
        if (CommunityDetailScreen.activeCheckInHandler != null) {
          final res = await CommunityDetailScreen.activeCheckInHandler!();
          if (res['success'] == true) {
            await SystemSettingsManager.instance.speakAndWait('Đã điểm danh thành công cho cộng đồng này.');
          } else {
            await SystemSettingsManager.instance.speakAndWait(res['error']?.toString() ?? 'Không thể điểm danh lúc này.');
          }
        } else if (CommunityTab.activeCheckInHandler != null) {
          await CommunityTab.activeCheckInHandler!();
        } else {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng mở cộng đồng để thực hiện điểm danh.');
        }
        break;

      case 'filter_community_tier':
        final tier = params['tier']?.toString().trim() ?? 'Tất cả';
        if (CommunityTab.activeFilterTierHandler != null) {
          CommunityTab.activeFilterTierHandler!(tier);
          await HapticFeedback.lightImpact();
          await SystemSettingsManager.instance.speakAndWait('Đã lọc danh sách cộng đồng theo hạng $tier.');
        } else {
          await SystemSettingsManager.instance.speakAndWait('Vui lòng mở tab Cộng đồng để lọc theo hạng.');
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

        final currentScreen = AppContextCollector.instance.currentScreen;
        final activePlaylistId = AppContextCollector.instance.activePlaylistId;
        final activePlaylistName = AppContextCollector.instance.activePlaylistName;

        // 1. Nếu đang mở màn hình chi tiết danh sách phát và yêu cầu xóa "này" / "hiện tại" / hoặc tên trùng khớp
        if (currentScreen == 'playlist_detail' && activePlaylistId != null) {
          final isThisPlaylist = playlistName.isEmpty ||
              playlistName == 'này' ||
              playlistName == 'này nè' ||
              playlistName == 'hiện tại' ||
              _normalizeText(playlistName).contains(_normalizeText(activePlaylistName ?? '')) ||
              _normalizeText(activePlaylistName ?? '').contains(_normalizeText(playlistName));

          if (isThisPlaylist) {
            targetId = activePlaylistId;
            targetTitle = activePlaylistName ?? playlistName;
          }
        }

        // 2. Tìm theo số thứ tự
        final visiblePlaylists = AppContextCollector.instance.visiblePlaylists;
        if (targetId == null && index >= 0) {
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

        // 3. Tìm theo tên
        if (targetId == null && playlistName.isNotEmpty) {
          final normalizedSearch = _normalizeText(playlistName);
          for (final pl in visiblePlaylists) {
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

            FavoriteTab.markDirty();

            final bool shouldPopDetail = (currentScreen == 'playlist_detail') || (activePlaylistId == targetId);

            await SystemSettingsManager.instance.speakAndWait('Đã xóa danh sách phát ${targetTitle ?? playlistName} thành công.');

            if (shouldPopDetail) {
              final navState = AppNavigator.navigatorKey.currentState;
              if (navState != null && navState.canPop()) {
                navState.pop();
              }
            }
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
            PlaylistDetailScreen.activeRemoveItemHandler?.call(targetLessonId);
            PlaylistDetailScreen.activeRefreshHandler?.call();
            FavoriteTab.markDirty();
            await SystemSettingsManager.instance.speakAndWait('Đã xóa bài ${targetLessonTitle ?? lessonName} khỏi danh sách phát$playlistLabel thành công.');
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
        } else if (int.tryParse(option) != null) {
          final n = int.parse(option);
          if (n >= 1 && n <= 6) {
            optionIdx = n - 1;
            option = String.fromCharCode(65 + optionIdx);
          }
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

        AppNavigator.switchTab(0);
        if (HomeTab.activeSelectTopicHandler != null) {
          HomeTab.activeSelectTopicHandler!(targetId, targetName);
          await SystemSettingsManager.instance.speakAndWait('Đã chuyển sang trang chủ và chọn chủ đề $displayName.');
        } else {
          await SystemSettingsManager.instance.speakAndWait('Đã chuyển sang trang chủ.');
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
          await SystemSettingsManager.instance.speakAndWait('Không tìm thấy audio để phát.');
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
        final currentScreen = AppContextCollector.instance.currentScreen;
        final isAlreadyInAudioScreen = currentScreen == 'audio_screen' ||
            currentScreen == 'audio_screen_comments' ||
            currentScreen == 'audio_screen_related';

        if (isAlreadyInAudioScreen) {
          // Thay thế màn hình Audio hiện tại để giải phóng hoàn toàn bộ nhớ và AudioPlayer cũ
          navState.pushReplacement(
            MaterialPageRoute(
              settings: const RouteSettings(name: 'audio_screen'),
              builder: (_) => AudioScreenWidget(
                lessonId: lessonId!,
                initialLesson: initialLesson,
              ),
            ),
          );
        } else {
          // Dọn dẹp stack về HomePage trước khi mở AudioScreen
          if (navState.canPop()) {
            navState.popUntil((route) => route.settings.name == AppRoutes.home || route.isFirst);
          }
          navState.push(
            MaterialPageRoute(
              settings: const RouteSettings(name: 'audio_screen'),
              builder: (_) => AudioScreenWidget(
                lessonId: lessonId!,
                initialLesson: initialLesson,
              ),
            ),
          );
        }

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
    String locationText = 'Bạn đang ở Trang chủ.';

    if (screen == 'home_topic_modal' || HomeTab.isTopicModalOpen) {
      locationText = 'Bạn đang ở bảng chọn chủ đề bài học.';
    } else if (screen == 'playlist_detail' || screen == 'playlist_detail_screen') {
      final plName = payload['activePlaylistName']?.toString() ?? 'danh sách phát';
      locationText = 'Bạn đang ở màn hình chi tiết danh sách phát $plName.';
    } else if (screen == 'favorite_tab' || screen == 'favorite') {
      locationText = 'Bạn đang ở trang Yêu thích.';
    } else if (screen == 'history_tab' || screen == 'history') {
      locationText = 'Bạn đang ở trang Lịch sử nghe bài.';
    } else if (screen == 'community_tab' || screen == 'community') {
      locationText = 'Bạn đang ở trang Cộng đồng.';
    } else if (screen == 'channel_tab' || screen == 'channel' || screen == 'channel_detail_screen' || screen == 'creator_channel') {
      final channelName = payload['channelName']?.toString() ?? 'tác giả';
      locationText = 'Bạn đang ở trang Kênh tác giả $channelName.';
    } else if (screen == 'settings_tab' || screen == 'settings') {
      locationText = 'Bạn đang ở trang Cài đặt.';
    } else if (screen == 'audio_screen' || screen == 'lesson_tab' || screen == '/lesson') {
      final active = payload['activePlayingLesson'];
      if (active is Map && active['title'] != null && active['title'].toString().isNotEmpty) {
        locationText = 'Bạn đang ở màn hình Đang phát audio bài giảng ${active['title']}.';
      } else {
        locationText = 'Bạn đang ở màn hình Đang phát audio bài giảng.';
      }
    } else if (screen == 'community_audio_screen' || screen == 'community_roadmap_lesson') {
      final active = payload['activePlayingLesson'];
      if (active is Map && active['title'] != null && active['title'].toString().isNotEmpty) {
        locationText = 'Bạn đang ở màn hình Đang phát audio chặng nhiệm vụ cộng đồng ${active['title']}.';
      } else {
        locationText = 'Bạn đang ở màn hình Đang phát audio chặng nhiệm vụ cộng đồng.';
      }
    } else if (screen == 'search_tab' || screen == 'search') {
      final query = payload['searchQuery']?.toString();
      if (query != null && query.isNotEmpty) {
        locationText = 'Bạn đang ở trang Kết quả tìm kiếm cho từ khóa "$query".';
      } else {
        locationText = 'Bạn đang ở trang Tìm kiếm bài học.';
      }
    }

    final scrollInfo = AppContextCollector.instance.getScrollPositionDescription();
    return '$locationText $scrollInfo';
  }

  /// Đọc chi tiết danh sách tất cả các bài học đang hiển thị trên màn hình
  String _readVisibleItemsDescription(Map<String, dynamic> payload, {String mode = 'default'}) {
    final titles = (payload['visibleAudioTitles'] as List?)
        ?.map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList() ?? [];

    if (titles.isEmpty) {
      return 'Hiện tại không có bài học nào đang hiển thị trên màn hình.';
    }

    final sb = StringBuffer();
    final total = titles.length;

    // 1. Chế độ đọc tiếp các bài còn lại (Remaining / Next items)
    if (mode == 'remaining') {
      final startIndex = AppContextCollector.instance.lastReadAudioIndex;
      if (startIndex >= total) {
        return 'Bạn đã nghe hết toàn bộ danh sách $total bài học rồi. Bạn có thể nói "mở bài số 1" đến "mở bài số $total" để phát bài.';
      }

      final remainingCount = total - startIndex;
      sb.write('Đọc tiếp $remainingCount bài học còn lại từ bài số ${startIndex + 1}: ');
      for (int i = startIndex; i < total; i++) {
        sb.write('Bài số ${i + 1}: ${titles[i]}. ');
      }
      AppContextCollector.instance.lastReadAudioIndex = total;
      return sb.toString();
    }

    // 2. Chế độ đọc toàn bộ (All items)
    if (mode == 'all') {
      sb.write('Danh sách có tất cả $total bài học trên màn hình. ');
      for (int i = 0; i < total; i++) {
        sb.write('Bài số ${i + 1}: ${titles[i]}. ');
      }
      AppContextCollector.instance.lastReadAudioIndex = total;
      return sb.toString();
    }

    // 3. Chế độ mặc định (Default Mode)
    sb.write('Hiện có tất cả $total bài học trên màn hình. ');
    if (total <= 8) {
      for (int i = 0; i < total; i++) {
        sb.write('Bài số ${i + 1}: ${titles[i]}. ');
      }
      AppContextCollector.instance.lastReadAudioIndex = total;
    } else {
      for (int i = 0; i < 6; i++) {
        sb.write('Bài số ${i + 1}: ${titles[i]}. ');
      }
      final remaining = total - 6;
      AppContextCollector.instance.lastReadAudioIndex = 6;
      sb.write('Và còn $remaining bài học khác bên dưới. Bạn có thể nói "đọc tiếp" để nghe các bài còn lại, hoặc nói "mở bài số 1" đến "mở bài số $total" để nghe.');
    }
    return sb.toString();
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
      return 'Bảng chọn chủ đề đang hiển thị tổng cộng ${names.length + 1} lựa chọn gồm: Đề xuất dành cho bạn, ${names.join(", ")}.';
    }

    if (screen == 'playlist_detail' || screen == 'playlist_detail_screen') {
      final plName = payload['activePlaylistName']?.toString() ?? 'danh sách phát';
      final items = payload['activePlaylistItems'] as List?;
      sb.write('Màn hình chi tiết danh sách phát $plName. ');
      if (items != null && items.isNotEmpty) {
        final titles = items.map((i) => (i['title'] ?? i['lesson_title'] ?? i['name'] ?? '').toString()).where((t) => t.isNotEmpty).toList();
        if (titles.length <= 6) {
          sb.write('Đang hiển thị tất cả ${items.length} bài học gồm: ${titles.join(", ")}.');
        } else {
          sb.write('Đang hiển thị ${items.length} bài học. 6 bài đầu gồm: ${titles.take(6).join(", ")}, và còn ${titles.length - 6} bài học khác bên dưới.');
        }
      } else {
        sb.write('Danh sách phát này hiện chưa có bài học nào.');
      }
      return sb.toString();
    }

    if (screen == 'favorite_tab' || screen == 'favorite' || screen == 'playlist_tab') {
      sb.write('Giao diện Yêu thích và Danh sách phát. ');
      final customPlaylists = (payload['visiblePlaylists'] as List?)
          ?.where((p) => p['isDefaultFavorite'] != true && (p['name'] ?? '').toString().toLowerCase() != 'bài học yêu thích')
          .map((p) => (p['name'] ?? '').toString())
          .where((n) => n.isNotEmpty)
          .toList() ?? [];

      if (customPlaylists.isNotEmpty) {
        sb.write('Hiện đang hiển thị danh sách phát Yêu thích mặc định và ${customPlaylists.length} danh sách phát riêng gồm: ${customPlaylists.join(", ")}.');
      } else {
        sb.write('Hiện đang hiển thị danh sách phát Yêu thích mặc định. Bạn có thể ra lệnh "tạo danh sách phát mới [tên]" để tạo thêm.');
      }
      return sb.toString();
    }

    if (screen == 'history_tab' || screen == 'history') {
      sb.write('Giao diện Lịch sử nghe bài.');
      final history = payload['recentHistory'] as List?;
      if (history != null && history.isNotEmpty) {
        final titles = history.map((h) => (h['title'] ?? '').toString()).where((t) => t.isNotEmpty).toList();
        if (titles.length <= 6) {
          sb.write(' Hiện đang hiển thị tất cả ${history.length} bài đã nghe gồm: ${titles.join(", ")}.');
        } else {
          sb.write(' Hiện đang hiển thị ${history.length} bài đã nghe. Bài mới nhất là "${titles.first}". 5 bài tiếp theo gồm: ${titles.skip(1).take(5).join(", ")}, và còn ${titles.length - 6} bài cũ hơn bên dưới.');
        }
      } else {
        sb.write(' Lịch sử nghe của bạn hiện đang trống.');
      }
      return sb.toString();
    }

    if (screen == 'community_tab' || screen == 'community') {
      sb.write('Giao diện Cộng đồng. ');
      final titles = payload['visibleAudioTitles'] as List?;
      if (titles != null && titles.isNotEmpty) {
        if (titles.length <= 6) {
          sb.write('Các nhóm cộng đồng thi đua đang hiển thị gồm: ${titles.join(", ")}.');
        } else {
          sb.write('Đang hiển thị ${titles.length} cộng đồng thi đua. 6 nhóm đầu gồm: ${titles.take(6).join(", ")}, và còn ${titles.length - 6} nhóm khác bên dưới.');
        }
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
          if (titles.length <= 6) {
            sb.write('Các bài giảng audio hiển thị gồm: ${titles.join(", ")}.');
          } else {
            sb.write('Đang hiển thị ${titles.length} bài giảng audio. 6 bài đầu gồm: ${titles.take(6).join(", ")}, và còn ${titles.length - 6} bài khác bên dưới.');
          }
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
    final titles = (payload['visibleAudioTitles'] as List?)
        ?.map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList() ?? [];

    if (titles.isNotEmpty) {
      if (titles.length <= 5) {
        sb.write('$itemIdx. Danh sách gồm ${titles.length} bài học: ${titles.map((t) => '"$t"').join(", ")}.');
      } else {
        sb.write('$itemIdx. Danh sách hiện có ${titles.length} bài học. 5 bài đầu gồm: ${titles.take(5).map((t) => '"$t"').join(", ")}, và còn ${titles.length - 5} bài khác bên dưới.');
      }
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

  String _normalizeCommunityTier(String? rawTier) {
    if (rawTier == null || rawTier.trim().isEmpty) return 'Tất cả';
    final lower = rawTier.toLowerCase().trim();
    if (lower.contains('tất cả') || lower.contains('tat ca') || lower == 'all' || lower.contains('reset') || lower.contains('bỏ lọc') || lower.contains('không lọc')) {
      return 'Tất cả';
    }
    if (lower.contains('vàng') || lower.contains('vang') || lower.contains('gold')) {
      return 'Gold';
    }
    if (lower.contains('bạch kim') || lower.contains('bach kim') || lower.contains('platinum')) {
      return 'Platinum';
    }
    if (lower.contains('kim cương') || lower.contains('kim cuong') || lower.contains('diamond')) {
      return 'Diamond';
    }
    if (lower.contains('bạc') || lower.contains('bac') || lower.contains('silver')) {
      return 'Silver';
    }
    if (lower.contains('đồng') || lower.contains('dong') || lower.contains('bronze')) {
      return 'Bronze';
    }
    return rawTier;
  }
}
