import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../../core/services/community_service.dart';
import '../../../core/services/home_data_cache.dart';
import '../../../core/services/interaction_tracker.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/utils/app_formatter.dart';
import '../../../data/models/comment_model.dart';
import '../../../data/models/lesson_model.dart';
import '../../../data/models/quiz_question_model.dart';
import '../../../data/repositories/lesson_repository.dart';
import '../../../data/repositories/quiz_repository.dart';
import '../../widgets/interactive_quiz_dialog.dart';
import '../channel/channel_detail_screen.dart';
import '../channel/channel_tab.dart';
import '../favorite/favorite_tab.dart';
import '../../../accessibility/app_context_collector.dart';
import '../../../accessibility/global_audio_controller.dart';
import '../../../accessibility/system_settings_manager.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/voice_command_service.dart';
import '../../../core/utils/app_navigator.dart';
import '../../../core/utils/profanity_filter.dart';
import '../../widgets/app_notification.dart';
import '../../widgets/report_audio_dialog.dart';

class AudioScreenWidget extends StatefulWidget {
  const AudioScreenWidget({
    super.key,
    required this.lessonId,
    this.initialLesson,
    this.initialListenCount,
    this.initialLikeCount,
    this.initialIsFavorite,
    this.isSeekDisabled = false,
  });

  final String lessonId;
  final LessonModel? initialLesson;
  final int? initialListenCount;
  final int? initialLikeCount;
  final bool? initialIsFavorite;
  final bool isSeekDisabled;

  static Future<String> Function(String? content)? activeSubmitCommentHandler;
  static VoidCallback? activeClearCommentHandler;
  static String Function()? activeGetDraftCommentHandler;
  static Future<String?> Function(String mainIdea)?
  activeGenerateAiCommentHandler;
  static List<Map<String, String>> Function()? activeGetCommentsHandler;
  static Future<bool> Function(int commentIndex, String content)?
  activeReplyCommentHandler;
  static Future<Map<String, dynamic>> Function({
    int? index,
    String? content,
    bool? deleteAll,
  })?
  activeDeleteCommentHandler;
  static Future<Map<String, dynamic>> Function({
    int? index,
    String? authorOrContent,
    String? reason,
  })?
  activeReportCommentHandler;
  static Future<String> Function()? activeReportAudioHandler;
  static void Function(int tabIndex)? activeSwitchTabHandler;
  static List<Map<String, String>> Function()? activeGetRelatedAudiosHandler;
  static List<String> Function()? activeGetReportReasonsHandler;
  static Future<Map<String, dynamic>> Function({
    int? reasonIndex,
    String? reasonText,
  })?
  activeSubmitActiveReportHandler;

  static void closePlaylistSheetIfOpen() {
    _AddToPlaylistSheet.closeIfOpen();
  }

  @override
  State<AudioScreenWidget> createState() => _AudioScreenWidgetState();
}

class _AudioScreenWidgetState extends State<AudioScreenWidget>
    with SingleTickerProviderStateMixin
    implements GlobalAudioDelegate {
  static const Color _primaryBlue = Color(0xFFFACC15);
  static const String _fastApiUrlDefine = String.fromEnvironment(
    'FASTAPI_URL',
    defaultValue: 'https://als-recommendation-api.onrender.com',
  );
  static const Duration _recommendTimeout = Duration(seconds: 10);

  final LessonRepository _lessonRepository = LessonRepository();
  final QuizRepository _quizRepository = QuizRepository();
  final AudioPlayer _audioPlayer = AudioPlayer();
  final TextEditingController _commentController = TextEditingController();
  final FocusNode _commentFocusNode = FocusNode();

  List<QuizQuestionModel> _quizQuestions = <QuizQuestionModel>[];
  final Set<String> _triggeredQuizQuestionIds = <String>{};
  bool _isQuizDialogShowing = false;
  BuildContext? _reportModalContext;

  late final TabController _tabController;
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<Duration?>? _durationSubscription;
  StreamSubscription<PlayerState>? _playerStateSubscription;

  final List<String> _lessonHistory = <String>[];
  final List<int> _recentTopicIds = <int>[];
  final Map<String, Duration> _savedPositions = <String, Duration>{};

  int _historyIndex = -1;
  int _currentTabIndex = 0;
  String _currentLessonId = '';
  String? _favoritePlaylistId;

  LessonModel? _lesson;
  List<_CommentThread> _commentThreads = <_CommentThread>[];
  final Set<String> _expandedThreadIds = <String>{};
  List<LessonModel> _relatedLessons = <LessonModel>[];

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  double _playbackSpeed = 1.0;
  bool _isDescriptionExpanded = false;

  bool _isLoading = true;
  bool _isSubmittingComment = false;
  bool _isLoadingComments = false;
  static const int _commentsPageSize = 12;
  int _commentsLimit = _commentsPageSize;
  bool _hasMoreComments = false;
  bool _isLoadingMoreComments = false;
  bool _isLoadingRelated = false;
  bool _isPlaying = false;
  bool _isCompleted = false;
  bool _isFavorite = false;
  bool _isFollowingCreator = false;
  bool _isFollowLoading = false;
  bool _hasCompletedLesson = false;
  bool _isSavedInAnyPlaylist = false;

  Future<void> _checkPlaylistStatus() async {
    final userId = SupabaseService.currentUserId;
    if (userId == null || _lesson == null) return;
    try {
      final userPlaylists = await SupabaseService.client
          .from('playlists')
          .select('id')
          .eq('owner_id', userId);

      final list = userPlaylists as List;
      if (list.isNotEmpty) {
        final playlistIds = list.map((p) => p['id']).toList();
        final items = await SupabaseService.client
            .from('playlist_items')
            .select('id')
            .filter('playlist_id', 'in', playlistIds)
            .eq('lesson_id', _lesson!.id)
            .limit(1);

        if (mounted) {
          setState(() {
            _isSavedInAnyPlaylist = (items as List).isNotEmpty;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _isSavedInAnyPlaylist = false;
          });
        }
      }
    } catch (e) {
      debugPrint('[AudioScreen] Error checking playlist status: $e');
    }
  }

  int _followerCount = 0;
  int _likeCount = 0;
  int _listenCount = 0;

  CommentModel? _replyingToComment;

  String? _errorMessage;
  int _activeLoadRequestId = 0;
  int _recommendRequestSeq = 0;

  @override
  void initState() {
    super.initState();
    GlobalAudioController.instance.registerDelegate(this);
    AudioScreenWidget.activeSubmitCommentHandler = (content) =>
        _submitComment(overrideContent: content);
    AudioScreenWidget.activeClearCommentHandler = () {
      if (mounted) {
        setState(() {
          _commentController.clear();
        });
      }
    };
    AudioScreenWidget.activeGetDraftCommentHandler = () =>
        _commentController.text;
    AudioScreenWidget.activeGenerateAiCommentHandler = (mainIdea) async {
      final res = await VoiceCommandService.instance.commentWithText(mainIdea);
      if (res.isValid && res.content.isNotEmpty) {
        if (mounted) {
          setState(() {
            _commentController.text = res.content;
          });
        }
        return res.content;
      }
      return null;
    };
    AudioScreenWidget.activeGetCommentsHandler = () {
      final list = <Map<String, String>>[];
      int idx = 1;
      for (final thread in _commentThreads) {
        list.add({
          'index': idx.toString(),
          'id': thread.parent.id,
          'author': thread.parent.userName ?? 'Người dùng',
          'content': thread.parent.content,
          'userId': thread.parent.userId,
        });
        idx++;
      }
      return list;
    };
    AudioScreenWidget.activeReplyCommentHandler = (index, content) async {
      if (index >= 1 && index <= _commentThreads.length) {
        final thread = _commentThreads[index - 1];
        _replyingToComment = thread.parent;
        await _submitComment(overrideContent: content);
        return true;
      }
      return false;
    };
    AudioScreenWidget
        .activeDeleteCommentHandler = ({index, content, deleteAll}) async {
      final currentUserId = SupabaseService.currentUserId;
      if (currentUserId == null) return {'status': 'unauthenticated'};

      final ownThreads = _commentThreads
          .where((t) => t.parent.userId == currentUserId)
          .toList();

      // 1. Ngoại lệ: Người dùng chưa có bình luận nào trong bài học này
      if (ownThreads.isEmpty) {
        return {'status': 'no_own_comments'};
      }

      // 2. Trường hợp xóa tất cả bình luận của người dùng
      if (deleteAll == true) {
        int deletedCount = 0;
        for (final t in ownThreads) {
          try {
            await _deleteOwnComment(t.parent.id);
            deletedCount++;
          } catch (_) {}
        }
        return {'status': 'deleted_all_success', 'count': deletedCount};
      }

      _CommentThread? targetThread;

      // 3. Nếu người dùng chỉ định thứ tự (1-indexed)
      if (index != null && index >= 1) {
        if (index <= _commentThreads.length) {
          final threadAtIndex = _commentThreads[index - 1];
          if (threadAtIndex.parent.userId == currentUserId) {
            targetThread = threadAtIndex;
          } else {
            return {
              'status': 'not_owner',
              'author': threadAtIndex.parent.userName ?? 'Người dùng',
              'index': index,
            };
          }
        } else if (index <= ownThreads.length) {
          targetThread = ownThreads[index - 1];
        }
      }
      // 4. Nếu chỉ định theo nội dung từ khóa
      else if (content != null && content.isNotEmpty) {
        final q = content.toLowerCase().trim();
        for (final t in ownThreads) {
          if (t.parent.content.toLowerCase().contains(q)) {
            targetThread = t;
            break;
          }
        }
        if (targetThread == null) {
          return {'status': 'content_not_found', 'query': content};
        }
      }
      // 5. Nếu KHÔNG chỉ định thứ tự và người dùng có NỀU ( > 1 ) bình luận
      else if (ownThreads.length > 1) {
        return {
          'status': 'multiple_own_comments',
          'count': ownThreads.length,
          'latestContent': ownThreads.first.parent.content,
        };
      }
      // 6. Mặc định (chỉ có duy nhất 1 bình luận của chính họ)
      else {
        targetThread = ownThreads.first;
      }

      if (targetThread != null) {
        try {
          await _deleteOwnComment(targetThread.parent.id);
          return {'status': 'success', 'content': targetThread.parent.content};
        } catch (e) {
          debugPrint('[AudioScreen] Delete comment error: $e');
          return {'status': 'error', 'message': e.toString()};
        }
      }
      return {'status': 'not_found'};
    };

    AudioScreenWidget.activeReportCommentHandler =
        ({index, authorOrContent, reason}) async {
          final currentUserId = SupabaseService.currentUserId;
          if (currentUserId == null) return {'status': 'unauthenticated'};

          _CommentThread? targetThread;
          int targetIndex = 1;

          if (index != null && index >= 1 && index <= _commentThreads.length) {
            targetThread = _commentThreads[index - 1];
            targetIndex = index;
          } else if (authorOrContent != null && authorOrContent.isNotEmpty) {
            final q = authorOrContent.toLowerCase().trim();
            int idx = 1;
            for (final t in _commentThreads) {
              final author = (t.parent.userName ?? '').toLowerCase();
              final text = t.parent.content.toLowerCase();
              if (author.contains(q) || text.contains(q)) {
                targetThread = t;
                targetIndex = idx;
                break;
              }
              idx++;
            }
          } else if (_commentThreads.isNotEmpty) {
            targetThread = _commentThreads.first;
            targetIndex = 1;
          }

          if (targetThread == null) {
            return {'status': 'not_found'};
          }

          final authorName = targetThread.parent.userName ?? 'Người dùng';

          if (targetThread.parent.userId == currentUserId) {
            return {
              'status': 'own_comment',
              'author': authorName,
              'index': targetIndex,
            };
          }

          if (_reportModalContext != null && _reportModalContext!.mounted) {
            try {
              Navigator.of(_reportModalContext!).pop();
            } catch (_) {}
          }

          if (reason == null || reason.trim().isEmpty) {
            _showReportCommentModal(targetThread.parent);
            return {
              'status': 'modal_opened',
              'author': authorName,
              'index': targetIndex,
              'content': targetThread.parent.content,
            };
          }

          final resStatus = await _submitCommentReportWithStatus(
            targetThread.parent.id,
            reason,
          );
          return {
            'status': resStatus,
            'author': authorName,
            'index': targetIndex,
            'reason': reason,
          };
        };
    AudioScreenWidget.activeReportAudioHandler = () async {
      if (_lesson == null) return 'no_lesson';
      return await ReportAudioDialog.show(
        context,
        lessonId: _lesson!.id,
        lessonTitle: _lesson!.title,
      );
    };
    AudioScreenWidget.activeSwitchTabHandler = (tabIndex) {
      if (mounted && tabIndex >= 0 && tabIndex < 2) {
        _tabController.animateTo(tabIndex);
      }
    };
    AudioScreenWidget.activeGetRelatedAudiosHandler = () {
      final list = <Map<String, String>>[];
      int idx = 1;
      for (final lesson in _relatedLessons) {
        list.add({
          'index': idx.toString(),
          'id': lesson.id,
          'title': lesson.title,
          'creatorName': lesson.creatorName ?? 'Tác giả',
        });
        idx++;
      }
      return list;
    };

    _currentLessonId = widget.lessonId;
    if (widget.initialListenCount != null) {
      _listenCount = widget.initialListenCount!;
    }
    if (widget.initialLikeCount != null) {
      _likeCount = widget.initialLikeCount!;
    }
    if (widget.initialIsFavorite != null) {
      _isFavorite = widget.initialIsFavorite!;
    }

    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(_handleTabChanged);

    _positionSubscription = _audioPlayer.positionStream.listen((position) {
      _position = position;
      _checkAndTriggerQuizAtPosition(position);
    });

    _durationSubscription = _audioPlayer.durationStream.listen((duration) {
      if (duration != null && duration > Duration.zero) {
        _duration = duration;
        if (mounted) setState(() {});

        final lesson = _lesson;
        if (lesson != null &&
            (lesson.durationSeconds <= 0 ||
                (lesson.durationSeconds - duration.inSeconds).abs() > 3)) {
          unawaited(
            SupabaseService.client
                .from('lessons')
                .update({'duration_seconds': duration.inSeconds})
                .eq('id', lesson.id),
          );
        }
      }
    });

    _playerStateSubscription = _audioPlayer.playerStateStream.listen((state) {
      if (!mounted) return;

      final isCompleted =
          state.processingState == ProcessingState.completed &&
          _duration > Duration.zero;

      setState(() {
        _isCompleted = isCompleted;
        _isPlaying = state.playing && !isCompleted;
        if (isCompleted) {
          _position = _duration;
        }
      });

      if (isCompleted && !_hasCompletedLesson) {
        _hasCompletedLesson = true;
        _saveCurrentProgress(completed: true);

        final isCommunityRoadmap =
            widget.isSeekDisabled ||
            (_lesson != null &&
                (_lesson!.isSeekDisabled || _lesson!.isCommunityOnly));
        if (isCommunityRoadmap) {
          Future.delayed(const Duration(milliseconds: 600), () {
            if (mounted) {
              onNext();
            }
          });
        }
      }
    });

    _pushToHistory(widget.lessonId);
    _loadLessonById(
      widget.lessonId,
      restoreFromSession: false,
      addToHistory: false,
    );
  }

  @override
  void dispose() {
    AudioScreenWidget.activeSubmitCommentHandler = null;
    AudioScreenWidget.activeClearCommentHandler = null;
    AudioScreenWidget.activeGetDraftCommentHandler = null;
    AudioScreenWidget.activeGenerateAiCommentHandler = null;
    AudioScreenWidget.activeGetCommentsHandler = null;
    AudioScreenWidget.activeReplyCommentHandler = null;
    AudioScreenWidget.activeDeleteCommentHandler = null;
    AudioScreenWidget.activeReportCommentHandler = null;
    AudioScreenWidget.activeReportAudioHandler = null;
    AudioScreenWidget.activeSwitchTabHandler = null;
    AudioScreenWidget.activeGetRelatedAudiosHandler = null;
    GlobalAudioController.instance.unregisterDelegate(this);
    _tabController
      ..removeListener(_handleTabChanged)
      ..dispose();

    _saveCurrentProgress();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppNavigator.refreshHomeNotifier.value++;
    });
    AppContextCollector.instance.resetToCurrentTabScreen();

    _positionSubscription?.cancel();
    _durationSubscription?.cancel();
    _playerStateSubscription?.cancel();

    _audioPlayer.dispose();

    _commentController.dispose();
    _commentFocusNode.dispose();
    super.dispose();
  }

  @override
  void onPlaylistSaved(String playlistId) {
    if (!mounted) return;
    setState(() {
      _isSavedInAnyPlaylist = true;
    });
  }

  // ─── GlobalAudioDelegate Implementations ──────────────────────────────────

  @override
  bool get isFavorite => _isFavorite;

  @override
  bool get isFollowing => _isFollowingCreator;

  @override
  bool get isPlaying => _isPlaying;

  @override
  void onPlay() {
    _audioPlayer.play();
  }

  @override
  void onPause() {
    _audioPlayer.pause();
  }

  String _formatDurationToText(Duration duration) {
    final m = duration.inMinutes;
    final s = duration.inSeconds % 60;
    if (m == 0) return '$s giây';
    if (s == 0) return '$m phút';
    return '$m phút $s giây';
  }

  @override
  void onSeekTo(Duration position) {
    if (_lesson?.isSeekDisabled == true || widget.isSeekDisabled) {
      SystemSettingsManager.instance.speak('Audio này không cho phép tua.');
      return;
    }
    if (position < Duration.zero) {
      _audioPlayer.seek(Duration.zero);
      SystemSettingsManager.instance.speak('Đã tua lùi về đầu bài học.');
      return;
    }
    if (_duration > Duration.zero && position > _duration) {
      final formattedDuration = _formatDurationToText(_duration);
      final formattedTarget = _formatDurationToText(position);
      SystemSettingsManager.instance.speak(
        'Không thể tua đến $formattedTarget vì vượt quá thời lượng bài học. Bài học này chỉ dài $formattedDuration.',
      );
      return;
    }
    _audioPlayer.seek(position);
    final formattedTarget = _formatDurationToText(position);
    SystemSettingsManager.instance.speak(
      'Đã tua đến mốc $formattedTarget thành công.',
    );
  }

  @override
  void onSeekBy(Duration delta) {
    if (_lesson?.isSeekDisabled == true || widget.isSeekDisabled) {
      SystemSettingsManager.instance.speak('Audio này không cho phép tua.');
      return;
    }
    final newPos = _position + delta;
    if (_duration > Duration.zero && newPos > _duration) {
      final formattedDuration = _formatDurationToText(_duration);
      SystemSettingsManager.instance.speak(
        'Không thể tua tiến vượt quá thời lượng bài học. Bài học này chỉ dài $formattedDuration.',
      );
      return;
    }
    if (newPos <= Duration.zero) {
      _audioPlayer.seek(Duration.zero);
      SystemSettingsManager.instance.speak('Đã tua lùi về đầu bài học.');
      return;
    }
    _audioPlayer.seek(newPos);
    final secs = delta.inSeconds;
    if (secs > 0) {
      SystemSettingsManager.instance.speak('Đã tua tới $secs giây.');
    } else {
      SystemSettingsManager.instance.speak('Đã tua lùi ${secs.abs()} giây.');
    }
  }

  @override
  void onNext() {
    final isCommunityRoadmap =
        widget.isSeekDisabled ||
        (_lesson != null &&
            (_lesson!.isSeekDisabled || _lesson!.isCommunityOnly));

    if (isCommunityRoadmap) {
      if (_relatedLessons.isNotEmpty) {
        final nextLesson = _relatedLessons.first;
        _loadLessonById(
          nextLesson.id,
          restoreFromSession: false,
          preloaded: nextLesson,
        );
      } else {
        SystemSettingsManager.instance.speak(
          'Bạn đã hoàn thành bài học cuối cùng trong Lộ trình Cộng đồng này!',
        );
      }
      return;
    }

    if (_historyIndex < _lessonHistory.length - 1) {
      _historyIndex++;
      _loadLessonById(
        _lessonHistory[_historyIndex],
        restoreFromSession: true,
        addToHistory: false,
      );
      SystemSettingsManager.instance.speak(
        'Đang chuyển sang bài học tiếp theo.',
      );
    } else if (_relatedLessons.isNotEmpty) {
      final nextLesson = _relatedLessons.first;
      _openRelatedLesson(nextLesson.id, nextLesson);
      SystemSettingsManager.instance.speak(
        'Đang phát bài học gợi ý tiếp theo: ${nextLesson.title}.',
      );
    } else {
      SystemSettingsManager.instance.speak(
        'Không còn bài học gợi ý liên quan tiếp theo.',
      );
    }
  }

  @override
  void onPrevious() {
    final isCommunityRoadmap =
        widget.isSeekDisabled ||
        (_lesson != null &&
            (_lesson!.isSeekDisabled || _lesson!.isCommunityOnly));

    if (isCommunityRoadmap) {
      SemanticsService.announce(
        'Không thể quay lại chặng trước trong Lộ trình Cộng đồng.',
        TextDirection.ltr,
      );
      return;
    }

    if (_historyIndex > 0) {
      _historyIndex--;
      _loadLessonById(
        _lessonHistory[_historyIndex],
        restoreFromSession: true,
        addToHistory: false,
      );
    } else {
      final recentHistory = AppContextCollector.instance.recentHistory;
      if (recentHistory.length > 1) {
        final prevLessonId = recentHistory[1]['id']?.toString();
        if (prevLessonId != null &&
            prevLessonId.isNotEmpty &&
            prevLessonId != _currentLessonId) {
          _loadLessonById(prevLessonId, restoreFromSession: false);
          return;
        }
      }
      SemanticsService.announce(
        'Không có bài học nghe trước đó trong lịch sử.',
        TextDirection.ltr,
      );
    }
  }

  @override
  void onToggleFavorite({bool? setFavorite}) {
    if (setFavorite == null || setFavorite != _isFavorite) {
      _toggleFavorite();
    }
  }

  @override
  void onToggleFollow({bool? follow}) {
    _toggleFollowCreator(setFollow: follow);
  }

  @override
  void onOpenPlaylistDialog() {
    _showAddToPlaylistModal();
  }

  @override
  void onOpenCreatorChannel() {
    if (_lesson != null && mounted) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CreatorChannelDetailScreen(
            creatorId: _lesson!.creatorId,
            creatorName: _lesson!.creatorName ?? 'Tác giả',
            creatorAvatarUrl: _lesson!.creatorAvatarUrl,
            currentLessonId: _lesson!.id,
          ),
        ),
      );
    }
  }

  @override
  void onSetSpeed(double speed) {
    _playbackSpeed = speed;
    _audioPlayer.setSpeed(speed);
    if (mounted) setState(() {});
  }

  @override
  void onPlayIndex(int index) {
    if (_relatedLessons.isNotEmpty &&
        index >= 0 &&
        index < _relatedLessons.length) {
      _loadLessonById(_relatedLessons[index].id, restoreFromSession: false);
    }
  }

  void _handleTabChanged() {
    if (!mounted || _tabController.indexIsChanging) return;
    if (_currentTabIndex == _tabController.index) return;

    setState(() {
      _currentTabIndex = _tabController.index;
    });

    String label;
    if (_currentTabIndex == 0) {
      label = 'Bình luận';
    } else {
      label = 'Audio liên quan';
    }

    SemanticsService.announce(
      'Đang ở tab $label',
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  void _pushToHistory(String lessonId) {
    if (_historyIndex >= 0 && _lessonHistory[_historyIndex] == lessonId) {
      return;
    }

    if (_historyIndex < _lessonHistory.length - 1) {
      _lessonHistory.removeRange(_historyIndex + 1, _lessonHistory.length);
    }

    _lessonHistory.add(lessonId);
    _historyIndex = _lessonHistory.length - 1;
  }

  Future<void> _loadLessonById(
    String lessonId, {
    required bool restoreFromSession,
    bool addToHistory = true,
    bool autoPlay = true,
    LessonModel? preloaded,
  }) async {
    final swTotal = Stopwatch()..start();
    final requestId = ++_activeLoadRequestId;
    final previousLesson = _lesson;
    final previousPos = _position;
    final previousDur = _duration;

    if (addToHistory) {
      _pushToHistory(lessonId);
    }

    // Nếu có truyền LessonModel với đầy đủ audioUrl sẵn trong RAM, nạp tức thì tại Frame 0ms
    final preloadedLesson = (preloaded != null && preloaded.audioUrl.isNotEmpty)
        ? preloaded
        : ((widget.initialLesson?.id == lessonId &&
                widget.initialLesson!.audioUrl.isNotEmpty)
            ? widget.initialLesson
            : null);

    debugPrint('[AudioScreen] ⏱️ Bắt đầu nạp bài học $lessonId (preloaded=${preloadedLesson != null})');

    setState(() {
      _lesson = preloadedLesson ?? _lesson;
      _listenCount = (preloadedLesson?.listenCount ?? 0) + 1;
      _isLoading = preloadedLesson == null;
      _errorMessage = null;
      _currentLessonId = lessonId;
      _position = Duration.zero;
      _duration = Duration.zero;
      _quizQuestions = <QuizQuestionModel>[];
      _triggeredQuizQuestionIds.clear();
    });

    try {
      final swMeta = Stopwatch()..start();
      final lesson =
          preloadedLesson ?? await _lessonRepository.getLessonById(lessonId);
      if (requestId != _activeLoadRequestId) return;
      if (lesson == null) {
        throw Exception('Không tìm thấy audio cần phát.');
      }
      debugPrint('[AudioScreen] ⏱️ Metadata bài học hoàn tất trong: ${swMeta.elapsedMilliseconds}ms');

      // Ghi nhận chuỗi hành vi Next Audio (Audio A -> Audio B) vào user_interaction_logs CHỈ KHỦNG NGHỆU DÙNG ĐÃ NGHE ÍT NHẤT 3 GIÂY
      if (previousLesson != null &&
          previousLesson.id != lesson.id &&
          previousPos.inSeconds >= 3) {
        final srcTopicId = int.tryParse(previousLesson.topicId) ?? 1;
        final nextTopicId = int.tryParse(lesson.topicId) ?? 1;
        final listenedSecs = previousPos.inSeconds;
        final totalSecs = previousDur.inSeconds > 0
            ? previousDur.inSeconds
            : previousLesson.durationSeconds;
        final ratio = totalSecs > 0 ? (listenedSecs / totalSecs) : 0.0;

        unawaited(
          InteractionTracker.instance.logNextAudioTransition(
            sourceLessonId: previousLesson.id,
            sourceTopicId: srcTopicId,
            sourceTopicName: previousLesson.topicName,
            nextLessonId: lesson.id,
            nextTopicId: nextTopicId,
            nextTopicName: lesson.topicName,
            completionRate: ratio,
            listenedSeconds: listenedSecs,
            totalSeconds: totalSecs,
            transitionTrigger: 'player_switch',
          ),
        );
      }

      _lesson = lesson;
      _listenCount = lesson.listenCount + 1;

      final lessonMap = <String, dynamic>{
        'id': lesson.id,
        'title': lesson.title,
        'description': lesson.description,
        'duration_seconds': lesson.durationSeconds,
        'listen_count': _listenCount,
        'topic_id': lesson.topicId,
        'creator_id': lesson.creatorId,
        'creator_name': lesson.creatorName ?? 'Tác giả',
        'profiles': {'full_name': lesson.creatorName ?? 'Tác giả'},
      };

      AppContextCollector.instance.setCurrentScreen('audio_screen');
      AppContextCollector.instance.setActivePlayingLesson(
        id: lesson.id,
        title: lesson.title,
        creatorId: lesson.creatorId,
        creatorName: lesson.creatorName ?? 'Tác giả',
      );
      AppContextCollector.instance.updatePlayerState(
        currentTitle: lesson.title,
        durationSeconds: _duration.inSeconds > 0
            ? _duration.inSeconds
            : lesson.durationSeconds,
        likeCount: _likeCount,
        listenCount: _listenCount,
        isFavorite: _isFavorite,
        creatorName: lesson.creatorName ?? 'Tác giả',
      );
      unawaited(HomeDataCache.instance.updateContinueListening(lessonMap));

      // Kích hoạt tăng số lượt nghe và kiểm tra playlist
      unawaited(_incrementListenCount(lessonId));
      unawaited(_checkPlaylistStatus());

      final topicId = int.tryParse(lesson.topicId);
      if (topicId != null) {
        // Ghi nhận phiên phát audio vào InteractionTracker toàn cục để tự động phát hiện chuỗi chuyển tiếp
        InteractionTracker.instance.recordAudioPlaybackStart(
          lessonId: lesson.id,
          topicId: topicId,
          topicName: lesson.topicName,
          source: 'audio_screen',
        );

        _recentTopicIds.remove(topicId);
        _recentTopicIds.add(topicId);
        if (_recentTopicIds.length > 10) {
          _recentTopicIds.removeAt(0);
        }
        // Chế độ Khách: Ghi nhận topic_id để đề xuất bài liên quan khi quay về trang chủ
        if (SupabaseService.currentUserId == null) {
          final guestTopics = List<int>.from(
            HomeDataCache.instance.guestViewedTopicIds,
          );
          guestTopics.remove(topicId);
          guestTopics.insert(0, topicId);
          if (guestTopics.length > 20) {
            guestTopics.removeRange(20, guestTopics.length);
          }
          unawaited(
            HomeDataCache.instance.updateGuestViewedTopics(guestTopics),
          );
        }
      }

      // Nạp tức thì URL Audio và vị trí nghe dở để mở màn hình & phát nhạc ngay lập tức (Ultra Fast Playback)
      final swPlayer = Stopwatch()..start();
      final posFuture = restoreFromSession
          ? Future.value(_savedPositions[lessonId] ?? Duration.zero)
          : _fetchPersistedPosition(lessonId);

      final audioUrl = _resolveAudioUrl(lesson.audioUrl);

      final results = await Future.wait<dynamic>([
        _audioPlayer.setUrl(audioUrl, preload: true),
        posFuture,
      ]);

      if (requestId != _activeLoadRequestId) return;

      final resumePosition = results[1] as Duration;
      if (resumePosition > Duration.zero) {
        await _audioPlayer.seek(resumePosition);
      }

      if (autoPlay) {
        unawaited(_audioPlayer.play());
      }
      if (requestId != _activeLoadRequestId) return;

      debugPrint('[AudioScreen] 🚀 Audio bắt đầu phát thành công sau: ${swTotal.elapsedMilliseconds}ms (Player SetUrl: ${swPlayer.elapsedMilliseconds}ms)');

      if (mounted) {
        setState(() {
          _position = resumePosition;
          _isLoading = false;
        });
      }

      // Tải ngầm bất đồng bộ toàn bộ dữ liệu phụ trợ (Yêu thích, Lượt thích, Follow, Bình luận, Audio liên quan)
      unawaited(_loadAuxiliaryDataForLesson(requestId));
    } catch (error) {
      if (!mounted) return;
      await HapticFeedback.vibrate();
      await SystemSettingsManager.instance.speak(
        'Không thể mở bài học do tệp âm thanh bị lỗi hoặc gián đoạn mạng.',
      );
      setState(() {
        _errorMessage = 'Không thể tải audio: $error';
        _isLoading = false;
      });
    }
  }

  CommunityInfo? _communityForAccess;
  bool _isCommunityRequired = false;

  Future<void> _loadAuxiliaryDataForLesson(int requestId) async {
    try {
      await Future.wait<void>(<Future<void>>[
        _loadFollowSnapshot(),
        _loadPlaylistState(),
        _loadLikeState(),
        _loadComments(),
        _loadRelatedLessons(),
        _loadQuizQuestions(),
        _checkCommunityAccess(),
      ]);
    } catch (error) {
      debugPrint('Load auxiliary data error: $error');
    } finally {
      if (requestId == _activeLoadRequestId && mounted) {
        setState(() {});
      }
    }
  }

  Future<void> _checkCommunityAccess() async {
    final lesson = _lesson;
    if (lesson == null) return;

    try {
      final userId = SupabaseService.currentUserId;
      if (userId != null && userId == lesson.creatorId) {
        if (mounted) setState(() => _isCommunityRequired = false);
        return;
      }

      final comm = await CommunityService.instance.getCommunityByCreator(
        lesson.creatorId,
      );
      if (comm != null) {
        final status = await CommunityService.instance.getMemberStatus(comm.id);

        if (lesson.isCommunityOnly && !status.isMember) {
          await _audioPlayer.pause();
          if (mounted) {
            setState(() {
              _communityForAccess = comm;
              _isCommunityRequired = true;
            });
          }
          return;
        }
      }

      if (mounted) setState(() => _isCommunityRequired = false);
    } catch (e) {
      debugPrint('Error checking community access: $e');
    }
  }

  Future<void> _handleJoinCommunityFromAudioScreen() async {
    final comm = _communityForAccess;
    if (comm == null) return;

    final res = await CommunityService.instance.joinCommunity(comm.id);
    if (!mounted) return;

    if (res['success'] == true) {
      HapticFeedback.mediumImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ??
                '🎉 Gia nhập Cộng đồng thành công! Đã mở khóa audio.',
          ),
          backgroundColor: const Color(0xFF00897B),
          behavior: SnackBarBehavior.floating,
        ),
      );
      SemanticsService.announce(
        'Gia nhập Cộng đồng thành công, đã mở khóa bài học.',
        TextDirection.ltr,
      );
      setState(() {
        _isCommunityRequired = false;
      });
      await _audioPlayer.play();
    } else {
      HapticFeedback.vibrate();
      final errorMsg = res['error']?.toString() ?? 'Không thể gia nhập.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMsg),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
      SemanticsService.announce(errorMsg, TextDirection.ltr);
    }
  }

  Future<void> _loadQuizQuestions() async {
    if (_lesson == null) return;

    try {
      final questions = await _quizRepository.getQuizQuestionsForLesson(
        _lesson!.id,
      );

      if (mounted) {
        setState(() {
          _quizQuestions = questions;
        });
      }
    } catch (error) {
      debugPrint('Load quiz questions error: $error');
    }
  }

  void _checkAndTriggerQuizAtPosition(Duration position) {
    if (_quizQuestions.isEmpty || _isQuizDialogShowing || !_isPlaying) return;

    final currentSec = position.inSeconds;

    // 1. Tự động mở lại mốc checkpoint nếu người nghe tua ngược lại trước mốc (currentSec < targetSec - 1)
    for (final q in _quizQuestions) {
      final targetSec = q.timestampSeconds;
      if (targetSec != null && targetSec > 0 && currentSec < targetSec - 1) {
        _triggeredQuizQuestionIds.remove(q.id);
      }
    }

    // 2. CHỈ kích hoạt câu hỏi khi audio ĐÃ CHẠM ĐÚNG MỐC thời gian (không kích hoạt sớm trước mốc)
    final pendingQuestions = _quizQuestions.where((q) {
      final targetSec = q.timestampSeconds;
      if (targetSec == null || targetSec <= 0) return false;

      final isReached =
          currentSec >= targetSec && (currentSec - targetSec) <= 1;
      return isReached && !_triggeredQuizQuestionIds.contains(q.id);
    }).toList();

    if (pendingQuestions.isNotEmpty) {
      for (final q in pendingQuestions) {
        _triggeredQuizQuestionIds.add(q.id);
      }
      unawaited(_triggerQuizDialogSequence(pendingQuestions));
    }
  }

  Future<void> _triggerQuizDialogSequence(
    List<QuizQuestionModel> questions,
  ) async {
    _isQuizDialogShowing = true;
    await _audioPlayer.pause();
    await _saveCurrentProgress();
    if (!mounted) return;

    // Tải thông tin bài học mới nhất để lấy đúng trạng thái allow_skip_quiz cấu hình bởi người đăng
    bool allowSkip = _lesson?.allowSkipQuiz ?? false;
    try {
      final updatedLesson = await _lessonRepository.getLessonById(
        _lesson?.id ?? widget.lessonId,
      );
      if (updatedLesson != null) {
        _lesson = updatedLesson;
        allowSkip = updatedLesson.allowSkipQuiz;
      }
    } catch (e) {
      debugPrint('Error refreshing lesson skip settings: $e');
    }

    for (int i = 0; i < questions.length; i++) {
      if (!mounted) break;
      final question = questions[i];

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) {
          return InteractiveQuizDialog(
            question: question,
            currentPositionSeconds: _position.inSeconds,
            allowSkip:
                allowSkip, // Tự động đồng bộ trạng thái Bắt buộc / Cho phép bỏ qua từ CSDL
            onSubmitted: (selectedIndex, isCorrect) {
              unawaited(
                _quizRepository.submitQuizAttempt(
                  questionId: question.id,
                  lessonId: _lesson?.id ?? widget.lessonId,
                  selectedOptionIndex: selectedIndex,
                  isCorrect: isCorrect,
                ),
              );
            },
            onSkipped: () {},
          );
        },
      );

      // Đệm thời gian 300ms giữa các câu hỏi liên tiếp để dialog trước unmount sạch sẽ
      if (i < questions.length - 1) {
        await Future.delayed(const Duration(milliseconds: 300));
      }
    }

    _isQuizDialogShowing = false;
    await _saveCurrentProgress();
    if (mounted && !_isCompleted) {
      await _audioPlayer.play();
    }
  }

  Future<Duration> _fetchPersistedPosition(String lessonId) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) return Duration.zero;

    try {
      final List<dynamic> response = await SupabaseService.client
          .from('listening_history')
          .select('last_position_seconds, completed')
          .eq('user_id', userId)
          .eq('lesson_id', lessonId)
          .order('listened_at', ascending: false)
          .limit(1);

      if (response.isNotEmpty) {
        final isCompleted = response.first['completed'] == true;
        final seconds =
            (response.first['last_position_seconds'] as num?)?.toInt() ?? 0;

        // Nếu bài học đã phát hết lần trước (completed = true) -> Phát lại từ đầu!
        if (isCompleted || seconds <= 0) {
          return Duration.zero;
        }
        return Duration(seconds: math.max(0, seconds));
      }
    } catch (error) {
      debugPrint('Fetch persisted position error: $error');
    }

    return Duration.zero;
  }

  String _resolveAudioUrl(String audioPath) {
    if (audioPath.startsWith('http://') || audioPath.startsWith('https://')) {
      return audioPath;
    }

    final normalizedPath = audioPath.startsWith('audio-lessons/')
        ? audioPath.replaceFirst('audio-lessons/', '')
        : audioPath;
    return SupabaseService.storage
        .from('audio-lessons')
        .getPublicUrl(normalizedPath);
  }

  Future<void> _loadFollowSnapshot() async {
    if (_lesson == null) return;

    try {
      final userId = SupabaseService.currentUserId;
      final creatorId = _lesson!.creatorId;

      final response = await SupabaseService.client
          .from('follows')
          .select('id')
          .eq('following_id', creatorId);

      var isFollowing = false;
      if (userId != null && userId != creatorId) {
        final existing = await SupabaseService.client
            .from('follows')
            .select('id')
            .eq('following_id', creatorId)
            .eq('follower_id', userId)
            .limit(1);
        isFollowing = (existing as List).isNotEmpty;
      }

      if (!mounted) return;
      setState(() {
        _followerCount = (response as List).length;
        _isFollowingCreator = isFollowing;
      });
    } catch (error) {
      debugPrint('Load follow snapshot error: $error');
    }
  }

  Future<void> _toggleFollowCreator({bool? setFollow}) async {
    final userId = SupabaseService.currentUserId;
    final lesson = _lesson;
    if (lesson == null) return;

    if (userId == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng đăng nhập để theo dõi kênh.')),
      );
      return;
    }

    if (userId == lesson.creatorId) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bạn không thể theo dõi kênh của chính mình.'),
        ),
      );
      return;
    }

    final targetFollow = setFollow ?? !_isFollowingCreator;
    if (_isFollowingCreator == targetFollow) {
      final msg = targetFollow
          ? 'Bạn đã theo dõi kênh tác giả ${lesson.creatorName ?? ""} từ trước.'
          : 'Bạn chưa theo dõi kênh tác giả ${lesson.creatorName ?? ""} để bỏ theo dõi.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      return;
    }

    if (_isFollowLoading) return;

    setState(() {
      _isFollowLoading = true;
    });

    try {
      if (targetFollow) {
        await SupabaseService.client.from('follows').insert({
          'following_id': lesson.creatorId,
          'follower_id': userId,
        });
      } else {
        await SupabaseService.client
            .from('follows')
            .delete()
            .eq('following_id', lesson.creatorId)
            .eq('follower_id', userId);
      }

      if (!mounted) return;
      setState(() {
        _isFollowingCreator = targetFollow;
        _followerCount = targetFollow
            ? _followerCount + 1
            : math.max(_followerCount - 1, 0);
      });
      ChannelTab.markDirty();

      final msg = targetFollow
          ? 'Đã theo dõi kênh tác giả ${lesson.creatorName ?? ""} thành công.'
          : 'Đã bỏ theo dõi kênh tác giả ${lesson.creatorName ?? ""} thành công.';
      if (SystemSettingsManager.instance.isAiVoiceEnabled) {
        SystemSettingsManager.instance.speak(msg);
      } else {
        SemanticsService.announce(msg, TextDirection.ltr);
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (error) {
      debugPrint('Toggle follow creator error: $error');
      await _loadFollowSnapshot();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể cập nhật trạng thái theo dõi.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isFollowLoading = false;
        });
      }
    }
  }

  Future<void> _openCreatorChannel() async {
    final lesson = _lesson;
    if (lesson == null) return;

    final selectedLessonId = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => CreatorChannelDetailScreen(
          creatorId: lesson.creatorId,
          creatorName: lesson.creatorName,
          creatorAvatarUrl: lesson.creatorAvatarUrl,
          currentLessonId: lesson.id,
        ),
      ),
    );

    if (!mounted || selectedLessonId == null || selectedLessonId == lesson.id) {
      return;
    }
    await _openRelatedLesson(selectedLessonId);
  }

  Future<void> _loadPlaylistState() async {
    final userId = SupabaseService.currentUserId;
    if (userId == null || _lesson == null) return;

    try {
      final List<dynamic> playlists = await SupabaseService.client
          .from('playlists')
          .select('id')
          .eq('owner_id', userId)
          .eq('is_default_favorite', true)
          .limit(1);

      String playlistId;
      if (playlists.isEmpty) {
        // Tự động tạo Playlist Yêu thích mặc định cho tài khoản người dùng nếu chưa có
        final created = await SupabaseService.client
            .from('playlists')
            .insert({
              'owner_id': userId,
              'name': 'Yêu thích',
              'is_default_favorite': true,
              'is_public': false,
            })
            .select('id')
            .single();
        playlistId = created['id'] as String;
      } else {
        playlistId = playlists.first['id'] as String;
      }

      final List<dynamic> items = await SupabaseService.client
          .from('playlist_items')
          .select('id')
          .eq('playlist_id', playlistId)
          .eq('lesson_id', _lesson!.id)
          .limit(1);

      if (!mounted) return;
      setState(() {
        _favoritePlaylistId = playlistId;
        _isFavorite = items.isNotEmpty;
      });
    } catch (error) {
      debugPrint('Load playlist state error: $error');
    }
  }

  Future<void> _incrementListenCount(String lessonId) async {
    try {
      final userId = SupabaseService.currentUserId;
      if (userId != null) {
        final now = DateTime.now();
        final nowStr = now.toUtc().toIso8601String();
        final todayStartStr = DateTime(
          now.year,
          now.month,
          now.day,
        ).toUtc().toIso8601String();

        try {
          final existingToday = await SupabaseService.client
              .from('listening_history')
              .select('id')
              .eq('user_id', userId)
              .eq('lesson_id', lessonId)
              .gte('listened_at', todayStartStr)
              .maybeSingle();
          if (existingToday != null) {
            await SupabaseService.client
                .from('listening_history')
                .update({'listened_at': nowStr})
                .eq('id', existingToday['id']);
          } else {
            await SupabaseService.client.from('listening_history').insert({
              'user_id': userId,
              'lesson_id': lessonId,
              'listened_at': nowStr,
            });
          }
        } catch (e) {
          debugPrint('[AudioScreen] Error saving listening history: $e');
        }

        // Ghi nhận tương tác nghe bài học vào user_interaction_logs
        final currentTopicId = int.tryParse(_lesson?.topicId ?? '') ?? 1;
        unawaited(
          InteractionTracker.instance.logListen(
            lessonId: lessonId,
            topicId: currentTopicId,
            topicName: _lesson?.topicName,
            listenedSeconds: _position.inSeconds,
            completionRatio: _duration.inSeconds > 0
                ? (_position.inSeconds / _duration.inSeconds)
                : 0.0,
            playbackSpeed: _playbackSpeed,
          ),
        );
      }

      // 1. Gọi hàm RPC increment_listen_count trên Supabase để tăng listen_count trong bảng lessons
      await SupabaseService.client.rpc(
        'increment_listen_count',
        params: {'lesson_id': lessonId},
      );

      // 2. Lấy giá trị listen_count mới nhất từ bảng lessons
      final res = await SupabaseService.client
          .from('lessons')
          .select('listen_count')
          .eq('id', lessonId)
          .maybeSingle();

      if (res != null) {
        final newCount = (res['listen_count'] as num?)?.toInt() ?? 0;
        if (mounted && _currentLessonId == lessonId) {
          setState(() {
            _listenCount = newCount;
          });
        }
      }
    } catch (error) {
      debugPrint('Error incrementing listen count via RPC: $error');
    }
  }

  Future<void> _toggleFavorite() async {
    final userId = SupabaseService.currentUserId;
    if (userId == null || _lesson == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng đăng nhập để yêu thích bài học.'),
        ),
      );
      return;
    }

    if (_favoritePlaylistId == null) {
      await _loadPlaylistState();
    }
    if (_favoritePlaylistId == null) return;

    try {
      if (_isFavorite) {
        await SupabaseService.client
            .from('playlist_items')
            .delete()
            .eq('playlist_id', _favoritePlaylistId!)
            .eq('lesson_id', _lesson!.id);
      } else {
        await SupabaseService.client.from('playlist_items').insert({
          'playlist_id': _favoritePlaylistId,
          'lesson_id': _lesson!.id,
        });
      }

      HapticFeedback.mediumImpact();
      if (!mounted) return;
      setState(() {
        _isFavorite = !_isFavorite;
        if (_isFavorite) {
          _likeCount += 1;
        } else {
          _likeCount = math.max(0, _likeCount - 1);
        }
      });

      SemanticsService.announce(
        _isFavorite
            ? 'Đã thêm bài vào danh sách phát Yêu thích.'
            : 'Đã bỏ yêu thích bài học này.',
        TextDirection.ltr,
      );
    } catch (error) {
      HapticFeedback.vibrate();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Không cập nhật được danh sách phát yêu thích: $error'),
        ),
      );
    }
  }

  Future<void> _showAddToPlaylistModal() async {
    final userId = SupabaseService.currentUserId;
    if (userId == null || _lesson == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng đăng nhập để thêm vào danh sách phát.'),
        ),
      );
      return;
    }

    HapticFeedback.lightImpact();

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isDismissible: true,
      enableDrag: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (modalContext) {
        return _AddToPlaylistSheet(
          lessonId: _lesson!.id,
          lessonTitle: _lesson!.title,
          onStatusChanged: () {
            _checkPlaylistStatus();
            _loadPlaylistState();
            _loadLikeState();
          },
        );
      },
    );
    _checkPlaylistStatus();
    _loadPlaylistState();
    _loadLikeState();
  }

  Future<void> _loadLikeState() async {
    if (_lesson == null) return;

    try {
      final List<dynamic> likes = await SupabaseService.client
          .from('playlist_items')
          .select('id, playlists!inner(is_default_favorite)')
          .eq('lesson_id', _lesson!.id)
          .eq('playlists.is_default_favorite', true);

      if (!mounted) return;
      setState(() {
        _likeCount = likes.length;
      });
    } catch (error) {
      debugPrint('Load like state error: $error');
    }
  }

  Future<void> _loadComments({bool isLoadMore = false}) async {
    if (_lesson == null) return;

    if (isLoadMore) {
      if (_isLoadingMoreComments || !_hasMoreComments) return;
      setState(() {
        _isLoadingMoreComments = true;
      });
    } else {
      _commentsLimit = _commentsPageSize;
      setState(() {
        _isLoadingComments = true;
      });
    }

    try {
      final response = await SupabaseService.client
          .from('comments')
          .select(
            'id, lesson_id, user_id, parent_comment_id, content, is_deleted, created_at, updated_at, '
            'profiles!comments_user_id_fkey(full_name, avatar_url)',
          )
          .eq('lesson_id', _lesson!.id)
          .eq('is_deleted', false)
          .order('created_at', ascending: false)
          .limit(_commentsLimit + 1);

      final responseList = response as List;
      final hasMore = responseList.length > _commentsLimit;
      final itemsToParse = hasMore
          ? responseList.take(_commentsLimit).toList()
          : responseList;

      final parsed = itemsToParse
          .map((item) => CommentModel.fromJson(Map<String, dynamic>.from(item)))
          .toList();

      if (!mounted) return;
      setState(() {
        _hasMoreComments = hasMore;
        _commentThreads = _buildCommentThreads(parsed);
      });
    } catch (error) {
      debugPrint('Load comments error: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingComments = false;
          _isLoadingMoreComments = false;
        });
      }
    }
  }

  void _loadMoreComments() {
    if (_isLoadingMoreComments || !_hasMoreComments) return;
    _commentsLimit += _commentsPageSize;
    _loadComments(isLoadMore: true);
  }

  void _startReplyToComment(CommentModel comment) {
    HapticFeedback.lightImpact();
    final name = comment.userName?.trim().isNotEmpty == true
        ? comment.userName!
        : 'người dùng';
    setState(() {
      _replyingToComment = comment;
      if (_tabController.index != 0) {
        _tabController.animateTo(0);
      }
    });

    // Tự động kích hoạt bàn phím ngay sau khi khung hình hoàn tất render
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _commentFocusNode.requestFocus();
      }
    });

    SemanticsService.announce(
      'Đang mở bàn phím để trả lời bình luận của $name',
      TextDirection.ltr,
    );
  }

  Future<bool> _checkCommentBanned(String userId) async {
    try {
      final res = await SupabaseService.client
          .from('profiles')
          .select('is_comment_disabled, comment_banned_until')
          .eq('id', userId)
          .maybeSingle();

      if (res != null) {
        final isDisabled = res['is_comment_disabled'] as bool? ?? false;
        final bannedUntilStr = res['comment_banned_until'] as String?;
        final isTimeBanned =
            bannedUntilStr != null &&
            (DateTime.tryParse(bannedUntilStr)?.isAfter(DateTime.now()) ??
                false);

        if (isDisabled || isTimeBanned) {
          return true;
        }
      }
    } catch (e) {
      debugPrint('Check comment banned error: $e');
    }
    return false;
  }

  Future<void> _openAiCommentAssistantModal() async {
    _commentFocusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();

    HapticFeedback.heavyImpact();
    SystemSettingsManager.instance.speak(
      'Đang mở trợ lý AI gợi ý bình luận. Vui lòng nói ý chính của bạn.',
    );

    final recorder = AudioRecorder();
    if (!await recorder.hasPermission()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Vui lòng cấp quyền Micro trong Cài đặt để sử dụng trợ lý giọng nói AI.',
            ),
          ),
        );
      }
      return;
    }

    StreamSubscription<Amplitude>? ampSub;
    Timer? safetyTimer;
    String statusText = '🎙️ Đang lắng nghe ý chính bình luận...';
    bool isProcessing = false;
    String? recordPath;

    Future<void> stopAndProcess(
      StateSetter setModalState,
      BuildContext modalCtx,
    ) async {
      if (isProcessing) return;
      isProcessing = true;

      setModalState(() {
        statusText = '🤖 AI đang viết bình luận giúp bạn...';
      });

      safetyTimer?.cancel();
      ampSub?.cancel();

      try {
        final path = await recorder.stop();
        if (path != null && File(path).existsSync()) {
          final bytes = await File(path).readAsBytes();
          if (bytes.isNotEmpty) {
            final base64Audio = base64Encode(bytes);
            final result = await VoiceCommandService.instance.commentWithAudio(
              base64Audio,
            );

            if (modalCtx.mounted) {
              Navigator.of(modalCtx).pop();
            }

            if (result.isValid && result.content.isNotEmpty) {
              setState(() {
                _commentController.text = result.content;
              });
              SystemSettingsManager.instance.speak(
                'AI đã tạo xong gợi ý bình luận cho bạn.',
              );
            } else if (result.isToxic) {
              if (mounted) {
                AppNotification.showWarning(
                  context,
                  title: 'Nội dung vi phạm',
                  message:
                      'Nội dung vừa nói chứa từ ngữ không phù hợp. Vui lòng thử lại.',
                );
              }
            }
          }
        }
      } catch (e) {
        debugPrint('[AudioScreen] AI Voice comment error: $e');
        if (modalCtx.mounted) {
          Navigator.of(modalCtx).pop();
        }
      } finally {
        await recorder.dispose();
      }
    }

    try {
      await SystemSettingsManager.instance.stopTts();
      await HapticFeedback.heavyImpact();

      final tempDir = await getTemporaryDirectory();
      recordPath =
          '${tempDir.path}/comment_voice_${DateTime.now().millisecondsSinceEpoch}.wav';
    } catch (e) {
      debugPrint('[AudioScreen] Error preparing voice comment recorder: $e');
      await recorder.dispose();
      return;
    }

    if (!mounted) return;

    bool isRecordingStarted = false;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isDismissible: false,
      enableDrag: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (modalContext) {
        return ExcludeSemantics(
          child: StatefulBuilder(
            builder: (context, setModalState) {
              if (!isRecordingStarted) {
                isRecordingStarted = true;
                Future.microtask(() async {
                  await Future.delayed(const Duration(milliseconds: 350));
                  try {
                    await recorder.start(
                      const RecordConfig(
                        encoder: AudioEncoder.wav,
                        sampleRate: 16000,
                        numChannels: 1,
                      ),
                      path: recordPath!,
                    );

                    bool hasSpoken = false;
                    DateTime? lastSpeechTime;

                    ampSub = recorder
                        .onAmplitudeChanged(const Duration(milliseconds: 150))
                        .listen((amp) {
                          if (amp.current > -42.0) {
                            if (!hasSpoken && modalContext.mounted) {
                              setModalState(() {
                                statusText = '🗣️ Đang ghi nhận ý chính...';
                              });
                            }
                            hasSpoken = true;
                            lastSpeechTime = DateTime.now();
                          } else if (hasSpoken && lastSpeechTime != null) {
                            final silenceMs = DateTime.now()
                                .difference(lastSpeechTime!)
                                .inMilliseconds;
                            if (silenceMs >= 1000) {
                              ampSub?.cancel();
                              ampSub = null;
                              stopAndProcess(setModalState, modalContext);
                            }
                          }
                        });

                    safetyTimer = Timer(const Duration(milliseconds: 4500), () {
                      stopAndProcess(setModalState, modalContext);
                    });
                  } catch (e) {
                    debugPrint('[AudioScreen] Error starting recorder: $e');
                  }
                });
              }

              return Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          color: Color(0xFFD97706),
                          size: 24,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'AI Gợi Ý Bình Luận Giọng Nói',
                          style: GoogleFonts.lexend(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF111827),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Container(
                      width: 76,
                      height: 76,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFFFEF3C7),
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x33D97706),
                            blurRadius: 14,
                            spreadRadius: 4,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.graphic_eq_rounded,
                        size: 40,
                        color: Color(0xFFD97706),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      statusText,
                      style: GoogleFonts.lexend(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF111827),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Nói ngắn gọn cảm nghĩ hoặc ý chính của bạn để AI tự hoàn thiện bài viết.',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    TextButton(
                      onPressed: () async {
                        safetyTimer?.cancel();
                        ampSub?.cancel();
                        try {
                          await recorder.stop();
                          await recorder.dispose();
                        } catch (_) {}
                        if (modalContext.mounted) {
                          Navigator.of(modalContext).pop();
                        }
                      },
                      child: Text(
                        'Hủy bỏ',
                        style: GoogleFonts.lexend(
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Future<String> _submitComment({String? overrideContent}) async {
    _commentFocusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();

    final userId = SupabaseService.currentUserId;
    final text = (overrideContent ?? _commentController.text).trim();

    if (_lesson == null || userId == null)
      return 'error:Chưa đăng nhập hoặc chưa chọn bài';
    if (text.isEmpty) return 'empty';
    if (_isSubmittingComment) return 'busy';

    setState(() {
      _isSubmittingComment = true;
    });

    try {
      final isBanned = await _checkCommentBanned(userId);
      if (isBanned) {
        if (mounted) {
          AppNotification.showError(
            context,
            title: 'Tài khoản bị khóa',
            message:
                'Tài khoản của bạn đã bị khóa chức năng bình luận do vi phạm Quy tắc ứng xử.',
          );
        }
        return 'banned_user';
      }

      final bannedWord = ProfanityFilter.findBannedWord(text);
      if (bannedWord != null) {
        _commentFocusNode.unfocus();
        if (mounted) {
          AppNotification.showWarning(
            context,
            title: 'Từ ngữ không phù hợp',
            message:
                'Bình luận chứa từ ngữ không phù hợp ("$bannedWord"). Vui lòng chỉnh sửa lại.',
          );
        }
        return 'banned_word:$bannedWord';
      }

      final parentId = _replyingToComment != null
          ? (_replyingToComment!.parentCommentId ?? _replyingToComment!.id)
          : null;

      final parentCommentAuthorId = _replyingToComment?.userId;

      await SupabaseService.client.from('comments').insert({
        'lesson_id': _lesson!.id,
        'user_id': userId,
        'content': text,
        if (parentId != null) 'parent_comment_id': parentId,
      });

      // Tự động gửi thông báo cho chủ nhân của bình luận gốc
      if (parentId != null &&
          parentCommentAuthorId != null &&
          parentCommentAuthorId != userId) {
        unawaited(
          NotificationService.instance.sendNotification(
            userId: parentCommentAuthorId,
            type: 'comment_reply',
            title: 'Phản hồi bình luận mới',
            body:
                'Có người đã trả lời bình luận của bạn trong bài học "${_lesson!.title}": "$text"',
            data: {'lesson_id': _lesson!.id, 'comment_id': parentId},
          ),
        );
      }

      _commentController.clear();
      _commentFocusNode.unfocus();
      if (parentId != null) {
        _expandedThreadIds.add(parentId);
      }
      _replyingToComment = null;
      await _loadComments();
      return 'success';
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể gửi bình luận: $error')),
        );
      }
      return 'error:$error';
    } finally {
      if (mounted) {
        setState(() {
          _isSubmittingComment = false;
        });
      }
    }
  }

  Future<void> _confirmDeleteOwnComment(String commentId) async {
    // Nếu bàn phím đang bật (người dùng đang gõ dở bình luận), chủ động đóng bàn phím trước
    _commentFocusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();

    HapticFeedback.lightImpact();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            'Xác nhận xóa bình luận',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF111827),
            ),
          ),
          content: Text(
            'Bạn có chắc chắn muốn xóa bình luận này không?',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: const Color(0xFF374151),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                'Hủy',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                'Xóa',
                style: GoogleFonts.inter(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await _deleteOwnComment(commentId);
    }
  }

  Future<void> _deleteOwnComment(String commentId) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) return;

    try {
      bool success = false;

      // 1. Thử gọi RPC delete_own_comment (Bỏ qua vướng mắc RLS PostgREST)
      try {
        await SupabaseService.client.rpc(
          'delete_own_comment',
          params: {'p_comment_id': commentId},
        );
        success = true;
      } catch (rpcErr1) {
        debugPrint('RPC delete_own_comment fallback: $rpcErr1');
        try {
          await SupabaseService.client.rpc(
            'delete_comment',
            params: {'p_comment_id': commentId},
          );
          success = true;
        } catch (rpcErr2) {
          debugPrint('RPC delete_comment fallback: $rpcErr2');
        }
      }

      // 2. Nếu RPC chưa có trên Supabase, thực hiện lệnh UPDATE trực tiếp
      if (!success) {
        await SupabaseService.client
            .from('comments')
            .update({'is_deleted': true})
            .eq('id', commentId)
            .eq('user_id', userId);
      }

      if (!mounted) return;
      AppNotification.showSuccess(
        context,
        title: 'Xóa bình luận',
        message: 'Đã xóa bình luận của bạn thành công.',
      );

      await _loadComments();
    } catch (error) {
      if (!mounted) return;
      AppNotification.showError(
        context,
        title: 'Lỗi xóa bình luận',
        message: 'Không thể xóa bình luận: $error',
      );
    }
  }

  Future<void> _showReportCommentModal(CommentModel comment) async {
    // Nếu bàn phím đang bật (người dùng đang gõ dở bình luận), chủ động đóng bàn phím trước
    _commentFocusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();

    final userId = SupabaseService.currentUserId;
    if (userId == null) {
      AppNotification.showInfo(
        context,
        title: 'Yêu cầu đăng nhập',
        message: 'Vui lòng đăng nhập để báo cáo vi phạm.',
      );
      return;
    }

    HapticFeedback.lightImpact();

    final reasons = [
      'Xúc phạm người khiếm thị / mỉa mai khuyết tật',
      'Ngôn từ thù hằn / đồi trụy / khiêu dâm',
      'Spam / Quảng cáo cờ bạc / Lừa đảo',
      'Xúc phạm danh dự / quấy rối cá nhân',
      'Nội dung không phù hợp khác',
    ];

    String selectedReason = reasons.first;

    AudioScreenWidget.activeGetReportReasonsHandler = () => reasons;
    AudioScreenWidget.activeSubmitActiveReportHandler =
        ({reasonIndex, reasonText}) async {
          String targetReason = selectedReason;
          if (reasonIndex != null &&
              reasonIndex >= 1 &&
              reasonIndex <= reasons.length) {
            targetReason = reasons[reasonIndex - 1];
          } else if (reasonText != null && reasonText.isNotEmpty) {
            final q = reasonText.toLowerCase().trim();
            for (final r in reasons) {
              if (r.toLowerCase().contains(q)) {
                targetReason = r;
                break;
              }
            }
          }
          if (_reportModalContext != null && _reportModalContext!.mounted) {
            try {
              Navigator.of(_reportModalContext!).pop();
            } catch (_) {}
          }
          _reportModalContext = null;
          final resStatus = await _submitCommentReportWithStatus(
            comment.id,
            targetReason,
          );
          return {'status': resStatus, 'reason': targetReason};
        };

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (modalContext) {
        _reportModalContext = modalContext;
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Semantics(
                    header: true,
                    label: 'Báo cáo bình luận vi phạm',
                    child: Text(
                      'Báo cáo bình luận vi phạm',
                      style: GoogleFonts.inter(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF111827),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Bình luận: "${comment.content}"',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const Divider(height: 24),
                  Text(
                    'Chọn lý do báo cáo:',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF111827),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Column(
                    children: reasons.map((reason) {
                      final isSelected = selectedReason == reason;
                      return RadioListTile<String>(
                        value: reason,
                        groupValue: selectedReason,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          reason,
                          style: GoogleFonts.inter(
                            fontSize: 13.5,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: const Color(0xFF111827),
                          ),
                        ),
                        activeColor: const Color(0xFFD97706),
                        onChanged: (val) {
                          if (val != null) {
                            setModalState(() {
                              selectedReason = val;
                            });
                          }
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            _reportModalContext = null;
                            Navigator.of(modalContext).pop();
                          },
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            'Hủy',
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFACC15),
                            foregroundColor: const Color(0xFF111827),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () async {
                            _reportModalContext = null;
                            Navigator.of(modalContext).pop();
                            await _submitCommentReport(
                              comment.id,
                              selectedReason,
                            );
                          },
                          child: Text(
                            'Gửi báo cáo',
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  // Đệm dưới 110px để không bị nút AI Voice che khuất
                  const SizedBox(height: 110),
                ],
              ),
            );
          },
        );
      },
    ).then((_) {
      _reportModalContext = null;
      AudioScreenWidget.activeGetReportReasonsHandler = null;
      AudioScreenWidget.activeSubmitActiveReportHandler = null;
    });
  }

  Future<String> _submitCommentReportWithStatus(
    String commentId,
    String reason,
  ) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) return 'unauthenticated';

    try {
      final inserted = await SupabaseService.client
          .from('comment_reports')
          .insert({
            'comment_id': commentId,
            'reporter_id': userId,
            'reason': reason,
          })
          .select('id')
          .single();

      final reportId = inserted['id'] as String?;

      if (mounted) {
        AppNotification.showSuccess(
          context,
          title: 'Báo cáo vi phạm',
          message: 'Đã gửi báo cáo vi phạm thành công. Cảm ơn bạn đã phản hồi!',
        );
      }

      if (reportId != null) {
        unawaited(_triggerAutoModeration(reportId));
      }
      return 'success';
    } catch (e) {
      final errStr = e.toString();
      if (errStr.contains('23505') ||
          errStr.contains('unique constraint') ||
          errStr.contains('comment_reports_comment_reporter_unique')) {
        if (mounted) {
          AppNotification.showInfo(
            context,
            title: 'Thông báo',
            message: 'Bạn đã báo cáo bình luận này trước đó.',
          );
        }
        return 'already_reported';
      } else {
        if (mounted) {
          AppNotification.showError(
            context,
            title: 'Gửi báo cáo thất bại',
            message: '$e',
          );
        }
        return 'error';
      }
    }
  }

  Future<void> _submitCommentReport(String commentId, String reason) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) return;

    try {
      final inserted = await SupabaseService.client
          .from('comment_reports')
          .insert({
            'comment_id': commentId,
            'reporter_id': userId,
            'reason': reason,
          })
          .select('id')
          .single();

      final reportId = inserted['id'] as String?;

      if (!mounted) return;
      AppNotification.showSuccess(
        context,
        title: 'Báo cáo vi phạm',
        message: 'Đã gửi báo cáo vi phạm thành công. Cảm ơn bạn đã phản hồi!',
      );

      if (reportId != null) {
        unawaited(_triggerAutoModeration(reportId));
      }
    } catch (e) {
      final errStr = e.toString();
      if (errStr.contains('23505') ||
          errStr.contains('unique constraint') ||
          errStr.contains('comment_reports_comment_reporter_unique')) {
        if (!mounted) return;
        AppNotification.showInfo(
          context,
          title: 'Thông báo',
          message: 'Bạn đã báo cáo bình luận này trước đó.',
        );
      } else {
        if (!mounted) return;
        AppNotification.showError(
          context,
          title: 'Gửi báo cáo thất bại',
          message: '$e',
        );
      }
    }
  }

  Future<void> _showReportAudioModal() async {
    if (_lesson == null) return;
    final wasPlaying = GlobalAudioController.instance.isPlaying;
    if (wasPlaying) {
      GlobalAudioController.instance.pause();
    }
    await ReportAudioDialog.show(
      context,
      lessonId: _lesson!.id,
      lessonTitle: _lesson!.title,
    );
    if (wasPlaying) {
      GlobalAudioController.instance.play();
    }
  }

  Future<void> _triggerAutoModeration(String reportId) async {
    try {
      final uris = [
        Uri.parse('http://10.0.2.2:3000/api/reports/process-comment-report'),
        Uri.parse('http://127.0.0.1:3000/api/reports/process-comment-report'),
      ];

      for (final uri in uris) {
        try {
          final res = await http
              .post(
                uri,
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({'reportId': reportId}),
              )
              .timeout(const Duration(seconds: 2));
          if (res.statusCode == 200) break;
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('Trigger auto moderation error: $e');
    }
  }

  List<_CommentThread> _buildCommentThreads(List<CommentModel> comments) {
    final byId = <String, CommentModel>{};
    final repliesByParent = <String, List<CommentModel>>{};
    final topLevel = <CommentModel>[];

    for (final comment in comments) {
      byId[comment.id] = comment;
    }

    for (final comment in comments) {
      final parentId = comment.parentCommentId;
      if (parentId == null || parentId.isEmpty || !byId.containsKey(parentId)) {
        topLevel.add(comment);
      } else {
        repliesByParent
            .putIfAbsent(parentId, () => <CommentModel>[])
            .add(comment);
      }
    }

    topLevel.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final threads = <_CommentThread>[];
    for (final parent in topLevel) {
      final replies = repliesByParent[parent.id] ?? <CommentModel>[];
      replies.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      threads.add(_CommentThread(parent: parent, replies: replies));
    }
    return threads;
  }

  Future<void> _loadRelatedLessons() async {
    if (_lesson == null) return;

    setState(() {
      _isLoadingRelated = true;
    });

    // 1. Kiểm tra xem bài audio hiện tại có thuộc Lộ trình Cộng đồng nào không
    try {
      final missionRes = await SupabaseService.client
          .from('community_missions')
          .select('roadmap_id, step_order')
          .eq('lesson_id', _lesson!.id)
          .maybeSingle();

      if (missionRes != null) {
        final roadmapId = missionRes['roadmap_id'].toString();
        final currentOrder = missionRes['step_order'] as int? ?? 0;

        final nextMissionsRes = await SupabaseService.client
            .from('community_missions')
            .select(
              'lesson_id, step_order, lessons(*, profiles!lessons_creator_id_fkey(full_name, avatar_url))',
            )
            .eq('roadmap_id', roadmapId)
            .gt('step_order', currentOrder)
            .order('step_order', ascending: true);

        final roadmapNextLessons = <LessonModel>[];
        for (final m in (nextMissionsRes as List)) {
          dynamic lData = m['lessons'];
          if (lData is List && lData.isNotEmpty) {
            lData = lData.first;
          }
          if (lData is Map<String, dynamic> && lData['id'] != null) {
            roadmapNextLessons.add(
              LessonModel.fromJson(Map<String, dynamic>.from(lData)),
            );
          }
        }

        if (mounted) {
          setState(() {
            _relatedLessons = roadmapNextLessons;
            _isLoadingRelated = false;
          });
          return; // HOÀN TOÀN CHỈ HIỂN THỊ CÁC BÀI TIẾP THEO TRONG LỘ TRÌNH CỘNG ĐỒNG
        }
      }
    } catch (e) {
      debugPrint('Error loading community roadmap next lessons: $e');
    }

    if (mounted) {
      setState(() {
        _isLoadingRelated = true;
        _relatedLessons = <LessonModel>[];
      });
    }

    try {
      final topicId = int.tryParse(_lesson!.topicId);
      if (topicId == null) {
        if (mounted) setState(() => _isLoadingRelated = false);
        return;
      }

      final requestId = ++_recommendRequestSeq;
      final excludeList = _recentTopicIds.where((id) => id != topicId).toList();
      final payload = {
        'source_topic_id': topicId,
        'top_k': 8,
        'exclude_ids': excludeList,
        'diversity_method': 'softmax',
        'temperature': 0.08,
      };

      final topicIds = <int>[];

      // Gửi yêu cầu dự đoán trực tiếp đến Mô hình Random Forest ML trên FastAPI
      final response = await _postPredictWithFallback(
        requestId: requestId,
        payload: payload,
      );
      if (response == null || response.statusCode != 200) {
        if (mounted) setState(() => _isLoadingRelated = false);
        return;
      }

      try {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final recommendations =
            data['recommendations'] as List<dynamic>? ?? <dynamic>[];
        for (final item in recommendations) {
          if (item is Map && item['topic_id'] is num) {
            topicIds.add((item['topic_id'] as num).toInt());
          }
        }
      } catch (e) {
        debugPrint('[AudioScreen][RandomForest] Parse error: $e');
      }

      if (topicIds.isEmpty) {
        if (mounted) setState(() => _isLoadingRelated = false);
        return;
      }

      debugPrint('[AudioScreen][RandomForest] 🌲 ML Random Forest trả về danh sách chủ đề: $topicIds');

      final lessonsResponse = await SupabaseService.client
          .from('lessons')
          .select(
            'id, title, description, audio_url, duration_seconds, topic_id, creator_id, is_approved, is_hidden, is_community_only, is_seek_disabled, listen_count, avg_rating, rating_count, created_at, updated_at, profiles!lessons_creator_id_fkey(full_name, avatar_url), topics(name)',
          )
          .filter('topic_id', 'in', '(${topicIds.join(',')})')
          .eq('is_approved', true)
          .eq('is_hidden', false)
          .neq('is_community_only', true)
          .neq('id', _lesson!.id)
          .order('created_at', ascending: false)
          .limit(15)
          .timeout(const Duration(milliseconds: 5000));

      final lessons = (lessonsResponse as List)
          .map((item) => LessonModel.fromJson(Map<String, dynamic>.from(item)))
          .where(
            (lesson) => lesson.id != _lesson!.id && !lesson.isCommunityOnly,
          )
          .toList();

      if (!mounted) return;
      setState(() {
        _relatedLessons = lessons;
        _isLoadingRelated = false;
      });
      debugPrint('[AudioScreen][RandomForest] ✅ Đã nạp thành công ${_relatedLessons.length} bài học gợi ý từ Random Forest');
    } catch (error) {
      debugPrint('[AudioScreen][RandomForest] Lỗi nạp bài học gợi ý: $error');
    } finally {
      if (mounted && _isLoadingRelated) {
        setState(() {
          _isLoadingRelated = false;
        });
      }
    }
  }

  List<Uri> _predictUris() {
    final defined = _fastApiUrlDefine.trim();
    final baseUrl = defined.endsWith('/')
        ? defined.substring(0, defined.length - 1)
        : defined;
    final fullUrl = baseUrl.endsWith('/predict')
        ? baseUrl
        : '$baseUrl/predict';
    return [Uri.parse(fullUrl)];
  }

  Future<http.Response?> _postPredictWithFallback({
    required int requestId,
    required Map<String, dynamic> payload,
  }) async {
    final uris = _predictUris();
    Object? lastError;

    for (final uri in uris) {
      try {
        final stopwatch = Stopwatch()..start();
        debugPrint(
          '🚀 [AudioScreen][FastAPI] Đang gửi yêu cầu gợi ý ML -> POST $uri (payload: $payload)',
        );
        final response = await http
            .post(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(payload),
            )
            .timeout(_recommendTimeout);
        stopwatch.stop();
        debugPrint(
          '⏱️ [AudioScreen][FastAPI] Nhận phản hồi từ FastAPI sau ${stopwatch.elapsedMilliseconds}ms: status=${response.statusCode}',
        );

        if (response.statusCode == 200) {
          return response;
        }
      } catch (error) {
        lastError = error;
        debugPrint('[AudioScreen][Recommend][$requestId] !! $uri error=$error');
      }
    }

    debugPrint(
      '[AudioScreen][Recommend][$requestId] All endpoints failed. '
      'If testing on Android real device, run `adb reverse tcp:8000 tcp:8000` '
      'or start FastAPI with `uvicorn main:app --host 0.0.0.0 --port 8000 --reload` '
      'then set --dart-define FASTAPI_URL=http://<PC_LAN_IP>:8000 . '
      'lastError=$lastError',
    );
    return null;
  }



  Future<void> _saveCurrentProgress({bool completed = false}) async {
    if (_lesson == null) return;

    final userId = SupabaseService.currentUserId;
    if (userId == null) return;

    final lastPosition = _position.inSeconds;
    final durationSeconds = _duration.inSeconds;

    final bool isCompleted =
        completed ||
        _isCompleted ||
        (durationSeconds > 0 && lastPosition >= durationSeconds - 2);

    // Nếu bài học đã nghe hết -> reset vị trí lưu trong RAM về 0 để mở lại sẽ phát từ đầu
    final savedSecs = isCompleted ? 0 : math.max(lastPosition, 0);
    _savedPositions[_currentLessonId] = Duration(seconds: savedSecs);

    final nowStr = DateTime.now().toUtc().toIso8601String();
    try {
      await SupabaseService.client.from('listening_history').upsert({
        'user_id': userId,
        'lesson_id': _lesson!.id,
        'listened_duration_seconds': math.max(lastPosition, 0),
        'last_position_seconds': savedSecs,
        'completed': isCompleted,
        'listened_at': nowStr,
      }, onConflict: 'user_id,lesson_id');
    } catch (e) {
      debugPrint(
        '[AudioScreen] Upsert listening_history error, trying fallback update: $e',
      );
      try {
        final existing = await SupabaseService.client
            .from('listening_history')
            .select('id')
            .eq('user_id', userId)
            .eq('lesson_id', _lesson!.id)
            .maybeSingle();

        if (existing != null) {
          await SupabaseService.client
              .from('listening_history')
              .update({
                'listened_duration_seconds': math.max(lastPosition, 0),
                'last_position_seconds': savedSecs,
                'completed': isCompleted,
                'listened_at': nowStr,
              })
              .eq('id', existing['id']);
        } else {
          await SupabaseService.client.from('listening_history').insert({
            'user_id': userId,
            'lesson_id': _lesson!.id,
            'listened_duration_seconds': math.max(lastPosition, 0),
            'last_position_seconds': savedSecs,
            'completed': isCompleted,
            'listened_at': nowStr,
          });
        }
      } catch (e2) {
        debugPrint('[AudioScreen] Fallback listening_history failed: $e2');
      }
    }

    // Đẩy dữ liệu vào user_interaction_logs
    final listenedSecs = math.max(lastPosition, 0);
    final ratio = durationSeconds > 0 ? (listenedSecs / durationSeconds) : 0.0;
    final currentTopicId = int.tryParse(_lesson!.topicId) ?? 1;

    InteractionTracker.instance.updateCurrentPlaybackProgress(
      lessonId: _lesson!.id,
      listenedSeconds: listenedSecs,
      totalSeconds: durationSeconds,
    );

    unawaited(
      InteractionTracker.instance.logListen(
        lessonId: _lesson!.id,
        topicId: currentTopicId,
        topicName: _lesson!.topicName,
        listenedSeconds: listenedSecs,
        completionRatio: ratio,
        playbackSpeed: _playbackSpeed,
      ),
    );

    if (isCompleted) {
      unawaited(
        InteractionTracker.instance.logComplete(
          lessonId: _lesson!.id,
          topicId: currentTopicId,
          topicName: _lesson!.topicName,
          totalSeconds: durationSeconds,
        ),
      );
    }

    // Điểm XP mùa giải chỉ dành riêng cho bài học Cộng đồng (community_audio_screen.dart), audio thông thường không cộng XP.
  }

  Future<void> _togglePlayPause() async {
    final isEnded =
        _isCompleted ||
        _audioPlayer.processingState == ProcessingState.completed ||
        (_duration > Duration.zero && _position >= _duration);

    if (isEnded) {
      await _audioPlayer.seek(Duration.zero);
      if (mounted) {
        setState(() {
          _isCompleted = false;
          _position = Duration.zero;
        });
      }
      unawaited(_audioPlayer.play());
      SemanticsService.announce(
        'Đang phát lại audio từ đầu.',
        TextDirection.ltr,
      );
      return;
    }

    if (_audioPlayer.playing) {
      await _audioPlayer.pause();
      await _saveCurrentProgress();
      return;
    }
    unawaited(_audioPlayer.play());
  }

  Future<void> _seekBySeconds(int offset) async {
    if (_lesson?.isSeekDisabled == true) {
      HapticFeedback.vibrate();
      const msg = 'Audio này không cho phép tua.';
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(msg),
          backgroundColor: Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
      SemanticsService.announce(msg, TextDirection.ltr);
      return;
    }
    final target = _position + Duration(seconds: offset);
    final maxSeconds = _duration.inSeconds > 0 ? _duration.inSeconds : 0;
    final clampedSeconds = target.inSeconds.clamp(0, maxSeconds).toInt();
    await _audioPlayer.seek(Duration(seconds: clampedSeconds));
  }

  Future<void> _goToPreviousAudio() async {
    if (_historyIndex > 0) {
      await _saveCurrentProgress();
      _historyIndex -= 1;

      final targetLessonId = _lessonHistory[_historyIndex];
      await _loadLessonById(
        targetLessonId,
        restoreFromSession: true,
        addToHistory: false,
        autoPlay: true,
      );
      return;
    }

    // Nếu không có lịch sử cục bộ, ta dùng "đường tà đạo": truy xuất từ Supabase listening_history
    final userId = SupabaseService.currentUserId;
    if (userId == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không có audio trước đó trong phiên nghe.'),
        ),
      );
      return;
    }

    try {
      // Lấy danh sách lịch sử nghe gần nhất
      final response = await SupabaseService.client
          .from('listening_history')
          .select('lesson_id')
          .eq('user_id', userId)
          .order('listened_at', ascending: false)
          .limit(10); // Lấy 10 bài gần nhất

      final historyList = response as List;
      // Tìm vị trí bài hiện tại trong mảng lịch sử (nếu có)
      int currentIndexInHistory = -1;
      for (int i = 0; i < historyList.length; i++) {
        if (historyList[i]['lesson_id'] == _lesson?.id) {
          currentIndexInHistory = i;
          break;
        }
      }

      // Bài trước đó trong thời gian sẽ nằm ở vị trí i + 1 (vì order descending)
      if (currentIndexInHistory != -1 &&
          currentIndexInHistory + 1 < historyList.length) {
        final targetLessonId =
            historyList[currentIndexInHistory + 1]['lesson_id'];
        await _saveCurrentProgress();
        await _loadLessonById(
          targetLessonId,
          restoreFromSession: true,
          addToHistory: true, // Thêm vào lịch sử cục bộ
          autoPlay: true,
        );
        return;
      } else if (currentIndexInHistory == -1 && historyList.isNotEmpty) {
        // Nếu bài hiện tại không có trong top 10 (hiếm khi), hoặc bị xoá, lấy bài gần nhất
        final targetLessonId = historyList[0]['lesson_id'];
        if (targetLessonId != _lesson?.id) {
          await _saveCurrentProgress();
          await _loadLessonById(
            targetLessonId,
            restoreFromSession: true,
            addToHistory: true,
            autoPlay: true,
          );
          return;
        }
      }
    } catch (error) {
      debugPrint('Error fetching previous audio from Supabase: $error');
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Không có audio trước đó trong lịch sử.')),
    );
  }

  Future<void> _goToNextAudio() async {
    if (_historyIndex < _lessonHistory.length - 1) {
      await _saveCurrentProgress();
      _historyIndex += 1;
      final targetLessonId = _lessonHistory[_historyIndex];
      await _loadLessonById(
        targetLessonId,
        restoreFromSession: true,
        addToHistory: false,
        autoPlay: true,
      );
      return;
    }

    if (_relatedLessons.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không có audio tiếp theo để phát.')),
      );
      return;
    }

    await _openRelatedLesson(_relatedLessons.first.id);
  }

  Future<void> _openRelatedLesson(
    String lessonId, [
    LessonModel? preloadedLesson,
  ]) async {
    if (_lesson?.id == lessonId) return;

    unawaited(_saveCurrentProgress());
    _pushToHistory(lessonId);

    final resolvedPreload = preloadedLesson ??
        _relatedLessons.where((l) => l.id == lessonId).firstOrNull;

    await _loadLessonById(
      lessonId,
      restoreFromSession: false,
      addToHistory: false,
      autoPlay: true,
      preloaded: resolvedPreload,
    );
  }

  String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  String _formatRelativeTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inDays > 0) return '${diff.inDays} ngày';
    if (diff.inHours > 0) return '${diff.inHours} giờ';
    if (diff.inMinutes > 0) return '${diff.inMinutes} phút';
    return '${math.max(diff.inSeconds, 1)} giây';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Stack(
      children: [
        Scaffold(
          backgroundColor: const Color(0xFFF3F1FA),
          appBar: AppBar(
            backgroundColor: _primaryBlue,
            leading: IconButton(
              icon: const Icon(
                Icons.arrow_back_rounded,
                color: Color(0xFF111827),
              ),
              onPressed: () => Navigator.of(context).pop(),
              tooltip: 'Quay lại',
            ),
            title: Text(
              'Đang phát audio',
              style: GoogleFonts.inter(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF111827),
              ),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.flag_outlined, color: Color(0xFF111827)),
                tooltip: 'Báo cáo vi phạm',
                onPressed: _showReportAudioModal,
              ),
            ],
          ),
          body: SafeArea(
            child: _isLoading
                ? const _AudioScreenSkeleton()
                : _errorMessage != null
                ? _buildErrorView(_errorMessage!)
                : _lesson == null
                ? _buildErrorView('Không tìm thấy dữ liệu audio.')
                : Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 8,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildPlayerCard(theme),
                              const SizedBox(height: 8),
                              _buildMetaAndActions(theme),
                              const SizedBox(height: 8),
                              _buildTabs(theme),
                            ],
                          ),
                        ),
                      ),
                      Semantics(
                        container: true,
                        liveRegion: true,
                        label: _currentTabIndex == 0
                            ? 'Đang ở tab Bình luận'
                            : 'Đang ở tab Gợi ý',
                        child: const SizedBox.shrink(),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  void _showSpeedSelectionModal() {
    HapticFeedback.mediumImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isDismissible: true,
      enableDrag: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Tốc độ phát audio',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF111827),
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Mức tốc độ phát (bao gồm 2.5x và 3.0x)
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0].map((
                      speed,
                    ) {
                      final isSelected = (_playbackSpeed - speed).abs() < 0.01;
                      return ChoiceChip(
                        label: Text('${speed}x'),
                        selected: isSelected,
                        selectedColor: const Color(0xFFFACC15),
                        backgroundColor: const Color(0xFFF3F4F6),
                        labelStyle: GoogleFonts.inter(
                          fontWeight: isSelected
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: const Color(0xFF111827),
                        ),
                        onSelected: (_) async {
                          _playbackSpeed = speed;
                          await _audioPlayer.setSpeed(_playbackSpeed);
                          HapticFeedback.mediumImpact();
                          setModalState(() {});
                          if (mounted) setState(() {});
                          SemanticsService.announce(
                            'Đã đổi tốc độ phát sang ${speed}x',
                            TextDirection.ltr,
                          );
                        },
                      );
                    }).toList(),
                  ),
                  // Đệm dưới rộng rãi (120px) để không bị nút AI Voice che khuất
                  const SizedBox(height: 120),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildErrorView(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
    );
  }

  Widget _buildPlayerCard(ThemeData theme) {
    final descText = _lesson?.description?.trim() ?? '';
    final hasLongDesc = descText.length > 80;

    return Semantics(
      container: true,
      label: 'Trình phát audio bài học ${_lesson?.title ?? ""}',
      child: Card(
        color: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Tiêu đề bài học cỡ lớn
              Text(
                _lesson?.title ?? '',
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF111827),
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 6),

              // Chỉ số lượt nghe & lượt thích & Thưởng XP
              Builder(
                builder: (context) {
                  return Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.headphones_rounded,
                              size: 14,
                              color: Color(0xFFD97706),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$_listenCount lượt nghe',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFFD97706),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.favorite_rounded,
                              size: 14,
                              color: Color(0xFFDC2626),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$_likeCount lượt thích',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFFDC2626),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),

              // Mô tả audio hiển thị NGAY DƯỚI tiêu đề (có xử lý thu gọn/đọc thêm)
              if (descText.isNotEmpty) ...[
                const SizedBox(height: 6),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      descText,
                      maxLines: _isDescriptionExpanded ? 10 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: const Color(0xFF4B5563),
                        height: 1.35,
                      ),
                    ),
                    if (hasLongDesc)
                      InkWell(
                        onTap: () {
                          setState(() {
                            _isDescriptionExpanded = !_isDescriptionExpanded;
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            _isDescriptionExpanded
                                ? 'Thu gọn mô tả'
                                : 'Đọc thêm mô tả',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFFD97706),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),

              // Hàng thông tin kênh phát & Nút theo dõi rút gọn
              Row(
                children: [
                  InkWell(
                    onTap: _openCreatorChannel,
                    borderRadius: BorderRadius.circular(20),
                    child: CircleAvatar(
                      radius: 20,
                      backgroundColor: const Color(
                        0xFFFACC15,
                      ).withValues(alpha: 0.2),
                      backgroundImage:
                          _lesson?.creatorAvatarUrl?.isNotEmpty == true
                          ? NetworkImage(_lesson!.creatorAvatarUrl!)
                          : null,
                      child: _lesson?.creatorAvatarUrl?.isNotEmpty == true
                          ? null
                          : Text(
                              (_lesson?.creatorName?.trim().isNotEmpty == true
                                      ? _lesson!.creatorName!
                                      : 'K')
                                  .characters
                                  .first
                                  .toUpperCase(),
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF111827),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: _openCreatorChannel,
                      borderRadius: BorderRadius.circular(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _lesson?.creatorName ?? 'Kênh chưa rõ',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF111827),
                            ),
                          ),
                          Text(
                            '$_followerCount người theo dõi',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (SupabaseService.currentUserId != null &&
                      SupabaseService.currentUserId != _lesson?.creatorId)
                    Semantics(
                      button: true,
                      label: _isFollowingCreator
                          ? 'Bỏ Follow kênh'
                          : 'Follow kênh',
                      child: TextButton.icon(
                        onPressed: _isFollowLoading
                            ? null
                            : _toggleFollowCreator,
                        icon: _isFollowLoading
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(
                                _isFollowingCreator
                                    ? Icons.check_circle_rounded
                                    : Icons.person_add_alt_1_rounded,
                                size: 18,
                                color: _isFollowingCreator
                                    ? Colors.grey.shade700
                                    : const Color(0xFF111827),
                              ),
                        label: Text(
                          _isFollowingCreator ? 'Đang Follow' : 'Follow',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: _isFollowingCreator
                                ? Colors.grey.shade700
                                : const Color(0xFF111827),
                          ),
                        ),
                        style: TextButton.styleFrom(
                          backgroundColor: _isFollowingCreator
                              ? const Color(0xFFF3F4F6)
                              : const Color(0xFFFACC15),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),

              if (_isCommunityRequired)
                _buildCommunityLockOverlay()
              else ...[
                if (_lesson?.isSeekDisabled == true || widget.isSeekDisabled)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.amber.shade400),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.lock_clock,
                          size: 14,
                          color: Color(0xFFD97706),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '🚫 Audio này không thể tua',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFD97706),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Thanh Slider tua audio chuẩn Trợ năng (dùng StreamBuilder để tránh giật lag)
                StreamBuilder<Duration>(
                  stream: _audioPlayer.positionStream,
                  initialData: _position,
                  builder: (context, snapshot) {
                    final currentPos = snapshot.data ?? Duration.zero;
                    final durationSeconds = _duration.inSeconds;
                    final positionSeconds = currentPos.inSeconds.clamp(
                      0,
                      durationSeconds > 0 ? durationSeconds : 0,
                    );

                    final isSeekable =
                        durationSeconds > 0 &&
                        !(_lesson?.isSeekDisabled ?? false);

                    return Column(
                      children: [
                        Semantics(
                          slider: true,
                          value:
                              '${formatDurationSpoken(currentPos.inSeconds)} trên ${formatDurationSpoken(_duration.inSeconds)}',
                          hint: isSeekable
                              ? 'Vuốt lên hoặc xuống để tua bài học'
                              : 'Bài học không cho phép tua',
                          child: SliderTheme(
                            data: SliderThemeData(
                              trackHeight: 6,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 10,
                              ),
                              activeTrackColor: const Color(0xFFFACC15),
                              inactiveTrackColor: const Color(0xFFE5E7EB),
                              thumbColor: isSeekable
                                  ? const Color(0xFF111827)
                                  : Colors.grey,
                            ),
                            child: Slider(
                              value: positionSeconds.toDouble(),
                              min: 0,
                              max: durationSeconds > 0
                                  ? durationSeconds.toDouble()
                                  : 1,
                              onChanged: isSeekable
                                  ? (value) async {
                                      await _audioPlayer.seek(
                                        Duration(seconds: value.toInt()),
                                      );
                                    }
                                  : null,
                            ),
                          ),
                        ),
                        ExcludeSemantics(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _formatDuration(currentPos),
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF374151),
                                  ),
                                ),
                                Text(
                                  _formatDuration(_duration),
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF374151),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 14),

                // Hàng nút điều khiển nghe nhạc cỡ lớn rộng rãi, khoảng cách thoáng
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildControlButton(
                      icon: Icons.skip_previous_rounded,
                      semanticLabel: 'Audio trước đó',
                      buttonSize: 44,
                      iconSize: 24,
                      onPressed: _goToPreviousAudio,
                    ),
                    _buildControlButton(
                      icon: Icons.replay_10_rounded,
                      semanticLabel: 'Tua lùi 10 giây',
                      buttonSize: 44,
                      iconSize: 24,
                      onPressed: () => _seekBySeconds(-10),
                    ),
                    Builder(
                      builder: (context) {
                        final isEnded =
                            _isCompleted ||
                            _audioPlayer.processingState ==
                                ProcessingState.completed ||
                            (_duration > Duration.zero &&
                                _position >= _duration);
                        return _buildControlButton(
                          icon: isEnded
                              ? Icons.replay_rounded
                              : (_isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded),
                          semanticLabel: isEnded
                              ? 'Phát lại audio từ đầu'
                              : (_isPlaying
                                    ? 'Tạm dừng phát audio'
                                    : 'Bắt đầu phát audio'),
                          buttonSize: 64,
                          iconSize: 38,
                          fillColor: const Color(0xFFFACC15),
                          onPressed: _togglePlayPause,
                        );
                      },
                    ),
                    _buildControlButton(
                      icon: Icons.forward_10_rounded,
                      semanticLabel: widget.isSeekDisabled
                          ? 'Audio này không cho phép tua'
                          : 'Tua tới 10 giây',
                      buttonSize: 44,
                      iconSize: 24,
                      onPressed: widget.isSeekDisabled
                          ? () async {
                              SemanticsService.announce(
                                'Audio này không cho phép tua.',
                                TextDirection.ltr,
                              );
                              await HapticFeedback.vibrate();
                            }
                          : () async => _seekBySeconds(10),
                    ),
                    _buildControlButton(
                      icon: Icons.skip_next_rounded,
                      semanticLabel: 'Audio tiếp theo',
                      buttonSize: 44,
                      iconSize: 24,
                      onPressed: _goToNextAudio,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCommunityLockOverlay() {
    final comm = _communityForAccess;
    final commName = comm?.name ?? 'Cộng đồng';

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF0C0A1C),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFACC15), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Colors.black38,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFFACC15).withValues(alpha: 0.2),
              border: Border.all(color: const Color(0xFFFACC15), width: 1.5),
            ),
            child: const Center(
              child: Icon(
                Icons.lock_rounded,
                color: Color(0xFFFACC15),
                size: 28,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'NỘI DUNG DÀNH RIÊNG CHO HỘI VIÊN',
            style: GoogleFonts.lexend(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: const Color(0xFFFACC15),
              letterSpacing: 1.0,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'Bài học này thuộc về Cộng đồng "$commName". Vui lòng gia nhập Cộng đồng để mở khóa phát audio bài học.',
            style: GoogleFonts.lexend(
              fontSize: 13.5,
              color: Colors.white,
              height: 1.35,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _handleJoinCommunityFromAudioScreen,
              icon: const Icon(
                Icons.group_add_rounded,
                color: Colors.black,
                size: 20,
              ),
              label: Text(
                '👥 Gia nhập Cộng đồng ngay',
                style: GoogleFonts.lexend(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFACC15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 2,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required String semanticLabel,
    required Future<void> Function() onPressed,
    double buttonSize = 44,
    double iconSize = 24,
    Color fillColor = const Color(0xFFFACC15),
  }) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: SizedBox(
        width: buttonSize,
        height: buttonSize,
        child: Material(
          color: fillColor,
          borderRadius: BorderRadius.circular(buttonSize / 2),
          elevation: 2,
          child: InkWell(
            borderRadius: BorderRadius.circular(buttonSize / 2),
            onTap: () {
              HapticFeedback.lightImpact();
              onPressed();
            },
            child: Icon(icon, color: const Color(0xFF111827), size: iconSize),
          ),
        ),
      ),
    );
  }

  /// Thanh công cụ thao tác nhanh (Action Toolbar) — Hiển thị trọn vẹn 3 nút không bị khuất
  Widget _buildMetaAndActions(ThemeData theme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E3ED)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          // Nút Yêu thích
          Semantics(
            button: true,
            label: _isFavorite
                ? 'Đã yêu thích bài học này'
                : 'Yêu thích bài học này',
            child: TextButton.icon(
              onPressed: _favoritePlaylistId == null ? null : _toggleFavorite,
              icon: Icon(
                _isFavorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: _isFavorite ? Colors.red : const Color(0xFF111827),
                size: 22,
              ),
              label: Text(
                _isFavorite ? 'Đã thích' : 'Yêu thích',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF111827),
                ),
              ),
            ),
          ),

          // Nút Lưu Playlist
          Semantics(
            button: true,
            label: _isSavedInAnyPlaylist
                ? 'Đã lưu vào danh sách phát'
                : 'Thêm vào danh sách phát khác',
            child: TextButton.icon(
              onPressed: _showAddToPlaylistModal,
              icon: Icon(
                _isSavedInAnyPlaylist
                    ? Icons.bookmark_rounded
                    : Icons.playlist_add_rounded,
                color: _isSavedInAnyPlaylist
                    ? const Color(0xFFD97706)
                    : const Color(0xFF111827),
                size: 22,
              ),
              label: Text(
                _isSavedInAnyPlaylist ? 'Đã lưu' : 'Lưu',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _isSavedInAnyPlaylist
                      ? const Color(0xFFD97706)
                      : const Color(0xFF111827),
                ),
              ),
            ),
          ),

          // Nút Tốc độ phát
          Semantics(
            button: true,
            label: 'Tốc độ phát ${_playbackSpeed}x',
            child: TextButton.icon(
              onPressed: _showSpeedSelectionModal,
              icon: const Icon(
                Icons.speed_rounded,
                color: Color(0xFF111827),
                size: 22,
              ),
              label: Text(
                '${_playbackSpeed}x',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF111827),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabs(ThemeData theme) {
    return DefaultTabController(
      length: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TabBar(
            controller: _tabController,
            labelColor: const Color(0xFFD97706),
            unselectedLabelColor: const Color(0xFF4B5563),
            indicatorColor: const Color(0xFFD97706),
            indicatorWeight: 3,
            labelStyle: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
            unselectedLabelStyle: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
            tabs: const [
              Tab(text: 'Bình luận'),
              Tab(text: 'Audio gợi ý'),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 390,
            child: TabBarView(
              controller: _tabController,
              children: [_buildCommentsTab(theme), _buildRelatedTab(theme)],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCommentsTab(ThemeData theme) {
    final commentsEnabled = _lesson?.allowComments ?? false;

    return Column(
      children: [
        if (commentsEnabled) ...[
          if (_replyingToComment != null)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFACC15), width: 1.5),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.reply_rounded,
                    size: 18,
                    color: Color(0xFFD97706),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Đang trả lời ${_replyingToComment!.userName ?? "người dùng"}',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF92400E),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: 'Hủy trả lời bình luận',
                    hint: 'Chạm đúp để hủy chế độ trả lời bình luận này',
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        setState(() {
                          _replyingToComment = null;
                        });
                        SemanticsService.announce(
                          'Đã hủy trả lời bình luận.',
                          TextDirection.ltr,
                        );
                      },
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        child: const Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: Color(0xFF92400E),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (SupabaseService.currentUserId != null)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _commentController,
                    focusNode: _commentFocusNode,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: const Color(0xFF111827),
                    ),
                    decoration: InputDecoration(
                      hintText: _replyingToComment != null
                          ? 'Nhập câu trả lời...'
                          : 'Nhập bình luận...',
                      hintStyle: GoogleFonts.inter(
                        fontSize: 14,
                        color: Colors.grey.shade500,
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(
                          color: Color(0xFFFACC15),
                          width: 2,
                        ),
                      ),
                      isDense: true,
                    ),
                    minLines: 1,
                    maxLines: 3,
                  ),
                ),
                const SizedBox(width: 8),
                Semantics(
                  button: true,
                  label: 'Hỗ trợ viết bình luận bằng AI',
                  hint:
                      'Chạm đúp để nhờ AI hỗ trợ viết bình luận từ ý chính của bạn',
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Material(
                      color: const Color(0xFF0C0A1C),
                      shape: CircleBorder(
                        side: BorderSide(
                          color: const Color(0xFFFACC15),
                          width: 1.5,
                        ),
                      ),
                      elevation: 2,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _openAiCommentAssistantModal,
                        child: const Center(
                          child: Icon(
                            Icons.auto_awesome_rounded,
                            color: Color(0xFFFACC15),
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Semantics(
                  button: true,
                  label: 'Gửi bình luận',
                  hint: 'Chạm đúp để gửi bình luận của bạn',
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Material(
                      color: const Color(0xFFFACC15),
                      shape: const CircleBorder(),
                      elevation: 2,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _isSubmittingComment ? null : _submitComment,
                        child: Center(
                          child: _isSubmittingComment
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Color(0xFF111827),
                                  ),
                                )
                              : const Icon(
                                  Icons.send_rounded,
                                  color: Color(0xFF111827),
                                  size: 22,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          if (SupabaseService.currentUserId == null && commentsEnabled)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Vui lòng đăng nhập để bình luận.',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: Colors.grey.shade700,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
        ],
        if (!commentsEnabled)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Audio này đang tắt bình luận.',
              style: GoogleFonts.inter(
                fontSize: 14,
                color: Colors.grey.shade700,
              ),
            ),
          ),
        const SizedBox(height: 12),
        Expanded(
          child: _isLoadingComments
              ? const Center(
                  child: CircularProgressIndicator(color: _primaryBlue),
                )
              : _commentThreads.isEmpty
              ? Center(
                  child: Text(
                    'Chưa có bình luận nào.',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: Colors.grey.shade600,
                    ),
                  ),
                )
              : ListView.separated(
                  physics: const BouncingScrollPhysics(),
                  itemCount:
                      _commentThreads.length + (_hasMoreComments ? 2 : 1),
                  separatorBuilder: (_, index) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    if (index == _commentThreads.length && _hasMoreComments) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Center(
                          child: _isLoadingMoreComments
                              ? const CircularProgressIndicator(
                                  color: _primaryBlue,
                                )
                              : Semantics(
                                  button: true,
                                  label: 'Tải thêm 12 bình luận tiếp theo',
                                  hint:
                                      'Chạm đúp để xem thêm các bình luận trước đó',
                                  child: OutlinedButton.icon(
                                    onPressed: _loadMoreComments,
                                    icon: const Icon(
                                      Icons.expand_more_rounded,
                                      color: _primaryBlue,
                                      size: 20,
                                    ),
                                    label: Text(
                                      'Tải thêm bình luận',
                                      style: GoogleFonts.inter(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: _primaryBlue,
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(
                                        color: Color(0xFF00897B),
                                        width: 1.2,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 10,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      );
                    }

                    if (index >= _commentThreads.length) {
                      return const SizedBox(
                        height: 90,
                      ); // Safe bottom padding cho Mic button
                    }

                    final thread = _commentThreads[index];
                    final repliesCount = thread.replies.length;
                    final isExpanded = _expandedThreadIds.contains(
                      thread.parent.id,
                    );

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildCommentCard(
                          theme: theme,
                          comment: thread.parent,
                          isReply: false,
                          repliesCount: repliesCount,
                          isExpanded: isExpanded,
                          onToggleExpand: () {
                            HapticFeedback.lightImpact();
                            setState(() {
                              if (isExpanded) {
                                _expandedThreadIds.remove(thread.parent.id);
                              } else {
                                _expandedThreadIds.add(thread.parent.id);
                              }
                            });
                            SemanticsService.announce(
                              isExpanded
                                  ? 'Đã ẩn $repliesCount phản hồi.'
                                  : 'Đã mở $repliesCount phản hồi.',
                              TextDirection.ltr,
                            );
                          },
                        ),
                        if (repliesCount > 0 && isExpanded)
                          Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              20,
                              4,
                              0,
                              0,
                            ),
                            child: Column(
                              children: thread.replies
                                  .map(
                                    (reply) => Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: _buildCommentCard(
                                        theme: theme,
                                        comment: reply,
                                        isReply: true,
                                        repliesCount: 0,
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildCommentCard({
    required ThemeData theme,
    required CommentModel comment,
    required bool isReply,
    required int repliesCount,
    bool isExpanded = false,
    VoidCallback? onToggleExpand,
  }) {
    final userName = comment.userName?.trim().isNotEmpty == true
        ? comment.userName!
        : 'Người dùng';
    final isChannelOwner =
        _lesson != null && comment.userId == _lesson!.creatorId;
    final isCurrentUser = SupabaseService.currentUserId == comment.userId;
    final roleLabel = isChannelOwner
        ? 'Tác giả'
        : (isCurrentUser ? 'Bạn' : 'Người dùng');

    final chipBgColor = isChannelOwner
        ? const Color(0xFFFEF3C7)
        : (isCurrentUser ? const Color(0xFFE6F4F1) : const Color(0xFFF3F4F6));
    final chipTextColor = isChannelOwner
        ? const Color(0xFFD97706)
        : (isCurrentUser ? const Color(0xFF00897B) : const Color(0xFF4B5563));
    final semanticReply = repliesCount > 0
        ? ' Có $repliesCount bình luận con.'
        : '';

    return Container(
      margin: EdgeInsetsDirectional.fromSTEB(isReply ? 8 : 0, 2, 0, 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isReply
              ? const Color(0xFF00897B).withValues(alpha: 0.3)
              : const Color(0xFFE5E7EB),
          width: isReply ? 1.5 : 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x04000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: isChannelOwner
                    ? _primaryBlue
                    : const Color(0xFFE4E7F3),
                child: Text(
                  userName.characters.first.toUpperCase(),
                  style: GoogleFonts.inter(
                    color: isChannelOwner
                        ? const Color(0xFF111827)
                        : Colors.black87,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      label:
                          '$roleLabel $userName. ${_formatRelativeTime(comment.createdAt)}. Nội dung bình luận: ${comment.content}. $semanticReply',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  userName,
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF111827),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: chipBgColor,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  roleLabel,
                                  style: GoogleFonts.inter(
                                    color: chipTextColor,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _formatRelativeTime(comment.createdAt),
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  color: const Color(0xFF6B7280),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            comment.content,
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              color: const Color(0xFF1F2937),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Semantics(
                          button: true,
                          label: 'Trả lời bình luận của $userName',
                          hint:
                              'Chạm hai lần để soạn câu trả lời cho $userName',
                          child: InkWell(
                            onTap: () => _startReplyToComment(comment),
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              child: Text(
                                'Trả lời',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFFD97706),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (repliesCount > 0 && onToggleExpand != null) ...[
                          const SizedBox(width: 10),
                          Semantics(
                            button: true,
                            label: isExpanded
                                ? 'Ẩn $repliesCount phản hồi'
                                : 'Xem $repliesCount phản hồi',
                            hint: isExpanded
                                ? 'Chạm hai lần để thu gọn danh sách câu trả lời'
                                : 'Chạm hai lần để mở xem $repliesCount câu trả lời con',
                            child: InkWell(
                              onTap: onToggleExpand,
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF3C7),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      isExpanded
                                          ? Icons.keyboard_arrow_up_rounded
                                          : Icons.keyboard_arrow_down_rounded,
                                      size: 16,
                                      color: const Color(0xFFD97706),
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      isExpanded
                                          ? 'Ẩn $repliesCount phản hồi'
                                          : 'Xem $repliesCount phản hồi',
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFFD97706),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                        const Spacer(),
                        if (isCurrentUser)
                          Semantics(
                            button: true,
                            label: 'Xóa bình luận của bạn',
                            hint: 'Chạm đúp để xóa bình luận này',
                            child: InkWell(
                              onTap: () => _confirmDeleteOwnComment(comment.id),
                              borderRadius: BorderRadius.circular(6),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 15,
                                      color: Color(0xFFDC2626),
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      'Xóa',
                                      style: GoogleFonts.inter(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFFDC2626),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        else
                          Semantics(
                            button: true,
                            label: 'Báo cáo bình luận vi phạm',
                            hint:
                                'Chạm đúp để gửi báo cáo vi phạm bình luận này',
                            child: InkWell(
                              onTap: () => _showReportCommentModal(comment),
                              borderRadius: BorderRadius.circular(6),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.flag_outlined,
                                      size: 14,
                                      color: Color(0xFF6B7280),
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      'Báo cáo',
                                      style: GoogleFonts.inter(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF6B7280),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRelatedTab(ThemeData theme) {
    if (_isLoadingRelated) {
      return const Center(
        child: CircularProgressIndicator(color: _primaryBlue),
      );
    }

    if (_relatedLessons.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.audiotrack_rounded,
                size: 48,
                color: Colors.grey,
              ),
              const SizedBox(height: 12),
              Text(
                (widget.isSeekDisabled ||
                        (_lesson != null &&
                            (_lesson!.isSeekDisabled ||
                                _lesson!.isCommunityOnly)))
                    ? '🎉 Bạn đang phát chặng cuối cùng của Lộ trình này!'
                    : 'Chưa có audio gợi ý liên quan.',
                style: GoogleFonts.lexend(
                  fontSize: 15,
                  color: Colors.grey.shade700,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      itemCount: _relatedLessons.length + 1,
      itemBuilder: (context, index) {
        if (index == _relatedLessons.length) {
          return const SizedBox(
            height: 90,
          ); // Safe bottom padding cho Mic button
        }

        final lesson = _relatedLessons[index];

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE5E7EB), width: 1.2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x06000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Material(
              color: Colors.transparent,
              child: Semantics(
                container: true,
                button: true,
                label:
                    'Audio gợi ý ${lesson.title}. ${lesson.creatorName != null ? "Kênh ${lesson.creatorName}." : ""} ${lesson.listenCount} lượt nghe. ${lesson.ratingCount} lượt thích. Thời lượng ${formatDurationSpoken(lesson.durationSeconds)}.',
                hint: 'Chạm đúp để nghe bài học này.',
                onTap: () {
                  HapticFeedback.lightImpact();
                  _openRelatedLesson(lesson.id, lesson);
                },
                child: ExcludeSemantics(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      _openRelatedLesson(lesson.id, lesson);
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          // Icon Nút phát Vàng tròn nổi bật
                          ExcludeSemantics(
                            child: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(0xFFFACC15),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(
                                      0xFFFACC15,
                                    ).withValues(alpha: 0.35),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                color: Color(0xFF111827),
                                size: 28,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  lesson.title,
                                  style: GoogleFonts.inter(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF111827),
                                    height: 1.25,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.record_voice_over_rounded,
                                      size: 14,
                                      color: Color(0xFF00897B),
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        lesson.creatorName ?? 'Kênh chưa rõ',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFF00897B),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.headphones_rounded,
                                      size: 13,
                                      color: Color(0xFF111827),
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      '${lesson.listenCount}',
                                      style: GoogleFonts.inter(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF111827),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    const Icon(
                                      Icons.favorite_rounded,
                                      size: 13,
                                      color: Color(0xFFDC2626),
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      '${lesson.ratingCount}',
                                      style: GoogleFonts.inter(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFFDC2626),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    const Icon(
                                      Icons.access_time_rounded,
                                      size: 13,
                                      color: Color(0xFF4B5563),
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      _formatDuration(
                                        Duration(
                                          seconds: lesson.durationSeconds,
                                        ),
                                      ),
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: const Color(0xFF4B5563),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CommentThread {
  const _CommentThread({required this.parent, required this.replies});

  final CommentModel parent;
  final List<CommentModel> replies;
}

class _AddToPlaylistSheet extends StatefulWidget {
  const _AddToPlaylistSheet({
    required this.lessonId,
    required this.lessonTitle,
    this.onStatusChanged,
  });

  final String lessonId;
  final String lessonTitle;
  final VoidCallback? onStatusChanged;

  static bool isSheetOpen = false;
  static BuildContext? activeSheetContext;

  static void closeIfOpen() {
    if (isSheetOpen && activeSheetContext != null) {
      try {
        Navigator.of(activeSheetContext!).pop();
      } catch (e) {
        debugPrint('Error auto-closing playlist sheet: $e');
      }
      isSheetOpen = false;
      activeSheetContext = null;
    }
  }

  @override
  State<_AddToPlaylistSheet> createState() => _AddToPlaylistSheetState();
}

class _AddToPlaylistSheetState extends State<_AddToPlaylistSheet> {
  static const Color _primaryYellow = Color(0xFFD97706);
  bool _isLoading = true;
  List<Map<String, dynamic>> _playlists = [];
  Set<String> _savedPlaylistIds = {};

  @override
  void initState() {
    super.initState();
    _AddToPlaylistSheet.isSheetOpen = true;
    _AddToPlaylistSheet.activeSheetContext = context;
    _loadPlaylists();
  }

  @override
  void dispose() {
    _AddToPlaylistSheet.isSheetOpen = false;
    _AddToPlaylistSheet.activeSheetContext = null;
    widget.onStatusChanged?.call();
    super.dispose();
  }

  Future<void> _loadPlaylists() async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) return;

    try {
      final res = await SupabaseService.client
          .from('playlists')
          .select('id, name, is_default_favorite')
          .eq('owner_id', userId)
          .order('is_default_favorite', ascending: false)
          .order('created_at', ascending: false);

      var list = List<Map<String, dynamic>>.from(res as List);

      final hasDefault = list.any((p) => p['is_default_favorite'] == true);
      if (!hasDefault) {
        try {
          final created = await SupabaseService.client
              .from('playlists')
              .insert({
                'owner_id': userId,
                'name': 'Yêu thích',
                'is_default_favorite': true,
                'is_public': false,
              })
              .select('id, name, is_default_favorite')
              .single();
          list.insert(0, Map<String, dynamic>.from(created));
        } catch (e) {
          debugPrint('Error auto-creating default favorite playlist: $e');
        }
      }

      final savedRes = await SupabaseService.client
          .from('playlist_items')
          .select('playlist_id')
          .eq('lesson_id', widget.lessonId);

      final savedIds = (savedRes as List)
          .map((e) => e['playlist_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();

      if (!mounted) return;
      setState(() {
        _playlists = list;
        _savedPlaylistIds = savedIds;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading playlists for modal: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _togglePlaylist(
    String playlistId,
    String playlistName,
    bool isDefaultFavorite,
  ) async {
    final isSaved = _savedPlaylistIds.contains(playlistId);
    try {
      if (isSaved) {
        await SupabaseService.client
            .from('playlist_items')
            .delete()
            .eq('playlist_id', playlistId)
            .eq('lesson_id', widget.lessonId);
        HapticFeedback.lightImpact();
        if (!mounted) return;
        setState(() => _savedPlaylistIds.remove(playlistId));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã gỡ bài khỏi danh sách phát "$playlistName"'),
          ),
        );
        SemanticsService.announce(
          'Đã gỡ bài khỏi danh sách phát $playlistName',
          TextDirection.ltr,
        );
      } else {
        await SupabaseService.client.from('playlist_items').insert({
          'playlist_id': playlistId,
          'lesson_id': widget.lessonId,
        });
        HapticFeedback.mediumImpact();
        if (!mounted) return;
        setState(() => _savedPlaylistIds.add(playlistId));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã lưu bài vào danh sách phát "$playlistName" thành công!',
            ),
          ),
        );
        SemanticsService.announce(
          'Đã thêm bài vào danh sách phát $playlistName thành công.',
          TextDirection.ltr,
        );
      }
      FavoriteTab.markDirty();
      widget.onStatusChanged?.call();
    } catch (e) {
      HapticFeedback.vibrate();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Cập nhật danh sách phát thất bại: $e')),
      );
    }
  }

  Future<void> _showCreatePlaylistDialog() async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) return;

    final nameController = TextEditingController();
    final descController = TextEditingController();

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Tạo danh sách phát mới',
          style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Tên danh sách phát *',
                hintText: 'Ví dụ: Bài học ưa thích, Luyện nghe...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descController,
              decoration: const InputDecoration(
                labelText: 'Mô tả (tùy chọn)',
                hintText: 'Mô tả ngắn gọn về danh sách phát này',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () {
              if (nameController.text.trim().isNotEmpty) {
                Navigator.of(ctx).pop(true);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryYellow,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Tạo và lưu'),
          ),
        ],
      ),
    );

    if (created == true && nameController.text.trim().isNotEmpty) {
      final name = nameController.text.trim();
      final desc = descController.text.trim();
      try {
        final inserted = await SupabaseService.client
            .from('playlists')
            .insert({
              'owner_id': userId,
              'name': name,
              'description': desc.isNotEmpty ? desc : null,
              'is_default_favorite': false,
              'is_public': false,
            })
            .select('id, name, is_default_favorite')
            .single();

        final newPlaylistId = inserted['id']?.toString() ?? '';

        if (newPlaylistId.isNotEmpty) {
          await SupabaseService.client.from('playlist_items').insert({
            'playlist_id': newPlaylistId,
            'lesson_id': widget.lessonId,
          });
        }

        HapticFeedback.mediumImpact();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Đã tạo danh sách phát "$name" và lưu bài học thành công!',
              ),
            ),
          );
        }
        FavoriteTab.markDirty();
        await _loadPlaylists();
        widget.onStatusChanged?.call();
      } catch (e) {
        debugPrint('Error creating playlist: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Tạo danh sách phát thất bại: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      label: 'Thêm bài học vào danh sách phát',
                      child: Text(
                        'Thêm vào danh sách phát',
                        style: textTheme.titleLarge?.copyWith(
                          fontFamily: GoogleFonts.inter().fontFamily,
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.lessonTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        fontFamily: GoogleFonts.inter().fontFamily,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: _showCreatePlaylistDialog,
                icon: const Icon(
                  Icons.add_circle_outline_rounded,
                  size: 20,
                  color: _primaryYellow,
                ),
                label: Text(
                  'Tạo mới',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.bold,
                    color: _primaryYellow,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 24),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: CircularProgressIndicator(color: _primaryYellow),
              ),
            )
          else if (_playlists.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              child: Center(
                child: Column(
                  children: [
                    const Icon(
                      Icons.playlist_add_rounded,
                      size: 48,
                      color: Colors.grey,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Chưa có danh sách phát nào.',
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: _showCreatePlaylistDialog,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Tạo danh sách phát đầu tiên'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _primaryYellow,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _playlists.length,
                itemBuilder: (context, index) {
                  final playlist = _playlists[index];
                  final pId = playlist['id']?.toString() ?? '';
                  final pName =
                      playlist['name']?.toString() ?? 'Danh sách phát';
                  final isDefault = playlist['is_default_favorite'] == true;
                  final isSaved = _savedPlaylistIds.contains(pId);
                  final itemColor = isSaved
                      ? const Color(0xFFD97706)
                      : const Color(0xFF111827);

                  IconData leadingIcon;
                  if (isDefault) {
                    leadingIcon = isSaved
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded;
                  } else {
                    leadingIcon = isSaved
                        ? Icons.check_circle_rounded
                        : Icons.playlist_add_rounded;
                  }

                  return Semantics(
                    button: true,
                    selected: isSaved,
                    label: isDefault
                        ? 'Danh sách phát mặc định $pName, ${isSaved ? "đã lưu bài học" : "chưa lưu bài học"}'
                        : 'Danh sách phát $pName, ${isSaved ? "đã lưu bài học" : "chưa lưu bài học"}',
                    hint: isSaved
                        ? 'Chạm đúp để gỡ bài học khỏi danh sách phát này'
                        : 'Chạm đúp để thêm bài học vào danh sách phát này',
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(
                        color: isSaved
                            ? const Color(0xFFFFFBEB)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSaved
                              ? const Color(0xFFFDE68A)
                              : Colors.grey.shade200,
                          width: 1,
                        ),
                      ),
                      child: ListTile(
                        leading: Icon(
                          leadingIcon,
                          color: isDefault && !isSaved
                              ? const Color(0xFFDC2626)
                              : itemColor,
                          size: 26,
                        ),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                pName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontWeight: isSaved
                                      ? FontWeight.bold
                                      : FontWeight.w600,
                                  color: itemColor,
                                ),
                              ),
                            ),
                            if (isDefault) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEE2E2),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'Mặc định',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFFDC2626),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        trailing: isSaved
                            ? const Icon(
                                Icons.check_rounded,
                                color: Color(0xFFD97706),
                                size: 22,
                              )
                            : null,
                        onTap: () => _togglePlaylist(pId, pName, isDefault),
                      ),
                    ),
                  );
                },
              ),
            ),
          // Đệm dưới 90px để tránh nút AI Voice che khuất nội dung
          const SizedBox(height: 90),
        ],
      ),
    );
  }
}

class _AudioScreenSkeleton extends StatefulWidget {
  const _AudioScreenSkeleton();

  @override
  State<_AudioScreenSkeleton> createState() => _AudioScreenSkeletonState();
}

class _AudioScreenSkeletonState extends State<_AudioScreenSkeleton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _animation = Tween<double>(
      begin: 0.35,
      end: 0.75,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _buildBox({
    required double width,
    required double height,
    double borderRadius = 8,
  }) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Opacity(
          opacity: _animation.value,
          child: Container(
            width: width,
            height: height,
            decoration: BoxDecoration(
              color: const Color(0xFFE2E0EC),
              borderRadius: BorderRadius.circular(borderRadius),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Audio Player Card Skeleton
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE5E3ED), width: 1.2),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildBox(width: 90, height: 22, borderRadius: 11),
                    _buildBox(width: 60, height: 22, borderRadius: 11),
                  ],
                ),
                const SizedBox(height: 14),
                _buildBox(width: double.infinity, height: 20, borderRadius: 6),
                const SizedBox(height: 8),
                _buildBox(width: 180, height: 14, borderRadius: 4),
                const SizedBox(height: 18),

                // Cover Image Skeleton
                _buildBox(width: 160, height: 160, borderRadius: 18),
                const SizedBox(height: 20),

                // Seekbar Progress Skeleton
                _buildBox(width: double.infinity, height: 12, borderRadius: 6),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildBox(width: 40, height: 12, borderRadius: 4),
                    _buildBox(width: 40, height: 12, borderRadius: 4),
                  ],
                ),
                const SizedBox(height: 18),

                // Controls Skeleton (5 buttons)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildBox(width: 36, height: 36, borderRadius: 18),
                    _buildBox(width: 42, height: 42, borderRadius: 21),
                    _buildBox(width: 58, height: 58, borderRadius: 29),
                    _buildBox(width: 42, height: 42, borderRadius: 21),
                    _buildBox(width: 36, height: 36, borderRadius: 18),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // 2. Author Meta & Action Skeleton Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE5E3ED), width: 1.2),
            ),
            child: Row(
              children: [
                _buildBox(width: 44, height: 44, borderRadius: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildBox(width: 120, height: 16, borderRadius: 4),
                      const SizedBox(height: 6),
                      _buildBox(width: 80, height: 12, borderRadius: 4),
                    ],
                  ),
                ),
                _buildBox(width: 86, height: 32, borderRadius: 16),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // 3. Tabs Skeleton
          Row(
            children: [
              Expanded(
                child: _buildBox(
                  width: double.infinity,
                  height: 40,
                  borderRadius: 12,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildBox(
                  width: double.infinity,
                  height: 40,
                  borderRadius: 12,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildBox(
                  width: double.infinity,
                  height: 40,
                  borderRadius: 12,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // 4. Tab Content Skeleton
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE5E3ED), width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildBox(width: double.infinity, height: 14, borderRadius: 4),
                const SizedBox(height: 8),
                _buildBox(width: double.infinity, height: 14, borderRadius: 4),
                const SizedBox(height: 8),
                _buildBox(width: 200, height: 14, borderRadius: 4),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
