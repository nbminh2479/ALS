import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/services/supabase_service.dart';
import '../core/services/voice_command_service.dart';
import '../core/utils/app_navigator.dart';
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
    debugPrint('[VoiceActionExecutor] Executing intent=${result.intent}, speech=${result.speechResponse}');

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

      case 'navigate':
        final target = params['target']?.toString() ?? '';
        if (target.isNotEmpty && target != 'not_exists') {
          _delegate?.onNavigateTo(target);
        } else if (!isPartOfMultiAction) {
          await SystemSettingsManager.instance.speak(
            result.speechResponse.isNotEmpty
                ? result.speechResponse
                : 'Trang bạn yêu cầu chuyển đến không tồn tại.',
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

      case 'do_quiz':
        final option = params['option']?.toString().toUpperCase() ?? '';
        if (option.isNotEmpty) {
          _delegate?.onSelectQuizOption(option);
        }
        await SystemSettingsManager.instance.speak(result.speechResponse);
        break;

      case 'qa':
      default:
        await SystemSettingsManager.instance.speak(result.speechResponse);
        break;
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
}
