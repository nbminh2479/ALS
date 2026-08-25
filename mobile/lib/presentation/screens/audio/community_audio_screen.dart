import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../../accessibility/app_context_collector.dart';
import '../../../accessibility/global_audio_controller.dart';
import '../../../accessibility/system_settings_manager.dart';
import '../../../core/services/voice_command_service.dart';
import '../../../core/services/community_service.dart';
import '../../../core/services/interaction_tracker.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/utils/app_formatter.dart';
import '../../../data/models/comment_model.dart';
import '../../../data/models/lesson_model.dart';
import '../../../data/models/quiz_question_model.dart';
import '../../../data/repositories/quiz_repository.dart';
import '../../widgets/report_audio_dialog.dart';

/// Màn hình phát Audio CHUYÊN BIỆT dành riêng cho Lộ Trình / Chặng Nhiệm Vụ Cộng Đồng
/// - Cấm tua audio (isSeekDisabled)
/// - Chặn nút Skip chuyển bài tự do
/// - Danh sách Audio Gợi ý CHỈ LOAD BÀI TRONG LỘ TRÌNH CỘNG ĐỒNG NÀY
/// - Tự động phát chặng tiếp theo khi nghe xong & cộng điểm XP
class CommunityAudioScreenWidget extends StatefulWidget {
  const CommunityAudioScreenWidget({
    super.key,
    required this.lessonId,
    required this.roadmapId,
    this.missionTitle,
  });

  final String lessonId;
  final String roadmapId;
  final String? missionTitle;

  static Future<String> Function()? activeReportAudioHandler;

  @override
  State<CommunityAudioScreenWidget> createState() => _CommunityAudioScreenWidgetState();
}

class _CommunityAudioScreenWidgetState extends State<CommunityAudioScreenWidget>
    with SingleTickerProviderStateMixin
    implements GlobalAudioDelegate {
  // Hallmark Tokens
  static const Color _amberAccent = Color(0xFFFACC15);
  static const Color _amberDark = Color(0xFFD97706);
  static const Color _surfaceBg = Color(0xFFF6F5FA);
  static const Color _textDark = Color(0xFF111827);

  late final AudioPlayer _audioPlayer;
  late final TabController _tabController;

  final Map<String, Duration> _savedPositions = {};
  final Set<String> _triggeredQuizQuestionIds = {};
  final QuizRepository _quizRepository = QuizRepository();

  LessonModel? _lesson;
  List<LessonModel> _roadmapNextLessons = [];
  List<CommentModel> _comments = [];
  List<QuizQuestionModel> _quizQuestions = [];

  bool _isLoading = true;
  bool _isLoadingNext = false;
  String? _errorMessage;
  String _currentLessonId = '';

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _isPlaying = false;
  bool _isCompleted = false;
  bool _hasCompletedLesson = false;
  bool _isXpClaimed = false;

  int _listenCount = 0;
  int _likeCount = 0;
  bool _isFavorite = false;
  bool _isLiked = false;
  bool _isFollowingCreator = false;
  String? _favoritePlaylistId;
  final TextEditingController _commentController = TextEditingController();

  int _activeLoadRequestId = 0;

  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<Duration?>? _durationSubscription;
  StreamSubscription<PlayerState>? _playerStateSubscription;

  final ValueNotifier<Duration> _positionNotifier = ValueNotifier<Duration>(Duration.zero);

  @override
  void initState() {
    super.initState();
    AppContextCollector.instance.setCurrentScreen('community_audio_screen');
    _currentLessonId = widget.lessonId;
    _audioPlayer = AudioPlayer();
    _tabController = TabController(length: 2, vsync: this);

    GlobalAudioController.instance.registerDelegate(this);

    _positionSubscription = _audioPlayer.positionStream.listen((position) {
      _position = position;
      _positionNotifier.value = position;
      AppContextCollector.instance.updatePlayerState(
        positionSeconds: position.inSeconds,
        durationSeconds: _duration.inSeconds,
      );
    });

    _durationSubscription = _audioPlayer.durationStream.listen((duration) {
      if (duration != null && duration > Duration.zero) {
        _duration = duration;
        if (mounted) setState(() {});
        AppContextCollector.instance.updatePlayerState(
          durationSeconds: duration.inSeconds,
        );

        final lesson = _lesson;
        if (lesson != null && (lesson.durationSeconds <= 0 || (lesson.durationSeconds - duration.inSeconds).abs() > 3)) {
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

      final isPlaying = state.playing;
      final processingState = state.processingState;
      final isCompleted = processingState == ProcessingState.completed;

      setState(() {
        _isPlaying = isPlaying;
        _isCompleted = isCompleted;
      });
      AppContextCollector.instance.updatePlayerState(
        isPlaying: isPlaying,
      );

      if (isCompleted && !_hasCompletedLesson) {
        _hasCompletedLesson = true;
        _saveCurrentProgress(completed: true);

        Future.delayed(const Duration(milliseconds: 700), () {
          if (mounted) {
            _playNextRoadmapMission();
          }
        });
      }
    });

    CommunityAudioScreenWidget.activeReportAudioHandler = () async {
      if (_lesson == null) return 'no_lesson';
      return await ReportAudioDialog.show(
        context,
        lessonId: _lesson!.id,
        lessonTitle: _lesson!.title,
      );
    };

    _loadLessonById(_currentLessonId, restoreFromSession: false, addToHistory: true);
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

  @override
  void dispose() {
    CommunityAudioScreenWidget.activeReportAudioHandler = null;
    GlobalAudioController.instance.unregisterDelegate(this);
    _tabController.dispose();

    _saveCurrentProgress();
    _positionNotifier.dispose();
    _positionSubscription?.cancel();
    _durationSubscription?.cancel();
    _playerStateSubscription?.cancel();
    _audioPlayer.dispose();
    AppContextCollector.instance.resetToCurrentTabScreen();
    super.dispose();
  }

  // Implementation of GlobalAudioDelegate
  @override
  void onPlay() {
    if (!_isPlaying) {
      _togglePlayPause();
    }
  }
  @override
  void onPause() {
    if (_isPlaying) {
      _togglePlayPause();
    }
  }
  @override
  void onSeekTo(Duration position) {}
  @override
  void onSeekBy(Duration delta) => _seekRelative(delta);
  @override
  void onNext() => _handleDisabledSkipNext();
  @override
  void onPrevious() => _seekRelative(const Duration(seconds: -10));
  @override
  void onToggleFavorite({bool? setFavorite}) => _toggleFavorite();
  @override
  void onToggleFollow({bool? follow}) {}
  @override
  void onOpenPlaylistDialog() {}
  @override
  void onOpenCreatorChannel() {}
  @override
  void onSetSpeed(double speed) => _audioPlayer.setSpeed(speed);
  @override
  void onPlayIndex(int index) {}
  @override
  void onPlaylistSaved(String playlistId) {}

  @override
  bool get isFavorite => _isFavorite;
  @override
  bool get isFollowing => _isFollowingCreator;
  @override
  bool get isPlaying => _isPlaying;

  Future<void> _loadLessonById(
    String lessonId, {
    required bool restoreFromSession,
    required bool addToHistory,
  }) async {
    final requestId = ++_activeLoadRequestId;

    setState(() {
      _currentLessonId = lessonId;
      _isLoading = true;
      _errorMessage = null;
      _hasCompletedLesson = false;
      _triggeredQuizQuestionIds.clear();
    });

    try {
      final posFuture = restoreFromSession
          ? Future.value(_savedPositions[lessonId] ?? Duration.zero)
          : _fetchPersistedPosition(lessonId);

      final lessonFuture = SupabaseService.client
          .from('lessons')
          .select('*, profiles!lessons_creator_id_fkey(full_name, avatar_url), topics(name)')
          .eq('id', lessonId)
          .single();

      final results = await Future.wait<dynamic>([
        lessonFuture,
        posFuture,
      ]);

      if (requestId != _activeLoadRequestId) return;

      final response = results[0] as Map<String, dynamic>;
      final resumePosition = results[1] as Duration;
      final lesson = LessonModel.fromJson(response);

      // Kiểm tra nếu bài audio này thuộc Cộng đồng và người dùng chưa gia nhập
      final comm = await CommunityService.instance.getCommunityByCreator(lesson.creatorId);
      if (comm != null) {
        if (comm.isFrozen) {
          await _audioPlayer.stop();
          final lockNotice = '🔒 Bài audio này thuộc Cộng đồng "${comm.name}" hiện đang bị khóa. Lý do: ${comm.freezeReason ?? "Vi phạm quy chế"}.';
          SemanticsService.announce(lockNotice, TextDirection.ltr);
          SystemSettingsManager.instance.speak(lockNotice);
          if (mounted) {
            setState(() {
              _lesson = lesson;
              _isLoading = false;
              _errorMessage = lockNotice;
            });
          }
          return;
        }

        final memberStatus = await CommunityService.instance.getMemberStatus(comm.id);
        if (!memberStatus.isMember) {
          await _audioPlayer.stop();
          final lockNotice = '🔒 Bài học này thuộc Lộ trình Cộng đồng "${comm.name}". Vui lòng gia nhập Cộng đồng trên Kênh tác giả trước khi tham gia học chặng này nhé!';
          SemanticsService.announce(lockNotice, TextDirection.ltr);
          SystemSettingsManager.instance.speak(lockNotice);
          if (mounted) {
            setState(() {
              _lesson = lesson;
              _isLoading = false;
              _errorMessage = lockNotice;
            });
          }
          return;
        }
      }

      if (mounted) {
        setState(() {
          _lesson = lesson;
          _listenCount = lesson.listenCount;
          _likeCount = lesson.ratingCount;
          _position = resumePosition;
          _isLoading = false;
        });
        AppContextCollector.instance.setActivePlayingLesson(
          id: lesson.id,
          title: lesson.title,
          creatorId: lesson.creatorId,
          creatorName: lesson.creatorName,
        );
      }

      unawaited(_incrementListenCount(lessonId));

      final audioUrl = _resolveAudioUrl(lesson.audioUrl);
      if (audioUrl.isNotEmpty) {
        await _audioPlayer.setUrl(audioUrl);
        if (resumePosition > Duration.zero) {
          await _audioPlayer.seek(resumePosition);
        }
        unawaited(_audioPlayer.play());
      }

      unawaited(_loadAuxiliaryDataForLesson(requestId));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Không thể tải audio lộ trình. Chi tiết: $error';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadAuxiliaryDataForLesson(int requestId) async {
    try {
      final lessonId = _lesson?.id ?? widget.lessonId;
      final isClaimed = await CommunityService.instance.isLessonXpAlreadyClaimed(lessonId);

      await Future.wait<void>(<Future<void>>[
        _loadRoadmapNextLessons(),
        _loadFollowSnapshot(),
        _loadPlaylistState(),
        _loadLikeState(),
        _loadComments(),
      ]);

      if (mounted && requestId == _activeLoadRequestId) {
        setState(() {
          _isXpClaimed = isClaimed;
        });
      }
    } catch (error) {
      debugPrint('Load auxiliary data error: $error');
    }
  }

  /// Tải duy nhất các bài học thuộc Chặng kế tiếp trong Lộ trình Cộng đồng này
  Future<void> _loadRoadmapNextLessons() async {
    final currentId = _currentLessonId.isNotEmpty ? _currentLessonId : widget.lessonId;
    final roadmapId = widget.roadmapId;
    if (roadmapId.isEmpty) return;

    if (mounted) setState(() => _isLoadingNext = true);

    try {
      final missionsRes = await SupabaseService.client
          .from('community_missions')
          .select('id, title, lesson_id, step_order, lessons(*, profiles!lessons_creator_id_fkey(full_name, avatar_url), topics(name))')
          .eq('roadmap_id', roadmapId);

      final rawList = List<Map<String, dynamic>>.from(missionsRes as List? ?? []);
      rawList.sort((a, b) {
        final orderA = (a['step_order'] as int?) ?? 0;
        final orderB = (b['step_order'] as int?) ?? 0;
        return orderA.compareTo(orderB);
      });

      final currentIndex = rawList.indexWhere((m) => m['lesson_id']?.toString() == currentId);
      final nextMissions = (currentIndex >= 0 && currentIndex + 1 < rawList.length)
          ? [rawList[currentIndex + 1]]
          : <Map<String, dynamic>>[];

      final nextLessons = <LessonModel>[];
      for (final m in nextMissions) {
        dynamic lData = m['lessons'];
        if (lData is List && lData.isNotEmpty) {
          lData = lData.first;
        }
        if (lData is Map<String, dynamic> && lData['id'] != null) {
          nextLessons.add(LessonModel.fromJson(Map<String, dynamic>.from(lData)));
        } else if (m['lesson_id'] != null) {
          try {
            final fallbackLesson = await SupabaseService.client
                .from('lessons')
                .select('*, profiles!lessons_creator_id_fkey(full_name, avatar_url), topics(name)')
                .eq('id', m['lesson_id'])
                .maybeSingle();
            if (fallbackLesson != null) {
              nextLessons.add(LessonModel.fromJson(fallbackLesson));
            }
          } catch (_) {}
        }
      }

      if (mounted) {
        setState(() {
          _roadmapNextLessons = nextLessons;
          _isLoadingNext = false;
        });
      }
    } catch (e) {
      debugPrint('[CommunityAudioScreen] Error loading roadmap next missions: $e');
      if (mounted) setState(() => _isLoadingNext = false);
    }
  }

  Future<void> _incrementListenCount(String lessonId) async {
    try {
      await SupabaseService.client.rpc(
        'increment_lesson_listen_count',
        params: {'lesson_id_param': lessonId},
      );
    } catch (_) {}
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
        final seconds = (response.first['last_position_seconds'] as num?)?.toInt() ?? 0;
        if (isCompleted || seconds <= 0) return Duration.zero;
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
    return SupabaseService.storage.from('audio-lessons').getPublicUrl(normalizedPath);
  }

  Future<void> _loadFollowSnapshot() async {
    if (_lesson == null) return;
    try {
      final userId = SupabaseService.currentUserId;
      final creatorId = _lesson!.creatorId;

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
      setState(() => _isFollowingCreator = isFollowing);
    } catch (error) {
      debugPrint('Load follow snapshot error: $error');
    }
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

  Future<void> _loadLikeState() async {
    // Bảng lesson_likes không tồn tại; lượt thích/yêu thích quản lý qua playlist_items
    if (mounted) {
      setState(() => _isLiked = false);
    }
  }

  Future<void> _loadComments() async {
    if (_lesson == null) return;

    try {
      final response = await SupabaseService.client
          .from('comments')
          .select('*, profiles!comments_user_id_fkey(full_name, avatar_url)')
          .eq('lesson_id', _lesson!.id)
          .order('created_at', ascending: false);

      final comments = (response as List)
          .map((item) => CommentModel.fromJson(Map<String, dynamic>.from(item)))
          .toList();

      if (!mounted) return;
      setState(() => _comments = comments);
    } catch (error) {
      debugPrint('Load comments error: $error');
    }
  }

  Future<void> _togglePlayPause() async {
    HapticFeedback.lightImpact();
    if (_isPlaying) {
      HapticFeedback.vibrate();
      final msg = '🔒 Bài học Lộ trình Cộng đồng đang phát tuyến tính, không thể tạm dừng.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
      SemanticsService.announce(msg, TextDirection.ltr);
      return;
    }

    await _audioPlayer.play();
    SystemSettingsManager.instance.speak('Đang phát âm thanh tuyến tính');
  }

  Future<void> _seekRelative(Duration offset) async {
    HapticFeedback.vibrate();
    final msg = '🔒 Trong Lộ trình Cộng đồng, bài học phát tuyến tính (cấm tua lùi hay tiến).';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: const Color(0xFFDC2626),
        behavior: SnackBarBehavior.floating,
      ),
    );
    SemanticsService.announce(msg, TextDirection.ltr);
  }

  void _handleDisabledSkipNext() {
    HapticFeedback.vibrate();
    final msg = '🔒 Trong Lộ trình Cộng đồng, hệ thống sẽ tự động chuyển sang chặng tiếp theo khi bạn nghe hết bài.';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: const Color(0xFFDC2626),
        behavior: SnackBarBehavior.floating,
      ),
    );
    SemanticsService.announce(msg, TextDirection.ltr);
  }

  Future<void> _playNextRoadmapMission() async {
    if (_roadmapNextLessons.isEmpty) {
      final msg = '🎉 Bạn đã hoàn thành tất cả các chặng trong Lộ trình Cộng đồng này!';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: const Color(0xFF00897B),
          behavior: SnackBarBehavior.floating,
        ),
      );
      SemanticsService.announce(msg, TextDirection.ltr);
      return;
    }

    final nextLesson = _roadmapNextLessons.first;
    await _loadLessonById(nextLesson.id, restoreFromSession: false, addToHistory: true);
  }

  Future<void> _toggleFavorite() async {
    final userId = SupabaseService.currentUserId;
    if (userId == null || _lesson == null) return;
    HapticFeedback.mediumImpact();

    setState(() => _isFavorite = !_isFavorite);
  }

  Future<void> _saveCurrentProgress({bool completed = false}) async {
    if (_lesson == null) return;

    final userId = SupabaseService.currentUserId;
    if (userId == null) return;

    final lastPosition = _position.inSeconds;
    final durationSeconds = _duration.inSeconds > 0 ? _duration.inSeconds : (_lesson?.durationSeconds ?? 0);

    final bool isCompleted = completed ||
        _isCompleted ||
        (durationSeconds > 0 && lastPosition >= durationSeconds - 2);

    final savedSecs = isCompleted ? 0 : math.max(lastPosition, 0);
    _savedPositions[_currentLessonId] = Duration(seconds: savedSecs);

    try {
      if (isCompleted && durationSeconds > 0 && !_isXpClaimed) {
        final xpRes = await CommunityService.instance.recordAudioLessonXp(
          lessonId: _lesson!.id,
          creatorId: _lesson?.creatorId,
          durationSeconds: durationSeconds,
        );
        debugPrint('[CommunityAudioScreen] recordAudioLessonXp result: success=${xpRes.success}, xp=${xpRes.xpEarned}, msg=${xpRes.message}');
        if (xpRes.success && mounted) {
          setState(() {
            _isXpClaimed = true;
          });
          if (xpRes.message != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(xpRes.message!),
                backgroundColor: const Color(0xFF00897B),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }
      }

      await SupabaseService.client.from('listening_history').insert({
        'user_id': userId,
        'lesson_id': _lesson!.id,
        'listened_duration_seconds': math.max(lastPosition, 0),
        'last_position_seconds': savedSecs,
        'completed': isCompleted,
        'listened_at': DateTime.now().toUtc().toIso8601String(),
      });

      // Đẩy dữ liệu tương tác vào user_interaction_logs
      final listenedSecs = math.max(lastPosition, 0);
      final ratio = durationSeconds > 0 ? (listenedSecs / durationSeconds) : 0.0;
      unawaited(InteractionTracker.instance.logListen(
        lessonId: _lesson!.id,
        listenedSeconds: listenedSecs,
        completionRatio: ratio,
        playbackSpeed: 1.0,
        source: 'community_audio_screen',
      ));

      if (isCompleted) {
        unawaited(InteractionTracker.instance.logComplete(
          lessonId: _lesson!.id,
          totalSeconds: durationSeconds,
        ));

        // Tự động ghi nhận hoàn thành Chặng nhiệm vụ vào community_mission_completions
        try {
          final missionQuery = await SupabaseService.client
              .from('community_missions')
              .select('id')
              .eq('lesson_id', _lesson!.id);
          for (final m in (missionQuery as List)) {
            final mId = m['id']?.toString();
            if (mId != null && mId.isNotEmpty) {
              await SupabaseService.client
                  .from('community_mission_completions')
                  .upsert({
                'user_id': userId,
                'mission_id': mId,
                'completed_at': DateTime.now().toUtc().toIso8601String(),
              });
            }
          }
        } catch (mErr) {
          debugPrint('[CommunityAudioScreen] Error updating mission completion: $mErr');
        }
      }
    } catch (error) {
      debugPrint('Save current progress error: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: _surfaceBg,
      appBar: AppBar(
        backgroundColor: _amberAccent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.black),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.missionTitle ?? 'Lộ trình Cộng đồng',
          style: GoogleFonts.lexend(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.flag_outlined, color: Colors.black),
            tooltip: 'Báo cáo vi phạm',
            onPressed: _showReportAudioModal,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: _amberDark))
          : _errorMessage != null
              ? Center(child: Text(_errorMessage!, style: GoogleFonts.inter(color: Colors.red)))
              : Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                        child: Column(
                          children: [
                            _buildCommunityPlayerCard(theme),
                            const SizedBox(height: 16),
                            _buildTabBarContainer(),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 380,
                              child: TabBarView(
                                controller: _tabController,
                                children: [
                                  _buildCommentsTab(),
                                  _buildRoadmapNextLessonsTab(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _buildCommunityPlayerCard(ThemeData theme) {
    final durSec = _duration > Duration.zero ? _duration.inSeconds : (_lesson?.durationSeconds ?? 0);
    final expectedXp = durSec < 15 ? 0 : (durSec < 60 ? 10 : (durSec * 1.9).round());

    return Card(
      color: Colors.white,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _lesson?.title ?? '',
              style: GoogleFonts.inter(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 8),

            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.headphones_rounded, size: 14, color: Color(0xFFD97706)),
                      const SizedBox(width: 4),
                      Text('$_listenCount lượt nghe', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFFD97706))),
                    ],
                  ),
                ),
                if (expectedXp > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _isXpClaimed ? const Color(0xFFE6F4EA) : const Color(0xFFFEF9C3),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _isXpClaimed ? const Color(0xFF34A853) : const Color(0xFFEAB308)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_isXpClaimed ? Icons.check_circle_rounded : Icons.bolt_rounded, size: 14, color: _isXpClaimed ? const Color(0xFF1E8E3E) : const Color(0xFFCA8A04)),
                        const SizedBox(width: 4),
                        Text(_isXpClaimed ? 'Đã nhận $expectedXp XP' : 'Dự kiến: +$expectedXp XP (khi nghe hết)', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800, color: _isXpClaimed ? const Color(0xFF1E8E3E) : const Color(0xFFCA8A04))),
                      ],
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.lock_clock_rounded, size: 16, color: Color(0xFFDC2626)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Bài học thuộc Lộ trình Cộng đồng — Phát tuyến tính (Cấm tua & Cấm tạm dừng)',
                      style: GoogleFonts.lexend(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFFDC2626)),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),
            ValueListenableBuilder<Duration>(
              valueListenable: _positionNotifier,
              builder: (context, pos, child) {
                return Column(
                  children: [
                    IgnorePointer(
                      ignoring: true,
                      child: SliderTheme(
                        data: SliderThemeData(
                          trackHeight: 6,
                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                          overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                          activeTrackColor: _amberDark,
                          inactiveTrackColor: Colors.grey.shade300,
                          thumbColor: _amberDark,
                        ),
                        child: Slider(
                          value: _duration.inSeconds > 0
                              ? math.min(pos.inSeconds.toDouble(), _duration.inSeconds.toDouble())
                              : 0.0,
                          max: _duration.inSeconds > 0 ? _duration.inSeconds.toDouble() : 1.0,
                          onChanged: (_) {},
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(_formatDuration(pos), style: GoogleFonts.inter(fontSize: 12, color: Colors.grey.shade600)),
                          Text(_formatDuration(_duration), style: GoogleFonts.inter(fontSize: 12, color: Colors.grey.shade600)),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.replay_10_rounded, size: 32, color: Colors.grey),
                  onPressed: () => _seekRelative(const Duration(seconds: -10)),
                  tooltip: '🔒 Cấm tua lùi',
                ),
                const SizedBox(width: 16),
                GestureDetector(
                  onTap: _togglePlayPause,
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: _amberAccent,
                      boxShadow: [
                        BoxShadow(color: Color(0x33D97706), blurRadius: 10, offset: Offset(0, 4)),
                      ],
                    ),
                    child: Icon(_isPlaying ? Icons.volume_up_rounded : Icons.play_arrow_rounded, size: 34, color: Colors.black),
                  ),
                ),
                const SizedBox(width: 16),
                IconButton(
                  icon: const Icon(Icons.skip_next_rounded, size: 32, color: Colors.grey),
                  onPressed: _handleDisabledSkipNext,
                  tooltip: '🔒 Khóa chuyển bài tự do',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabBarContainer() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: TabBar(
        controller: _tabController,
        indicatorColor: _amberDark,
        labelColor: _amberDark,
        unselectedLabelColor: Colors.grey.shade600,
        labelStyle: GoogleFonts.lexend(fontSize: 14, fontWeight: FontWeight.bold),
        tabs: const [
          Tab(text: 'Bình luận'),
          Tab(text: 'Audio Lộ trình tiếp theo'),
        ],
      ),
    );
  }

  Future<void> _openAiCommentAssistantModal() async {
    FocusManager.instance.primaryFocus?.unfocus();

    HapticFeedback.heavyImpact();
    SystemSettingsManager.instance.speak('Đang mở trợ lý AI gợi ý bình luận. Vui lòng nói ý chính của bạn.');

    final recorder = AudioRecorder();
    if (!await recorder.hasPermission()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vui lòng cấp quyền Micro trong Cài đặt để sử dụng trợ lý giọng nói AI.')),
        );
      }
      return;
    }

    StreamSubscription<Amplitude>? ampSub;
    Timer? safetyTimer;
    String statusText = '🎙️ Đang lắng nghe ý chính bình luận...';
    bool isProcessing = false;
    String? recordPath;

    Future<void> stopAndProcess(StateSetter setModalState, BuildContext modalCtx) async {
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
            final result = await VoiceCommandService.instance.commentWithAudio(base64Audio);

            if (modalCtx.mounted) {
              Navigator.of(modalCtx).pop();
            }

            if (result.isValid && result.content.isNotEmpty) {
              setState(() {
                _commentController.text = result.content;
              });
              SystemSettingsManager.instance.speak('AI đã tạo xong gợi ý bình luận cho bạn.');
            }
          }
        }
      } catch (e) {
        debugPrint('[CommunityAudio] AI Voice comment error: $e');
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
      recordPath = '${tempDir.path}/comm_comment_voice_${DateTime.now().millisecondsSinceEpoch}.wav';
    } catch (e) {
      debugPrint('[CommunityAudio] Error preparing voice comment recorder: $e');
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

                    ampSub = recorder.onAmplitudeChanged(const Duration(milliseconds: 150)).listen((amp) {
                      if (amp.current > -42.0) {
                        if (!hasSpoken && modalContext.mounted) {
                          setModalState(() {
                            statusText = '🗣️ Đang ghi nhận ý chính...';
                          });
                        }
                        hasSpoken = true;
                        lastSpeechTime = DateTime.now();
                      } else if (hasSpoken && lastSpeechTime != null) {
                        final silenceMs = DateTime.now().difference(lastSpeechTime!).inMilliseconds;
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
                    debugPrint('[CommunityAudio] Error starting recorder: $e');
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
                      const Icon(Icons.auto_awesome_rounded, color: Color(0xFFD97706), size: 24),
                      const SizedBox(width: 8),
                      Text(
                        'AI Gợi Ý Bình Luận Giọng Nói',
                        style: GoogleFonts.lexend(fontSize: 17, fontWeight: FontWeight.bold, color: const Color(0xFF111827)),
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
                        BoxShadow(color: Color(0x33D97706), blurRadius: 14, spreadRadius: 4),
                      ],
                    ),
                    child: const Icon(Icons.graphic_eq_rounded, size: 40, color: Color(0xFFD97706)),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    statusText,
                    style: GoogleFonts.lexend(fontSize: 14, fontWeight: FontWeight.w600, color: const Color(0xFF111827)),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Nói ngắn gọn cảm nghĩ hoặc ý chính của bạn để AI tự hoàn thiện bài viết.',
                    style: GoogleFonts.inter(fontSize: 12, color: Colors.grey.shade600),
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
                    child: Text('Hủy bỏ', style: GoogleFonts.lexend(color: Colors.grey.shade700, fontWeight: FontWeight.w600)),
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

  Widget _buildCommentsTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _commentController,
                  decoration: InputDecoration(
                    hintText: 'Viết bình luận...',
                    hintStyle: GoogleFonts.inter(fontSize: 13, color: Colors.grey.shade500),
                    fillColor: const Color(0xFFF3F4F6),
                    filled: true,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  style: GoogleFonts.inter(fontSize: 13),
                ),
              ),
              const SizedBox(width: 8),
              // Nút AI Gợi ý Bình luận bằng Giọng nói
              Semantics(
                button: true,
                label: 'Hỗ trợ viết bình luận bằng AI giọng nói',
                hint: 'Chạm đúp để nói ý chính cho AI hỗ trợ soạn bình luận',
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Material(
                    color: const Color(0xFF0C0A1C),
                    shape: const CircleBorder(
                      side: BorderSide(color: Color(0xFFFACC15), width: 1.5),
                    ),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _openAiCommentAssistantModal,
                      child: const Center(
                        child: Icon(Icons.auto_awesome_rounded, color: Color(0xFFFACC15), size: 20),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _comments.isEmpty
              ? Center(
                  child: Text('Chưa có bình luận nào.', style: GoogleFonts.lexend(color: Colors.grey)),
                )
              : ListView.builder(
                  itemCount: _comments.length,
                  itemBuilder: (context, index) {
                    final comment = _comments[index];
                    final name = comment.userName ?? 'Người dùng';
                    final initial = name.isNotEmpty ? name.characters.first.toUpperCase() : 'U';
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: _amberAccent,
                        child: Text(initial, style: const TextStyle(color: Colors.black)),
                      ),
                      title: Text(name, style: GoogleFonts.lexend(fontWeight: FontWeight.bold, fontSize: 13)),
                      subtitle: Text(comment.content, style: GoogleFonts.inter(fontSize: 13)),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildRoadmapNextLessonsTab() {
    if (_isLoadingNext) {
      return const Center(child: CircularProgressIndicator(color: _amberDark));
    }

    if (_roadmapNextLessons.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.stars_rounded, size: 48, color: _amberDark),
              const SizedBox(height: 12),
              Text(
                '🎉 Bạn đang phát chặng cuối cùng của Lộ trình Cộng đồng này!',
                style: GoogleFonts.lexend(fontSize: 15, fontWeight: FontWeight.bold, color: _textDark),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: _roadmapNextLessons.length,
      itemBuilder: (context, index) {
        final lesson = _roadmapNextLessons[index];

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          color: const Color(0xFFFEF3C7),
          elevation: 1,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: Color(0xFFFDE68A),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.skip_next_rounded,
                  color: _amberDark,
                  size: 28,
                ),
              ),
              title: Text(
                'Chặng kế tiếp: ${lesson.title}',
                style: GoogleFonts.lexend(fontSize: 14.5, fontWeight: FontWeight.bold, color: _textDark),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Thời lượng: ${formatDurationSpoken(lesson.durationSeconds)}',
                  style: GoogleFonts.inter(fontSize: 12.5, color: Colors.grey.shade700),
                ),
              ),
              trailing: ElevatedButton.icon(
                onPressed: () {
                  _loadLessonById(lesson.id, restoreFromSession: false, addToHistory: true);
                },
                icon: const Icon(Icons.play_arrow_rounded, size: 18, color: Colors.black),
                label: Text('Vào Chặng', style: GoogleFonts.lexend(fontSize: 12.5, color: Colors.black, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _amberAccent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
