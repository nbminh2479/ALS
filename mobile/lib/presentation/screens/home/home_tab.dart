import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../../core/services/home_data_cache.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/utils/app_formatter.dart';
import '../../../core/utils/app_navigator.dart';
import '../../../data/models/lesson_model.dart';
import '../../../data/models/topic_model.dart';
import '../../../accessibility/app_context_collector.dart';
import '../../../accessibility/global_search_controller.dart';
import '../../../accessibility/system_settings_manager.dart';
import '../audio/audio_screen.dart';
import '../channel/channel_detail_screen.dart';

/// Hallmark Anti-AI-slop & Accessibility Compliant HomeTab Component
class HomeTab extends StatefulWidget {
  const HomeTab({
    super.key,
    required this.searchFieldController,
    required this.searchFieldFocusNode,
    this.searchFieldValidator,
    required this.searchBarHeight,
    required this.searchFieldWidth,
    required this.actionButtonSize,
    required this.sectionSpacing,
  });

  final TextEditingController? searchFieldController;
  final FocusNode? searchFieldFocusNode;
  final String? Function(BuildContext, String?)? searchFieldValidator;
  final double searchBarHeight;
  final double searchFieldWidth;
  final double actionButtonSize;
  final double sectionSpacing;

  static void Function(String? topicId, String topicName)?
  activeSelectTopicHandler;
  static VoidCallback? activeContinueListeningHandler;
  static VoidCallback? activeOpenTopicListHandler;
  static VoidCallback? activeCloseTopicListHandler;
  static bool isTopicModalOpen = false;
  static BuildContext? activeTopicModalContext;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab>
    with AutomaticKeepAliveClientMixin
    implements GlobalSearchDelegate {
  @override
  bool get wantKeepAlive => true;

  // Hallmark Design System Tokens
  static const Color _primaryInk = Color(0xFFFACC15);
  static const Color _amberAccent = Color(0xFFD97706);
  static const Color _surfaceBg = Color(0xFFF6F5FA);
  static const Color _textDark = Color(0xFF111827);

  static const int _homePageSize = 8;
  static const int _searchPoolSize = 300;
  static const String _fastApiUrlDefine = String.fromEnvironment(
    'FASTAPI_URL',
    defaultValue: 'https://als-recommendation-api.onrender.com',
  );
  static const Duration _recommendTimeout = Duration(milliseconds: 1200);
  int _recommendRequestSeq = 0;

  List<Map<String, dynamic>> _lessons = [];
  List<Map<String, dynamic>> _baseLessons = [];
  List<Map<String, dynamic>> _personalizedPool = [];
  List<_SearchEntry> _searchPool = <_SearchEntry>[];
  List<TopicModel> _topics = [];
  Map<String, dynamic>? _continueListeningLesson;

  bool _isLoading = true;
  String? _selectedTopicId; // null = tất cả (gợi ý)
  String _searchQuery = '';

  bool _isSearchSubmitted = false;
  int _searchLessonDisplayLimit = 10;
  List<_MatchedChannel> _searchCreatorResults = <_MatchedChannel>[];
  List<Map<String, dynamic>> _searchLessonResults = <Map<String, dynamic>>[];
  Set<String> _communityLessonIds = {};

  /// Danh sách topic_id mà Khách đã xem (lưu trong bộ nhớ đệm)
  /// Dùng để đề xuất bài học liên quan cho tài khoản Khách (giống YouTube không đăng nhập)
  List<int> _guestViewedTopicIds = [];

  final ScrollController _scrollController = ScrollController();
  final GlobalKey<RefreshIndicatorState> _refreshIndicatorKey =
      GlobalKey<RefreshIndicatorState>();
  bool _isLoadingMore = false;
  bool _hasMore = true;

  Future<void> _fetchCommunityLessonIds() async {
    try {
      final res = await SupabaseService.client
          .from('community_missions')
          .select('lesson_id');
      final ids = <String>{};
      for (final r in (res as List)) {
        final id = r['lesson_id']?.toString();
        if (id != null && id.isNotEmpty) ids.add(id);
      }
      _communityLessonIds = ids;
    } catch (e) {
      debugPrint('[HomeTab] Error fetching community lesson ids: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    AppContextCollector.instance.registerScrollController(
      _scrollController,
      screenKey: 'home_tab',
    );
    HomeTab.activeSelectTopicHandler = (String? id, String name) {
      if (mounted) {
        _onSelectTopic(id, name);
      }
    };
    HomeTab.activeContinueListeningHandler = () {
      if (mounted && _continueListeningLesson != null) {
        final lessonId = _continueListeningLesson!['id']?.toString();
        if (lessonId != null) {
          final navState = AppNavigator.navigatorKey.currentState;
          navState?.push(
            MaterialPageRoute(
              builder: (_) => AudioScreenWidget(lessonId: lessonId),
            ),
          );
        }
      }
    };
    HomeTab.activeOpenTopicListHandler = () {
      if (mounted) {
        FocusScope.of(context).unfocus();
        if (HomeTab.isTopicModalOpen) {
          SystemSettingsManager.instance.speak(
            'Danh sách chọn chủ đề đang được mở trên màn hình.',
          );
        } else {
          _showTopicSelectionModal();
        }
      }
    };
    HomeTab.activeCloseTopicListHandler = () {
      if (mounted) {
        if (HomeTab.isTopicModalOpen &&
            HomeTab.activeTopicModalContext != null) {
          final ctx = HomeTab.activeTopicModalContext;
          HomeTab.isTopicModalOpen = false;
          HomeTab.activeTopicModalContext = null;
          if (ctx != null && ctx.mounted) {
            try {
              Navigator.of(ctx).pop();
            } catch (e) {
              debugPrint('[HomeTab] Error popping topic modal: $e');
            }
          }
          AppContextCollector.instance.resetToCurrentTabScreen();
          SystemSettingsManager.instance.speak(
            'Đã đóng danh sách chọn chủ đề.',
          );
        } else {
          SystemSettingsManager.instance.speak(
            'Danh sách chọn chủ đề chưa được mở.',
          );
        }
      }
    };
    GlobalSearchController.instance.registerDelegate(this);
    widget.searchFieldController?.addListener(_handleSearchChanged);
    AppNavigator.refreshHomeNotifier.addListener(_onRefreshRequested);

    // Tải tức thì từ Bộ nhớ đệm RAM / Local Cache ngay từ Frame 0ms
    final cache = HomeDataCache.instance;
    _guestViewedTopicIds = List.from(cache.guestViewedTopicIds);
    if (cache.hasData) {
      _topics = cache.topics ?? [];
      _continueListeningLesson = cache.continueListeningLesson;
      _baseLessons = cache.personalizedLessons ?? [];
      _lessons = List.from(_baseLessons);
      _isLoading = false;
      _syncTopicsToContext();
    }

    _loadHomeDataFast();
  }

  void _syncTopicsToContext() {
    final list = _topics.map((t) => {'id': t.id, 'name': t.name}).toList();
    final selectedName = _selectedTopicId == null
        ? 'Tất cả'
        : _topics
              .firstWhere(
                (t) => t.id == _selectedTopicId,
                orElse: () =>
                    TopicModel(id: '', name: '', createdAt: DateTime.now()),
              )
              .name;
    AppContextCollector.instance.setVisibleTopics(
      list,
      selectedTopicName: selectedName,
    );
  }

  @override
  void onExecuteSearch(String query) {
    if (!mounted) return;
    widget.searchFieldController?.text = query;
    _performSearch(query);
  }

  @override
  void onClearSearch() {
    if (!mounted) return;
    _clearSearchAndReturnHome();
  }

  void _safeSetState(VoidCallback fn) {
    if (!mounted) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase != SchedulerPhase.idle) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(fn);
      });
    } else {
      setState(fn);
    }
  }

  void _onRefreshRequested() {
    if (!mounted) return;
    _safeSetState(() {
      _selectedTopicId = null;
      _searchQuery = '';
      _isSearchSubmitted = false;
      _searchCreatorResults = [];
      _searchLessonResults = [];
      _syncContinueListeningFromMemory();
    });

    if (_scrollController.hasClients && _scrollController.offset > 0) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void didUpdateWidget(covariant HomeTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.searchFieldController != widget.searchFieldController) {
      oldWidget.searchFieldController?.removeListener(_handleSearchChanged);
      widget.searchFieldController?.addListener(_handleSearchChanged);
    }
  }

  @override
  void dispose() {
    HomeTab.activeSelectTopicHandler = null;
    HomeTab.activeContinueListeningHandler = null;
    HomeTab.activeOpenTopicListHandler = null;
    HomeTab.activeCloseTopicListHandler = null;
    GlobalSearchController.instance.unregisterDelegate(this);
    widget.searchFieldController?.removeListener(_handleSearchChanged);
    AppNavigator.refreshHomeNotifier.removeListener(_onRefreshRequested);
    _scrollController.removeListener(_onScroll);
    AppContextCollector.instance.unregisterScrollController(
      _scrollController,
      screenKey: 'home_tab',
    );
    _scrollController.dispose();
    super.dispose();
  }

  bool _isDataLoading = false;
  DateTime? _lastRefreshTime;

  // ─── Data Loading ──────────────────────────────────────────────────────────

  Future<void> _loadHomeDataFast({bool forceRefresh = false}) async {
    final now = DateTime.now();
    // Chống spam gọi API liên tục: nếu đang nạp hoặc vừa gọi cách đây dưới 450ms thì bỏ qua
    if (_isDataLoading) {
      debugPrint(
        '[HomeTab] Ignore concurrent refresh request: already loading.',
      );
      return;
    }
    if (!forceRefresh &&
        _lastRefreshTime != null &&
        now.difference(_lastRefreshTime!).inMilliseconds < 450) {
      debugPrint('[HomeTab] Ignore rapid spam refresh request: throttled.');
      return;
    }
    _lastRefreshTime = now;
    _isDataLoading = true;

    final totalSw = Stopwatch()..start();
    try {
      debugPrint('[HomeTab] 🚀 ===== BẮT ĐẦU TẢI DỮ LIỆU TRANG CHỦ =====');
      debugPrint('[HomeTab] currentUserId: ${SupabaseService.currentUserId}');
      debugPrint('[HomeTab] guestViewedTopicIds: $_guestViewedTopicIds');

      if (_baseLessons.isEmpty) {
        setState(() => _isLoading = true);
      }

      final swCommunity = Stopwatch()..start();
      final swTopics = Stopwatch()..start();
      final swContinue = Stopwatch()..start();
      final swLessons = Stopwatch()..start();

      final communityFuture = _fetchCommunityLessonIds().then((_) {
        debugPrint(
          '[HomeTab] ⏱️ Tải Community Lesson IDs trong: ${swCommunity.elapsedMilliseconds}ms (${_communityLessonIds.length} bài)',
        );
      });

      final topicsFuture = _fetchTopics().then((_) {
        debugPrint(
          '[HomeTab] ⏱️ Tải Danh sách Chủ đề trong: ${swTopics.elapsedMilliseconds}ms (${_topics.length} topics)',
        );
      });

      final continueFuture = _fetchContinueListening().then((_) {
        debugPrint(
          '[HomeTab] ⏱️ Tải Bài Đang nghe dở trong: ${swContinue.elapsedMilliseconds}ms (${_continueListeningLesson?['title'] ?? 'Không có'})',
        );
      });

      final lessonFetchFuture =
          ((_selectedTopicId == null)
                  ? _fetchPersonalizedLessons()
                  : _fetchLessonsByTopic(_selectedTopicId!))
              .then((_) {
                if (mounted && _isLoading) {
                  setState(() => _isLoading = false);
                }
                debugPrint(
                  '[HomeTab] ⏱️ Tải Bài học gợi ý trong: ${swLessons.elapsedMilliseconds}ms (${_baseLessons.length} bài)',
                );
              });

      await Future.wait([
        communityFuture,
        topicsFuture,
        continueFuture,
        lessonFetchFuture,
      ]);

      if (!mounted) return;
      setState(() => _isLoading = false);
      debugPrint(
        '[HomeTab] 🚀 Tải xong toàn bộ dữ liệu Trang chủ trong: ${totalSw.elapsedMilliseconds}ms (Hiển thị ${_baseLessons.length} bài học, ${_topics.length} chủ đề)',
      );

      // Lưu ngầm vào bộ nhớ đệm sau khi cập nhật dữ liệu mới từ Supabase (chỉ khi ở chế độ Đề xuất tất cả)
      if (_selectedTopicId == null) {
        unawaited(
          HomeDataCache.instance.update(
            topics: _topics,
            continueListeningLesson: _continueListeningLesson,
            personalizedLessons: _baseLessons,
          ),
        );
      }

      unawaited(_prefetchSearchPool());
    } catch (e) {
      debugPrint('[HomeTab] Error during _loadHomeDataFast: $e');
    } finally {
      _isDataLoading = false;
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _fetchTopics() async {
    try {
      final response = await SupabaseService.client
          .from('topics')
          .select(
            'id, name, description, icon_url, parent_topic_id, created_at',
          )
          .filter('parent_topic_id', 'is', null)
          .order('name');

      final list = (response as List)
          .map((json) => TopicModel.fromJson(json as Map<String, dynamic>))
          .where(
            (t) =>
                t.name.trim().toLowerCase() != 'notopic' &&
                t.id.trim().toLowerCase() != 'notopic',
          )
          .toList();

      if (mounted) {
        setState(() {
          _topics = list;
        });
        _syncTopicsToContext();
      }
    } catch (e) {
      debugPrint('[HomeTab] Error fetching topics: $e');
    }
  }

  void _syncContinueListeningFromMemory() {
    final active = AppContextCollector.instance.activePlayingLesson;
    if (active != null && active['title'] != null) {
      _safeSetState(() {
        _continueListeningLesson = active;
      });
      HomeDataCache.instance.updateContinueListening(active);
      return;
    }

    final cached = HomeDataCache.instance.continueListeningLesson;
    if (cached != null && cached['title'] != null) {
      _safeSetState(() {
        _continueListeningLesson = cached;
      });
      return;
    }

    final history = AppContextCollector.instance.recentHistory;
    if (history.isNotEmpty) {
      final topHistory = history.first;
      _safeSetState(() {
        _continueListeningLesson = topHistory;
      });
      HomeDataCache.instance.updateContinueListening(topHistory);
    }
  }

  Future<void> _fetchContinueListening() async {
    _syncContinueListeningFromMemory();

    final userId = SupabaseService.currentUserId;
    if (userId == null) return;
    try {
      final historyResponse = await SupabaseService.client
          .from('listening_history')
          .select(
            'lesson_id, listened_at, completed, '
            'lessons(id, title, description, duration_seconds, audio_url, listen_count, topic_id, creator_id, '
            'profiles!lessons_creator_id_fkey(full_name))',
          )
          .eq('user_id', userId)
          .order('listened_at', ascending: false)
          .limit(3);

      if (historyResponse.isNotEmpty) {
        Map<String, dynamic>? selectedLessonData;

        // Lấy bài nghe gần đây nhất theo mốc thời gian listened_at mới nhất
        for (final item in historyResponse) {
          final lessonData = item['lessons'];
          if (lessonData is Map<String, dynamic>) {
            selectedLessonData = Map<String, dynamic>.from(lessonData);
            break;
          }
        }

        if (selectedLessonData != null) {
          final activePlayingId = AppContextCollector
              .instance
              .activePlayingLesson?['id']
              ?.toString();
          final dbLessonId = selectedLessonData['id']?.toString();

          // Chỉ giữ lại khi audio thực sự đang phát trực tiếp trong RAM hiện hành
          if (activePlayingId != null &&
              activePlayingId.isNotEmpty &&
              dbLessonId != activePlayingId) {
            debugPrint(
              '[HomeTab] Active player in progress: Keep current playing lesson ($activePlayingId)',
            );
            return;
          }

          _safeSetState(() {
            _continueListeningLesson = selectedLessonData;
          });
          HomeDataCache.instance.updateContinueListening(selectedLessonData);
          unawaited(_fetchLikeCountsForLessons([selectedLessonData]));
        }
      }
    } catch (e) {
      debugPrint('[HomeTab] Error fetching continue listening: $e');
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    // Chỉ kích hoạt tải thêm khi đang ở màn hình tìm kiếm có nhiều kết quả
    if (_searchQuery.trim().isNotEmpty &&
        pos.pixels > 60 &&
        pos.extentAfter < 120 &&
        !_isLoadingMore &&
        _hasMore &&
        !_isLoading) {
      _loadMoreLessons();
    }
  }

  Future<void> _loadMoreLessons() async {
    if (_isLoadingMore || !_hasMore || _isLoading) return;
    setState(() {
      _isLoadingMore = true;
    });

    try {
      if (_searchQuery.trim().isNotEmpty) {
        // Trong chế độ tìm kiếm: Mở rộng hiển thị thêm 10 bài tiếp theo từ kết quả tìm kiếm đã có
        if (_searchLessonDisplayLimit < _searchLessonResults.length) {
          setState(() {
            _searchLessonDisplayLimit += 10;
          });
          final count = _searchLessonResults.length < _searchLessonDisplayLimit
              ? _searchLessonResults.length
              : _searchLessonDisplayLimit;
          AppContextCollector.instance.setVisibleAudioItems(
            _searchLessonResults.sublist(0, count),
          );
        } else {
          _hasMore = false;
        }
      } else if (_selectedTopicId != null) {
        // Trong chế độ lọc theo Chủ đề: Tải 10 bài tiếp theo từ Supabase Database
        final intTopicId = int.tryParse(_selectedTopicId!);
        final Object queryFilter = intTopicId ?? _selectedTopicId!;
        final from = _lessons.length;
        final to = from + _homePageSize - 1;

        final response = await SupabaseService.client
            .from('lessons')
            .select(
              'id, title, description, duration_seconds, created_at, '
              'listen_count, avg_rating, rating_count, topic_id, creator_id, is_community_only, is_seek_disabled, '
              'profiles!lessons_creator_id_fkey(full_name)',
            )
            .eq('topic_id', queryFilter)
            .eq('is_hidden', false)
            .eq('is_approved', true)
            .neq('is_community_only', true)
            .order('created_at', ascending: false)
            .range(from, to);

        final rawList = List<Map<String, dynamic>>.from(response);
        final cleanList = rawList.where((item) {
          final inMission = _communityLessonIds.contains(
            item['id']?.toString(),
          );
          return !inMission;
        }).toList();

        if (cleanList.isEmpty || cleanList.length < _homePageSize) {
          _hasMore = false;
        }

        if (cleanList.isNotEmpty && mounted) {
          setState(() {
            _lessons.addAll(cleanList);
            _baseLessons = List.from(_lessons);
          });
          AppContextCollector.instance.setVisibleAudioItems(_lessons);
          unawaited(_fetchLikeCountsForLessons(cleanList));
        }
      } else {
        // Trong chế độ Trang chủ Đề xuất: Lấy tiếp 8 bài từ Pool đã xếp hạng hoặc tải thêm từ Supabase
        if (_lessons.length < _personalizedPool.length) {
          final nextBatch = _personalizedPool
              .skip(_lessons.length)
              .take(_homePageSize)
              .toList();

          if (nextBatch.isNotEmpty && mounted) {
            setState(() {
              _lessons.addAll(nextBatch);
              _baseLessons = List.from(_lessons);
              _hasMore = _lessons.length < _personalizedPool.length;
            });
            AppContextCollector.instance.setVisibleAudioItems(_lessons);
            unawaited(_fetchLikeCountsForLessons(nextBatch));
          }
        } else {
          // Nếu đã cuộn hết toàn bộ _personalizedPool, truy vấn thêm các bài khác từ Supabase
          final existingIds = _lessons
              .map((e) => e['id']?.toString())
              .whereType<String>()
              .toSet();

          var query = SupabaseService.client
              .from('lessons')
              .select(
                'id, title, description, duration_seconds, created_at, '
                'listen_count, avg_rating, rating_count, topic_id, creator_id, is_community_only, is_seek_disabled, '
                'profiles!lessons_creator_id_fkey(id, full_name, avatar_url)',
              )
              .eq('is_hidden', false)
              .eq('is_approved', true)
              .neq('is_community_only', true);

          if (existingIds.isNotEmpty) {
            query = query.filter('id', 'not.in', '(${existingIds.join(',')})');
          }

          final response = await query
              .order('created_at', ascending: false)
              .limit(_homePageSize);
          final rawList = List<Map<String, dynamic>>.from(response);
          final cleanList = rawList.where((item) {
            final inMission = _communityLessonIds.contains(
              item['id']?.toString(),
            );
            return !inMission && !existingIds.contains(item['id']?.toString());
          }).toList();

          if (cleanList.isEmpty) {
            _hasMore = false;
          } else if (mounted) {
            setState(() {
              _lessons.addAll(cleanList);
              _baseLessons = List.from(_lessons);
              _hasMore = cleanList.length >= _homePageSize;
            });
            AppContextCollector.instance.setVisibleAudioItems(_lessons);
            unawaited(_fetchLikeCountsForLessons(cleanList));
          }
        }
      }
    } catch (e) {
      debugPrint('[HomeTab] Error loading more lessons: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingMore = false;
        });
      }
    }
  }

  void _onSelectTopic(
    String? topicId,
    String topicName, {
    bool announceAccessibility = false,
  }) {
    HapticFeedback.lightImpact();

    // Nếu bảng chọn danh sách chủ đề đang mở, tự động đóng lại an toàn
    if (HomeTab.isTopicModalOpen && HomeTab.activeTopicModalContext != null) {
      final modalCtx = HomeTab.activeTopicModalContext;
      HomeTab.isTopicModalOpen = false;
      HomeTab.activeTopicModalContext = null;
      try {
        if (modalCtx != null && modalCtx.mounted) {
          Navigator.of(modalCtx).pop();
        }
      } catch (e) {
        debugPrint('[HomeTab] Error popping topic modal: $e');
      }
      AppContextCollector.instance.resetToCurrentTabScreen();
    }

    setState(() {
      _selectedTopicId = topicId;
      _isLoading = true;
      _hasMore = true;
      _isLoadingMore = false;
    });

    _syncTopicsToContext();

    if (announceAccessibility) {
      final announceMsg = topicId == null
          ? 'Đã chọn hiển thị tất cả bài học gợi ý.'
          : 'Đã chọn chủ đề $topicName. Đang tải danh sách bài học.';
      SemanticsService.announce(announceMsg, TextDirection.ltr);
    }

    if (topicId == null) {
      _fetchPersonalizedLessons().then((_) {
        if (mounted) setState(() => _isLoading = false);
      });
    } else {
      _fetchLessonsByTopic(topicId).then((_) {
        if (mounted) setState(() => _isLoading = false);
      });
    }
  }

  Future<void> _fetchLessonsByTopic(String topicId) async {
    try {
      dynamic queryFilter;
      final intTopicId = int.tryParse(topicId);
      queryFilter = intTopicId ?? topicId;

      final response = await SupabaseService.client
          .from('lessons')
          .select(
            'id, title, description, duration_seconds, audio_url, created_at, '
            'listen_count, avg_rating, rating_count, topic_id, creator_id, is_community_only, is_seek_disabled, '
            'profiles!lessons_creator_id_fkey(full_name)',
          )
          .eq('topic_id', queryFilter)
          .eq('is_hidden', false)
          .eq('is_approved', true)
          .neq('is_community_only', true)
          .order('created_at', ascending: false)
          .limit(_homePageSize);

      if (mounted) {
        _setBaseLessons(List<Map<String, dynamic>>.from(response));
      }
    } catch (e) {
      debugPrint('[HomeTab] Error fetching lessons by topic: $e');
      await _fetchLatestLessonsFallback();
    }
  }

  Future<void> _fetchPersonalizedLessons() async {
    try {
      final userId = SupabaseService.currentUserId;
      if (userId == null) {
        // Chế độ Khách: Nếu đã xem ít nhất 1 audio, đề xuất liên quan theo chủ đề đã xem
        return await _fetchGuestRecommendations();
      }

      final swDb = Stopwatch()..start();

      // 1. Chạy SONG SONG các truy vấn Database chính (Listening History + Follows + Candidate Pool)
      final historyFuture = SupabaseService.client
          .from('listening_history')
          .select('lesson_id, lessons(topic_id, creator_id)')
          .eq('user_id', userId)
          .order('listened_at', ascending: false)
          .limit(15);

      final followsFuture = SupabaseService.client
          .from('follows')
          .select('following_id')
          .eq('follower_id', userId);

      final allLessonsFuture = SupabaseService.client
          .from('lessons')
          .select(
            'id, title, description, duration_seconds, created_at, '
            'listen_count, avg_rating, rating_count, topic_id, creator_id, is_community_only, is_seek_disabled, '
            'profiles!lessons_creator_id_fkey(id, full_name, avatar_url)',
          )
          .eq('is_hidden', false)
          .eq('is_approved', true)
          .neq('is_community_only', true)
          .order('created_at', ascending: false)
          .limit(25);

      final results = await Future.wait([
        historyFuture,
        followsFuture,
        allLessonsFuture,
      ]);

      final listenedResponse = results[0] as List;
      final followsResponse = results[1] as List;
      final allLessonsResponse = results[2] as List;

      debugPrint(
        '[HomeTab] ⏱️ [Personalized] DB Queries song song (History + Follows + Lessons) xong trong: ${swDb.elapsedMilliseconds}ms',
      );

      final Set<dynamic> existingIds = {};
      final Set<int> habitTopicIds = {};
      final Set<String> favoriteCreatorIds = {};
      final topicCount = <int, int>{};
      final recentTopicIds = <int>[];

      for (final row in listenedResponse) {
        final id = row['lesson_id'];
        if (id != null) {
          existingIds.add(id);
        }
        final lessonInfo = row['lessons'] as Map<String, dynamic>?;
        if (lessonInfo != null) {
          final tId = lessonInfo['topic_id'];
          if (tId != null && tId is int) {
            habitTopicIds.add(tId);
            topicCount[tId] = (topicCount[tId] ?? 0) + 1;
            if (!recentTopicIds.contains(tId)) {
              recentTopicIds.add(tId);
            }
          }
          final cId = lessonInfo['creator_id']?.toString();
          if (cId != null && cId.isNotEmpty) {
            favoriteCreatorIds.add(cId);
          }
        }
      }

      debugPrint(
        '[HomeTab] ── 1. Đã nghe ${existingIds.length} bài. Topic quen thuộc: $habitTopicIds',
      );

      // 2. Dự đoán chủ đề mở rộng từ mô hình học máy ML trên Render
      if (topicCount.isNotEmpty) {
        final swMl = Stopwatch()..start();
        try {
          final mostFrequentTopic = topicCount.entries
              .reduce((a, b) => a.value > b.value ? a : b)
              .key;
          final excludeList = recentTopicIds
              .where((id) => id != mostFrequentTopic)
              .toList();

          final requestId = ++_recommendRequestSeq;
          final payload = {
            "source_topic_id": mostFrequentTopic,
            "top_k": 10,
            "exclude_ids": excludeList,
            "diversity_method": "softmax",
            "temperature": 0.15,
          };

          final response = await _postPredictWithFallback(
            requestId: requestId,
            payload: payload,
            tag: 'HomeTab-Personalized',
          );

          if (response != null) {
            final data = jsonDecode(response.body);
            final recommendations = data['recommendations'] as List;
            final mlTopicIds = recommendations
                .map((r) => r['topic_id'])
                .whereType<int>()
                .toList();
            habitTopicIds.addAll(mlTopicIds);
            debugPrint(
              '[HomeTab] ⏱️ [Personalized] ML Model mở rộng thêm các topic $mlTopicIds trong: ${swMl.elapsedMilliseconds}ms',
            );
          }
        } catch (e) {
          debugPrint(
            '[HomeTab] ML Predict error (${swMl.elapsedMilliseconds}ms): $e',
          );
        }
      }

      // 3. Xử lý danh sách kênh theo dõi và Candidate Pool
      final List<String> followingIds = followsResponse
          .map((f) => f['following_id'].toString())
          .toList();

      final List<Map<String, dynamic>> allPublicLessons =
          List<Map<String, dynamic>>.from(
            allLessonsResponse,
          ).where((item) => item['is_community_only'] != true).toList();

      final random = Random();

      // Phân loại các nhóm bài học
      final List<Map<String, dynamic>> unheardFollowLessons = [];
      final List<Map<String, dynamic>> unheardPersonalizedLessons = [];
      final List<Map<String, dynamic>> unheardSystemLessons = [];
      final List<Map<String, dynamic>> reListenHabitLessons = [];
      final List<Map<String, dynamic>> otherDiscoveryLessons = [];

      for (final item in allPublicLessons) {
        final id = item['id'];
        final creatorId = item['creator_id']?.toString();
        final topicId = item['topic_id'];
        final isListened = existingIds.contains(id);

        if (!isListened) {
          // Bài CHƯA NGHE
          if (followingIds.isNotEmpty &&
              creatorId != null &&
              followingIds.contains(creatorId)) {
            unheardFollowLessons.add(item);
          } else if ((topicId != null && habitTopicIds.contains(topicId)) ||
              (creatorId != null && favoriteCreatorIds.contains(creatorId))) {
            unheardPersonalizedLessons.add(item);
          } else {
            unheardSystemLessons.add(item);
          }
        } else {
          // Bài ĐÃ NGHE (để gợi ý nghe lại / khám phá)
          if ((topicId != null && habitTopicIds.contains(topicId)) ||
              (creatorId != null && favoriteCreatorIds.contains(creatorId))) {
            reListenHabitLessons.add(item);
          } else {
            otherDiscoveryLessons.add(item);
          }
        }
      }

      // XÁO TRỘN ĐỘNG (Dynamic Shuffle) từng nhóm để mỗi lần làm mới sẽ đổi mới thứ tự và mang lại trải nghiệm mới
      unheardFollowLessons.shuffle(random);
      unheardPersonalizedLessons.shuffle(random);
      unheardSystemLessons.shuffle(random);
      reListenHabitLessons.shuffle(random);
      otherDiscoveryLessons.shuffle(random);

      debugPrint(
        '[HomeTab] ── Thống kê Candidate Pool: Chưa nghe Follow=${unheardFollowLessons.length}, Chưa nghe Sở thích=${unheardPersonalizedLessons.length}, Chưa nghe Hệ thống=${unheardSystemLessons.length}, Nghe lại=${reListenHabitLessons.length}',
      );

      // Hợp nhất danh sách với thứ tự ưu tiên thông minh:
      // 1. Bài CHƯA NGHE từ Kênh Follow
      // 2. Bài CHƯA NGHE theo Đúng Sở thích & ML
      // 3. Bài CHƯA NGHE Mới trên toàn hệ thống
      // 4. Bài Nghe lại theo Đúng Sở thích
      // 5. Bài Khám phá Khác
      final List<Map<String, dynamic>> candidatePool = [
        ...unheardFollowLessons,
        ...unheardPersonalizedLessons,
        ...unheardSystemLessons,
        ...reListenHabitLessons,
        ...otherDiscoveryLessons,
      ];

      final Set<dynamic> addedIds = {};
      final List<Map<String, dynamic>> distinctPool = [];

      for (final item in candidatePool) {
        final id = item['id'];
        if (!addedIds.contains(id)) {
          addedIds.add(id);
          distinctPool.add(item);
        }
      }

      _personalizedPool = distinctPool;
      final initialLessons = _personalizedPool.take(_homePageSize).toList();
      _hasMore = false;
      _isLoadingMore = false;

      if (mounted) {
        _setBaseLessons(initialLessons);
      }
    } catch (e) {
      debugPrint('[HomeTab] Error fetching personalized lessons: $e');
      await _fetchLatestLessonsFallback();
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
    required String tag,
  }) async {
    final uris = _predictUris();

    for (final uri in uris) {
      try {
        debugPrint('[$tag] Calling predict endpoint: $uri');
        final response = await http
            .post(
              uri,
              headers: {"Content-Type": "application/json"},
              body: jsonEncode(payload),
            )
            .timeout(_recommendTimeout);

        if (response.statusCode == 200) {
          debugPrint('[$tag] ✅ Predict SUCCESS from $uri (status 200)');
          return response;
        } else {
          debugPrint(
            '[$tag] ℹ️ Endpoint $uri returned status ${response.statusCode}',
          );
        }
      } catch (error) {
        debugPrint('[$tag] ℹ️ Endpoint $uri waiting/unavailable ($error)');
      }
    }
    debugPrint('[$tag] ℹ️ Using Supabase backup database recommendations.');
    return null;
  }

  bool _isCommunityLesson(Map<String, dynamic> item) {
    final valComm = item['is_community_only'];
    final isComm =
        valComm == true ||
        valComm?.toString().toLowerCase() == 'true' ||
        valComm == 1 ||
        valComm?.toString() == '1' ||
        valComm?.toString() == 't';

    final id = item['id']?.toString();
    final inMission = id != null && _communityLessonIds.contains(id);
    return isComm || inMission;
  }

  List<Map<String, dynamic>> _filterPublicOnly(List<dynamic> rawList) {
    return List<Map<String, dynamic>>.from(
      rawList,
    ).where((item) => !_isCommunityLesson(item)).toList();
  }

  Future<List<Map<String, dynamic>>> _safeFetchLessons({
    String? topicIdFilter,
    List<int>? topicIdsInFilter,
    List<String>? excludeLessonIds,
    int limit = 10,
  }) async {
    debugPrint(
      '[HomeTab][SafeFetch] Query start: topicIdFilter=$topicIdFilter, topicIdsInFilter=$topicIdsInFilter, limit=$limit',
    );

    // Tier 1: Try full query with profile & topic joins
    try {
      var query = SupabaseService.client
          .from('lessons')
          .select(
            'id, title, description, duration_seconds, created_at, '
            'listen_count, avg_rating, rating_count, topic_id, creator_id, is_community_only, is_seek_disabled, '
            'profiles!lessons_creator_id_fkey(id, full_name, avatar_url), '
            'topics(id, name)',
          )
          .neq('is_community_only', true);

      if (topicIdFilter != null) {
        query = query.eq('topic_id', topicIdFilter);
      } else if (topicIdsInFilter != null && topicIdsInFilter.isNotEmpty) {
        query = query.filter(
          'topic_id',
          'in',
          '(${topicIdsInFilter.join(',')})',
        );
      }

      if (excludeLessonIds != null && excludeLessonIds.isNotEmpty) {
        query = query.filter('id', 'not.in', '(${excludeLessonIds.join(',')})');
      }

      final response = await query
          .order('created_at', ascending: false)
          .limit(limit * 2)
          .timeout(const Duration(milliseconds: 2000));
      final list = _filterPublicOnly(response as List);
      final result = list.take(limit).toList();
      debugPrint(
        '[HomeTab][SafeFetch] Tier 1 returned ${result.length} clean public lessons',
      );
      if (result.isNotEmpty) return result;
    } catch (e) {
      debugPrint('[HomeTab][SafeFetch] Tier 1 failed: $e');
    }

    // Tier 2: Safe query without profile join (prevents PostgREST RLS blockage for guest/anon role)
    try {
      var query = SupabaseService.client
          .from('lessons')
          .select(
            'id, title, description, duration_seconds, created_at, '
            'listen_count, avg_rating, rating_count, topic_id, creator_id, is_community_only, is_seek_disabled, '
            'topics(id, name)',
          )
          .neq('is_community_only', true);

      if (topicIdFilter != null) {
        query = query.eq('topic_id', topicIdFilter);
      } else if (topicIdsInFilter != null && topicIdsInFilter.isNotEmpty) {
        query = query.filter(
          'topic_id',
          'in',
          '(${topicIdsInFilter.join(',')})',
        );
      }

      if (excludeLessonIds != null && excludeLessonIds.isNotEmpty) {
        query = query.filter('id', 'not.in', '(${excludeLessonIds.join(',')})');
      }

      final response = await query
          .order('created_at', ascending: false)
          .limit(limit * 2)
          .timeout(const Duration(milliseconds: 1500));
      final list = _filterPublicOnly(response as List);
      final result = list.take(limit).toList();
      debugPrint(
        '[HomeTab][SafeFetch] Tier 2 returned ${result.length} clean public lessons',
      );
      if (result.isNotEmpty) return result;
    } catch (e) {
      debugPrint('[HomeTab][SafeFetch] Tier 2 failed: $e');
    }

    // Tier 3: Direct fallback on lessons table
    try {
      var query = SupabaseService.client
          .from('lessons')
          .select(
            'id, title, description, duration_seconds, created_at, '
            'listen_count, avg_rating, rating_count, topic_id, creator_id, is_community_only, is_seek_disabled',
          )
          .neq('is_community_only', true);
      if (excludeLessonIds != null && excludeLessonIds.isNotEmpty) {
        query = query.filter('id', 'not.in', '(${excludeLessonIds.join(',')})');
      }
      final response = await query
          .order('created_at', ascending: false)
          .limit(limit * 2)
          .timeout(const Duration(milliseconds: 1500));
      final list = _filterPublicOnly(response as List);
      final result = list.take(limit).toList();
      debugPrint(
        '[HomeTab][SafeFetch] Tier 3 returned ${result.length} clean public lessons',
      );
      return result;
    } catch (e) {
      debugPrint('[HomeTab][SafeFetch] Tier 3 failed: $e');
      return [];
    }
  }

  Future<void> _fetchLatestLessonsFallback() async {
    debugPrint('[HomeTab][Guest] ===== FETCH LATEST LESSONS FALLBACK =====');
    try {
      final latestLessons = await _safeFetchLessons(limit: _homePageSize);
      debugPrint(
        '[HomeTab][Guest] SafeFetch fetched ${latestLessons.length} lessons for Guest fallback',
      );

      final cleanLessons = latestLessons
          .where(
            (item) =>
                item['is_community_only'] != true &&
                !_communityLessonIds.contains(item['id']?.toString()),
          )
          .toList();

      debugPrint(
        '[HomeTab][Guest] Clean latest fallback lessons count: ${cleanLessons.length}',
      );

      if (mounted) {
        _setBaseLessons(cleanLessons);
      }
    } catch (e, stackTrace) {
      debugPrint('[HomeTab][Guest] ERROR in _fetchLatestLessonsFallback: $e');
      debugPrint('[HomeTab][Guest] StackTrace: $stackTrace');
    }
  }

  /// Đề xuất bài học cho tài khoản Khách (không cần đăng nhập).
  /// - Lần đầu (chưa xem audio nào): Hiển thị top 10 bài học mới nhất.
  /// - Sau khi xem ít nhất 1 audio: Ưu tiên bài cùng chủ đề đã xem, bổ sung bài mới nhất đủ số lượng.
  /// Cơ chế này giống YouTube khi xem không đăng nhập.
  Future<void> _fetchGuestRecommendations() async {
    debugPrint('[HomeTab][Guest] ===== FETCH GUEST RECOMMENDATIONS =====');
    debugPrint('[HomeTab][Guest] _guestViewedTopicIds: $_guestViewedTopicIds');

    // Chưa xem audio nào → lấy top 10 mới nhất / phổ biến nhất (giống YouTube chưa đăng nhập lần đầu)
    if (_guestViewedTopicIds.isEmpty) {
      debugPrint(
        '[HomeTab][Guest] guestViewedTopicIds is empty -> calling _fetchLatestLessonsFallback()',
      );
      return await _fetchLatestLessonsFallback();
    }

    try {
      final List<Map<String, dynamic>> finalLessons = [];
      final Set<String> existingIds = {};

      // 1. Dùng FastAPI ML để lấy bài gợi ý dựa trên chủ đề Khách đã xem gần nhất (nếu ML service có bật)
      final mostFrequentTopic = _guestViewedTopicIds.first;
      final excludeList = _guestViewedTopicIds
          .where((id) => id != mostFrequentTopic)
          .toList();

      debugPrint(
        '[HomeTab][Guest] Trying FastAPI ML recommendation for source topic: $mostFrequentTopic',
      );

      final requestId = ++_recommendRequestSeq;
      final payload = {
        "source_topic_id": mostFrequentTopic,
        "top_k": _homePageSize,
        "exclude_ids": excludeList,
        "diversity_method": "softmax",
        "temperature": 0.08,
      };

      final response = await _postPredictWithFallback(
        requestId: requestId,
        payload: payload,
        tag: 'HomeTab-Guest',
      );

      if (response != null) {
        final data = jsonDecode(response.body);
        final recommendations = data['recommendations'] as List;
        final topicIds = recommendations
            .map((r) => r['topic_id'])
            .whereType<int>()
            .toList();
        debugPrint('[HomeTab][Guest] FastAPI ML returned topicIds: $topicIds');

        if (topicIds.isNotEmpty) {
          final mlLessons = await _safeFetchLessons(
            topicIdsInFilter: topicIds,
            limit: _homePageSize,
          );
          debugPrint(
            '[HomeTab][Guest] ML topicIds query returned ${mlLessons.length} lessons',
          );

          for (final item in mlLessons) {
            final id = item['id']?.toString();
            if (id != null &&
                item['is_community_only'] != true &&
                !existingIds.contains(id)) {
              existingIds.add(id);
              finalLessons.add(item);
            }
          }
        }
      } else {
        debugPrint(
          '[HomeTab][Guest] FastAPI ML backend unavailable (response is null)',
        );
      }

      // 2. Ưu tiên lấy trực tiếp bài học thuộc các chủ đề Khách đã xem từ Supabase CSDL khi chưa đủ số lượng
      if (finalLessons.length < _homePageSize &&
          _guestViewedTopicIds.isNotEmpty) {
        final viewedTopics = _guestViewedTopicIds.take(5).toList();
        debugPrint(
          '[HomeTab][Guest] Fetching DB lessons directly for viewed topics: $viewedTopics',
        );

        final topicLessons = await _safeFetchLessons(
          topicIdsInFilter: viewedTopics,
          excludeLessonIds: existingIds.toList(),
          limit: _homePageSize - finalLessons.length,
        );

        debugPrint(
          '[HomeTab][Guest] DB query for viewed topics returned ${topicLessons.length} lessons',
        );

        for (final item in topicLessons) {
          final id = item['id']?.toString();
          if (id != null &&
              item['is_community_only'] != true &&
              !existingIds.contains(id)) {
            existingIds.add(id);
            finalLessons.add(item);
          }
        }
      }

      // 3. Nếu vẫn chưa đủ số lượng, bổ sung bài mới nhất / phổ biến toàn cục
      if (finalLessons.length < _homePageSize) {
        final needed = _homePageSize - finalLessons.length;
        debugPrint(
          '[HomeTab][Guest] Backfilling with global latest lessons (need $needed)',
        );

        final backfill = await _safeFetchLessons(
          excludeLessonIds: existingIds.toList(),
          limit: needed,
        );

        debugPrint(
          '[HomeTab][Guest] Global backfill query returned ${backfill.length} lessons',
        );

        for (final item in backfill) {
          final id = item['id']?.toString();
          if (id != null &&
              item['is_community_only'] != true &&
              !existingIds.contains(id)) {
            existingIds.add(id);
            finalLessons.add(item);
          }
        }
      }

      debugPrint(
        '[HomeTab][Guest] Total compiled finalLessons count: ${finalLessons.length}',
      );

      if (mounted) {
        _setBaseLessons(finalLessons);
      }
    } catch (e, stackTrace) {
      debugPrint('[HomeTab][Guest] ERROR in _fetchGuestRecommendations: $e');
      debugPrint('[HomeTab][Guest] StackTrace: $stackTrace');
      await _fetchLatestLessonsFallback();
    }
  }

  Future<void> _prefetchSearchPool() async {
    debugPrint('[HomeTab] ===== PREFETCH SEARCH POOL =====');
    try {
      final poolItems = await _safeFetchLessons(limit: _searchPoolSize);
      final cleanPool = poolItems
          .where(
            (item) =>
                item['is_community_only'] != true &&
                !_communityLessonIds.contains(item['id']?.toString()),
          )
          .toList();

      debugPrint(
        '[HomeTab] Prefetched search pool items count: ${cleanPool.length}',
      );

      if (!mounted) return;
      setState(() {
        _searchPool = cleanPool.map(_toSearchEntry).toList();
      });

      if (_searchQuery.trim().isNotEmpty) {
        _performSearch(_searchQuery);
      }
    } catch (error, stackTrace) {
      debugPrint('[HomeTab] ERROR prefetching search pool: $error');
      debugPrint('[HomeTab] StackTrace: $stackTrace');
    }
  }

  Map<String, int> _likeCounts = {};

  Future<void> _fetchLikeCountsForLessons(
    List<Map<String, dynamic>> lessons,
  ) async {
    final lessonIds = lessons
        .map((e) => e['id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toList();

    if (lessonIds.isEmpty) return;

    try {
      final response = await SupabaseService.client
          .from('playlist_items')
          .select('lesson_id, playlists!inner(is_default_favorite)')
          .inFilter('lesson_id', lessonIds)
          .eq('playlists.is_default_favorite', true);

      final counts = <String, int>{};
      for (final lId in lessonIds) {
        counts[lId] = 0;
      }
      for (final row in response as List) {
        final lId = row['lesson_id']?.toString() ?? '';
        if (lId.isNotEmpty) {
          counts[lId] = (counts[lId] ?? 0) + 1;
        }
      }

      if (mounted) {
        setState(() {
          _likeCounts = {..._likeCounts, ...counts};
        });
      }
    } catch (e) {
      debugPrint('[HomeTab] Error fetching like counts: $e');
    }
  }

  void _setBaseLessons(List<Map<String, dynamic>> lessons) {
    final publicOnly = lessons
        .where((item) => !_isCommunityLesson(item))
        .toList();
    debugPrint(
      '═══════════════════════════════════════════════════════════════',
    );
    debugPrint(
      '[HomeTab] 📻 DANH SÁCH AUDIO NẠP VÀO TRANG CHỦ (${publicOnly.length} bài):',
    );
    for (int i = 0; i < publicOnly.length; i++) {
      final item = publicOnly[i];
      final title = item['title'] ?? 'Không có tiêu đề';
      final creator = item['profiles']?['full_name'] ?? 'Kênh chưa rõ';
      final duration = item['duration_seconds'] ?? 0;
      final topicId = item['topic_id'] ?? 'Chưa rõ';
      debugPrint(
        '  [#${i + 1}] ID: ${item['id']} | Tiêu đề: "$title" | Kênh: "$creator" | Topic: $topicId | Thời lượng: ${duration}s',
      );
    }
    debugPrint(
      '═══════════════════════════════════════════════════════════════',
    );

    setState(() {
      _baseLessons = publicOnly;
      if (_searchQuery.trim().isEmpty) {
        _lessons = publicOnly;
      }
    });
    AppContextCollector.instance.setVisibleAudioItems(publicOnly);
    unawaited(_fetchLikeCountsForLessons(publicOnly));
  }

  void _handleSearchChanged() {
    // Chỉ gọi _safeSetState để cập nhật nút 'X' (xóa từ khóa) trên thanh tìm kiếm
    // KHÔNG tự động lọc kết quả khi đang gõ từng ký tự!
    _safeSetState(() {});
  }

  void _clearSearchAndReturnHome() {
    HapticFeedback.lightImpact();
    widget.searchFieldController?.clear();
    FocusScope.of(context).unfocus();
    GlobalSearchController.instance.isSearchActive.value = false;
    AppContextCollector.instance.setCurrentScreen('home_tab');
    AppContextCollector.instance.setVisibleAudioItems(_baseLessons);
    AppContextCollector.instance.setSearchContext(
      query: null,
      channelNames: [],
    );
    setState(() {
      _selectedTopicId = null;
      _searchQuery = '';
      _isSearchSubmitted = false;
      _searchCreatorResults = [];
      _searchLessonResults = [];
      _lessons = _baseLessons;
    });
    _loadHomeDataFast();
    SemanticsService.announce(
      'Đã làm mới và trở về trang chủ',
      TextDirection.ltr,
    );
  }

  String _cleanVoiceQuery(String rawQuery) {
    var cleaned = rawQuery.trim();
    // Cắt bỏ các từ khẩu lệnh tìm kiếm dư thừa khi dùng giọng nói
    cleaned = cleaned
        .replaceAll(
          RegExp(
            r'^(tìm kiếm|tìm|nghe|phát|mở|bài hát|bài học|audio|nội dung|cho tôi|giúp tôi)\s+',
            caseSensitive: false,
          ),
          '',
        )
        .trim();
    return cleaned.isEmpty ? rawQuery.trim() : cleaned;
  }

  Future<void> _performSearch([String? customQuery]) async {
    final rawQuery = (customQuery ?? widget.searchFieldController?.text ?? '')
        .trim();
    FocusScope.of(context).unfocus();

    if (rawQuery.isEmpty) {
      _clearSearchAndReturnHome();
      return;
    }

    HapticFeedback.mediumImpact();
    final query = _cleanVoiceQuery(rawQuery);
    final normalized = _normalizeText(query).trim();

    final source = _searchPool.isNotEmpty
        ? _searchPool
        : _baseLessons.map(_toSearchEntry).toList();

    debugPrint('[HomeTab][Search] ===== PERFORM SEARCH =====');
    debugPrint(
      '[HomeTab][Search] rawQuery: "$rawQuery", cleaned: "$query", normalized: "$normalized"',
    );
    debugPrint('[HomeTab][Search] RAM pool source count: ${source.length}');

    // 1. Lọc Kênh Tác giả phù hợp từ danh sách bài giảng
    final creatorMap = <String, _MatchedChannel>{};
    for (final entry in source) {
      final raw = entry.raw;
      final profile = raw['profiles'];
      String creatorId =
          (raw['creator_id'] ?? (profile is Map ? profile['id'] : null) ?? '')
              .toString();
      String creatorName = _channelName(raw);
      String? avatarUrl = profile is Map
          ? profile['avatar_url']?.toString()
          : null;

      if (creatorName.isNotEmpty && creatorName != 'Kênh chưa rõ') {
        final normalizedCreator = _normalizeText(creatorName);
        final isMatch =
            normalizedCreator.contains(normalized) ||
            normalized.contains(normalizedCreator) ||
            _fuzzyScore(normalized, normalizedCreator) > 0;

        if (isMatch) {
          final key = creatorId.isNotEmpty ? creatorId : creatorName;
          final existing = creatorMap[key];
          creatorMap[key] = _MatchedChannel(
            id: creatorId.isNotEmpty ? creatorId : key,
            name: creatorName,
            avatarUrl: avatarUrl ?? existing?.avatarUrl,
            lessonCount: (existing?.lessonCount ?? 0) + 1,
          );
        }
      }
    }

    // Nếu lọc từ pool mà chưa thấy kênh tác giả, truy vấn trực tiếp từ bảng profiles của Supabase
    if (creatorMap.isEmpty) {
      try {
        final creatorProfiles = await SupabaseService.client
            .from('profiles')
            .select('id, full_name, avatar_url')
            .ilike('full_name', '%$query%')
            .limit(10);

        for (final p in creatorProfiles as List) {
          final pId = (p['id'] ?? '').toString();
          final pName = (p['full_name'] ?? '').toString();
          if (pId.isNotEmpty && pName.isNotEmpty) {
            creatorMap[pId] = _MatchedChannel(
              id: pId,
              name: pName,
              avatarUrl: p['avatar_url']?.toString(),
              lessonCount: 0,
            );
          }
        }
      } catch (e) {
        debugPrint('[HomeTab] Error fetching creator profiles fallback: $e');
      }
    }

    // 2. Lọc Audio bài giảng phù hợp từ RAM pool (Dynamic Token Fuzzy Matching)
    final scoredLessons = <_ScoredSearchEntry>[];
    for (final entry in source) {
      final score = _fuzzyScore(normalized, entry.searchBlob);
      if (score > 0) {
        scoredLessons.add(_ScoredSearchEntry(entry: entry, score: score));
      }
    }
    scoredLessons.sort((a, b) => b.score.compareTo(a.score));
    final matchedLessons = scoredLessons.map((e) => e.entry.raw).toList();

    // 3. Fallback tìm kiếm mở trực tiếp CSDL Supabase nếu danh sách bài giảng quá ít
    if (matchedLessons.length < 5) {
      try {
        final dbLessons = await SupabaseService.client
            .from('lessons')
            .select(
              'id, title, description, duration_seconds, created_at, '
              'listen_count, avg_rating, rating_count, topic_id, creator_id, is_community_only, is_seek_disabled, '
              'profiles!lessons_creator_id_fkey(id, full_name, avatar_url), '
              'topics(id, name)',
            )
            .eq('is_hidden', false)
            .eq('is_approved', true)
            .neq('is_community_only', true)
            .order('created_at', ascending: false)
            .limit(100);

        final Set<String> existingMatchedIds = matchedLessons
            .map((e) => e['id'].toString())
            .toSet();
        for (final item in dbLessons as List) {
          final id = item['id'].toString();
          if (item['is_community_only'] != true &&
              !existingMatchedIds.contains(id)) {
            final entry = _toSearchEntry(Map<String, dynamic>.from(item));
            if (_fuzzyScore(normalized, entry.searchBlob) > 0) {
              existingMatchedIds.add(id);
              matchedLessons.add(Map<String, dynamic>.from(item));
            }
          }
        }
      } catch (e) {
        debugPrint('[HomeTab] Error fetching DB search lessons fallback: $e');
      }
    }

    GlobalSearchController.instance.isSearchActive.value = true;
    AppContextCollector.instance.setCurrentScreen('search_tab');
    AppContextCollector.instance.setVisibleAudioItems(matchedLessons);
    AppContextCollector.instance.setSearchContext(
      query: rawQuery,
      channelNames: creatorMap.values.map((c) => c.name).toList(),
    );

    if (!mounted) return;
    setState(() {
      _searchQuery = rawQuery;
      _isSearchSubmitted = true;
      _searchLessonDisplayLimit = 12;
      _searchCreatorResults = creatorMap.values.toList();
      _searchLessonResults = matchedLessons;
    });

    final channelCount = _searchCreatorResults.length;
    final lessonCount = _searchLessonResults.length;
    final String finishSpeech;
    if (channelCount == 0 && lessonCount == 0) {
      finishSpeech =
          'Đã tìm kiếm xong. Không tìm thấy bài học nào phù hợp với từ khóa "$rawQuery".';
    } else if (channelCount > 0 && lessonCount > 0) {
      finishSpeech =
          'Đã tìm kiếm xong. Tìm thấy $lessonCount bài học và $channelCount kênh tác giả cho từ khóa "$rawQuery".';
    } else if (lessonCount > 0) {
      finishSpeech =
          'Đã tìm kiếm xong. Tìm thấy $lessonCount bài học cho từ khóa "$rawQuery".';
    } else {
      finishSpeech =
          'Đã tìm kiếm xong. Tìm thấy $channelCount kênh tác giả cho từ khóa "$rawQuery".';
    }

    SemanticsService.announce(finishSpeech, TextDirection.ltr);
    SystemSettingsManager.instance.speak(finishSpeech);
  }

  int _fuzzyScore(String query, String text) {
    if (text.isEmpty || query.isEmpty) return 0;

    final normQuery = _normalizeText(query).trim();
    final normText = _normalizeText(text).trim();

    var score = 0;
    if (normText == normQuery) score += 300;
    if (normText.startsWith(normQuery)) score += 200;
    if (normText.contains(normQuery)) score += 150;
    if (normQuery.contains(normText)) score += 100;

    // Phân tích từ đơn (Token Matching) giúp tìm kiếm mở linh hoạt
    final queryTokens = normQuery
        .split(' ')
        .where((t) => t.length > 1)
        .toList();
    final textTokens = normText.split(' ').where((t) => t.length > 1).toSet();

    int matchTokenCount = 0;
    for (final qToken in queryTokens) {
      if (textTokens.contains(qToken)) {
        matchTokenCount++;
        score += 50;
      } else if (textTokens.any(
        (tToken) => tToken.contains(qToken) || qToken.contains(tToken),
      )) {
        matchTokenCount++;
        score += 25;
      }
    }

    if (queryTokens.isNotEmpty && matchTokenCount > 0) {
      score += (matchTokenCount * 30);
    }

    return score;
  }

  String _normalizeText(String input) {
    final lower = input.toLowerCase();
    const map = <String, String>{
      'à': 'a',
      'á': 'a',
      'ạ': 'a',
      'ả': 'a',
      'ã': 'a',
      'â': 'a',
      'ầ': 'a',
      'ấ': 'a',
      'ậ': 'a',
      'ẩ': 'a',
      'ẫ': 'a',
      'ă': 'a',
      'ằ': 'a',
      'ắ': 'a',
      'ặ': 'a',
      'ẳ': 'a',
      'ẵ': 'a',
      'è': 'e',
      'é': 'e',
      'ẹ': 'e',
      'ẻ': 'e',
      'ẽ': 'e',
      'ê': 'e',
      'ề': 'e',
      'ế': 'e',
      'ệ': 'e',
      'ể': 'e',
      'ễ': 'e',
      'ì': 'i',
      'í': 'i',
      'ị': 'i',
      'ỉ': 'i',
      'ĩ': 'i',
      'ò': 'o',
      'ó': 'o',
      'ọ': 'o',
      'ỏ': 'o',
      'õ': 'o',
      'ô': 'o',
      'ồ': 'o',
      'ố': 'o',
      'ộ': 'o',
      'ổ': 'o',
      'ỗ': 'o',
      'ơ': 'o',
      'ờ': 'o',
      'ớ': 'o',
      'ợ': 'o',
      'ở': 'o',
      'ỡ': 'o',
      'ù': 'u',
      'ú': 'u',
      'ụ': 'u',
      'ủ': 'u',
      'ũ': 'u',
      'ư': 'u',
      'ừ': 'u',
      'ứ': 'u',
      'ự': 'u',
      'ử': 'u',
      'ữ': 'u',
      'ỳ': 'y',
      'ý': 'y',
      'ỵ': 'y',
      'ỷ': 'y',
      'ỹ': 'y',
      'đ': 'd',
    };
    final buffer = StringBuffer();
    for (final rune in lower.runes) {
      final ch = String.fromCharCode(rune);
      buffer.write(map[ch] ?? ch);
    }
    return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  String _channelName(Map<String, dynamic> lesson) {
    final profile = lesson['profiles'];
    if (profile is Map) {
      return (profile['full_name'] ?? 'Kênh chưa rõ').toString();
    }
    return 'Kênh chưa rõ';
  }

  String _topicName(Map<String, dynamic> lesson) {
    final topic = lesson['topics'];
    if (topic is Map) {
      return (topic['name'] ?? '').toString();
    }
    return '';
  }

  _SearchEntry _toSearchEntry(Map<String, dynamic> item) {
    final title = (item['title'] ?? '').toString();
    final description = (item['description'] ?? '').toString();
    final channelName = _channelName(item);
    final topicName = _topicName(item);
    return _SearchEntry(
      raw: item,
      searchBlob: _normalizeText('$title $channelName $topicName $description'),
    );
  }

  Future<void> _onListenAudio(String lessonId) async {
    HapticFeedback.mediumImpact();

    final item = _lessons.firstWhere(
      (e) => e['id']?.toString() == lessonId,
      orElse: () => <String, dynamic>{},
    );

    if (item.isNotEmpty && mounted) {
      setState(() {
        _continueListeningLesson = item;
      });
      AppContextCollector.instance.setContinueListeningLessonId(lessonId);

      // Chế độ Khách: Ghi nhận topic_id để đề xuất bài liên quan khi quay về trang chủ
      if (SupabaseService.currentUserId == null) {
        final topicId = item['topic_id'];
        if (topicId != null) {
          final intTopicId = (topicId is int)
              ? topicId
              : int.tryParse(topicId.toString());
          if (intTopicId != null) {
            _guestViewedTopicIds.remove(intTopicId);
            _guestViewedTopicIds.insert(0, intTopicId);
            // Giữ tối đa 20 topic gần nhất
            if (_guestViewedTopicIds.length > 20) {
              _guestViewedTopicIds.removeRange(20, _guestViewedTopicIds.length);
            }
            HomeDataCache.instance.updateGuestViewedTopics(
              _guestViewedTopicIds,
            );
          }
        }
      }
    }

    LessonModel? initialLesson;
    if (item.isNotEmpty) {
      try {
        initialLesson = LessonModel.fromJson(item);
      } catch (e) {
        debugPrint('[HomeTab] Error parsing initialLesson: $e');
      }
    }

    final initialListenCount = (item['listen_count'] as num?)?.toInt() ?? 0;
    final initialLikeCount = _likeCounts[lessonId] ?? 0;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AudioScreenWidget(
          lessonId: lessonId,
          initialLesson: initialLesson,
          initialListenCount: initialListenCount,
          initialLikeCount: initialLikeCount,
        ),
      ),
    );

    if (!mounted) return;

    // Tự động làm mới dữ liệu Trang chủ ngay khi quay lại từ màn hình nghe Audio
    await _loadHomeDataFast(forceRefresh: true);
  }

  String _formatDuration(dynamic seconds) {
    if (seconds == null) return '';
    final sec = (seconds is num)
        ? seconds.toInt()
        : int.tryParse(seconds.toString()) ?? 0;
    if (sec <= 0) return '';
    final mins = (sec ~/ 60).toString().padLeft(2, '0');
    final remainingSecs = (sec % 60).toString().padLeft(2, '0');
    return '$mins:$remainingSecs';
  }

  // ─── Build Method ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final textTheme = Theme.of(context).textTheme;

    // Trạng thái Hiển thị Trang Kết quả Tìm kiếm (Đã submit từ khóa)
    if (_isSearchSubmitted && _searchQuery.trim().isNotEmpty) {
      return Container(color: _surfaceBg, child: _buildSearchResultsBody());
    }

    // Trạng thái Trang chủ mặc định
    return Container(
      color: _surfaceBg,
      child: RefreshIndicator(
        key: _refreshIndicatorKey,
        color: const Color(0xFFD97706),
        backgroundColor: Colors.white,
        strokeWidth: 3.0,
        onRefresh: () => _loadHomeDataFast(forceRefresh: true),
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // 1. Thanh tìm kiếm
            SliverToBoxAdapter(child: _buildSearchBar()),

            // Spacer
            const SliverToBoxAdapter(child: SizedBox(height: 12)),

            // Nếu đang trong trạng thái tải dữ liệu ban đầu -> Hiển thị Skeleton Loading toàn trang
            if (_isLoading)
              const SliverToBoxAdapter(child: _HomeSkeletonWidget())
            else ...[
              // 2. Section Bài học đang nghe dở (Spotlight Hero) — Ẩn khi chế độ Khách
              if (_continueListeningLesson != null &&
                  _searchQuery.trim().isEmpty &&
                  SupabaseService.currentUserId != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _buildContinueListeningCard(),
                  ),
                ),

              // 3. Section Carousel Chọn Chủ Đề Học Tập
              if (_searchQuery.trim().isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: _buildTopicSelectorSection(),
                  ),
                ),

              // 4. Tiêu đề danh sách bài học
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
                  child: _buildSectionHeader(),
                ),
              ),

              // 5. Danh sách 8 bài học audio dạng Hallmark Accessible List
              if (_lessons.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _buildEmptyState(textTheme),
                )
              else ...[
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 8),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      return _buildLessonCard(_lessons[index]);
                    }, childCount: _lessons.length),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 110)),
              ],
            ],
          ],
        ),
      ),
    );
  }

  // ─── Sub-widgets ───────────────────────────────────────────────────────────

  /// Giao diện Trang Kết Quả Tìm Kiếm (Phân biệt rõ Kênh tác giả & Audio bài giảng)
  Widget _buildSearchResultsBody() {
    final hasCreators = _searchCreatorResults.isNotEmpty;
    final hasLessons = _searchLessonResults.isNotEmpty;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (details) {
        // Thao tác vuốt ngang từ trái sang phải (primaryVelocity > 200) để trở về Trang chủ
        if (details.primaryVelocity != null && details.primaryVelocity! > 200) {
          _clearSearchAndReturnHome();
        }
      },
      child: RefreshIndicator(
        color: _primaryInk,
        onRefresh: () async => _performSearch(_searchQuery),
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // 1. Thanh tìm kiếm nằm trên cùng của vùng kết quả (Luôn hiển thị)
            SliverToBoxAdapter(child: _buildSearchBar()),

            // Spacer ngắn giữa thanh tìm kiếm và nội dung kết quả
            const SliverToBoxAdapter(child: SizedBox(height: 8)),

            // NẾU KHÔNG CÓ KẾT QUẢ TÌM KIẾM
            if (!hasCreators && !hasLessons)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _buildEmptySearchStateContent(),
              )
            else ...[
              // 3. Phân phần 1: KÊNH TÁC GIẢ (Nếu có nội dung trùng khớp)
              if (hasCreators) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFCCFBF1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.account_circle_rounded,
                            size: 20,
                            color: Color(0xFF00897B),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Kênh tác giả',
                          style: GoogleFonts.inter(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: _textDark,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF00897B),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${_searchCreatorResults.length}',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverList(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    return _buildCreatorChannelCard(
                      _searchCreatorResults[index],
                    );
                  }, childCount: _searchCreatorResults.length),
                ),
              ],

              // 4. Phân phần 2: AUDIO BÀI GIẢNG (Nếu có nội dung trùng khớp)
              if (hasLessons) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.headphones_rounded,
                            size: 20,
                            color: _amberAccent,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Audio bài giảng',
                          style: GoogleFonts.inter(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: _textDark,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _amberAccent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${_searchLessonResults.length}',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 24),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final displayedCount =
                            _searchLessonResults.length <
                                _searchLessonDisplayLimit
                            ? _searchLessonResults.length
                            : _searchLessonDisplayLimit;

                        if (index < displayedCount) {
                          return _buildLessonCard(_searchLessonResults[index]);
                        }

                        // Nút Tải thêm bài giảng audio
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: Semantics(
                            button: true,
                            label: 'Tải thêm 12 bài giảng audio tiếp theo',
                            hint:
                                'Chạm đúp để xem thêm các bài giảng audio khác',
                            child: OutlinedButton.icon(
                              onPressed: () {
                                HapticFeedback.lightImpact();
                                setState(() {
                                  _searchLessonDisplayLimit += 12;
                                });
                                final count =
                                    _searchLessonResults.length <
                                        _searchLessonDisplayLimit
                                    ? _searchLessonResults.length
                                    : _searchLessonDisplayLimit;
                                AppContextCollector.instance
                                    .setVisibleAudioItems(
                                      _searchLessonResults.sublist(0, count),
                                    );
                              },
                              icon: const Icon(
                                Icons.expand_more_rounded,
                                color: _textDark,
                                size: 20,
                              ),
                              label: Text(
                                'Tải thêm bài giảng audio (${_searchLessonResults.length - displayedCount} còn lại)',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: _textDark,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                backgroundColor: Colors.white,
                                side: const BorderSide(
                                  color: Color(0xFFE5E3ED),
                                  width: 1.2,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                      childCount:
                          _searchLessonResults.length >
                              _searchLessonDisplayLimit
                          ? _searchLessonDisplayLimit + 1
                          : _searchLessonResults.length,
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  /// Thẻ Kênh Tác giả trong Kết quả Tìm kiếm
  Widget _buildCreatorChannelCard(_MatchedChannel channel) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E3ED), width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Semantics(
        button: true,
        label: 'Kênh tác giả ${channel.name}',
        hint: 'Chạm hai lần để xem trang kênh tác giả',
        child: ExcludeSemantics(
          child: InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CreatorChannelDetailScreen(
                    creatorId: channel.id,
                    creatorName: channel.name,
                    creatorAvatarUrl: channel.avatarUrl,
                  ),
                ),
              );
            },
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: const Color(
                      0xFF00897B,
                    ).withValues(alpha: 0.15),
                    backgroundImage:
                        channel.avatarUrl != null &&
                            channel.avatarUrl!.isNotEmpty
                        ? NetworkImage(channel.avatarUrl!)
                        : null,
                    child:
                        channel.avatarUrl == null || channel.avatarUrl!.isEmpty
                        ? Text(
                            channel.name.isNotEmpty
                                ? channel.name[0].toUpperCase()
                                : 'K',
                            style: GoogleFonts.inter(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF00897B),
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          channel.name,
                          style: GoogleFonts.inter(
                            fontSize: 16.5,
                            fontWeight: FontWeight.bold,
                            color: _textDark,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            const Icon(
                              Icons.mic_rounded,
                              size: 14,
                              color: Color(0xFF00897B),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Kênh tác giả',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF00897B),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F3F8),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE5E3ED)),
                    ),
                    child: Row(
                      children: [
                        Text(
                          'Vào kênh',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: _textDark,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 12,
                          color: _textDark,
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
    );
  }

  /// Trạng thái Nội dung Không tìm thấy Kết quả
  Widget _buildEmptySearchStateContent() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: const BoxDecoration(
                color: Color(0xFFFEF3C7),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.search_off_rounded,
                size: 48,
                color: _amberAccent,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Không tìm thấy kết quả',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Không có kênh tác giả hoặc bài giảng audio nào khớp với từ khóa "$_searchQuery".',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: const Color(0xFF6B7280),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _clearSearchAndReturnHome,
              icon: const Icon(Icons.home_rounded, size: 20),
              label: Text(
                'Trở về Trang chủ',
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _amberAccent,
                foregroundColor: _textDark,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showSearchVoiceDialog() async {
    HapticFeedback.heavyImpact();
    SystemSettingsManager.instance.speak(
      'Đang bật tìm kiếm bằng giọng nói hệ thống. Vui lòng nói từ khóa.',
    );

    final stt.SpeechToText speech = stt.SpeechToText();
    bool isAvailable = false;
    try {
      isAvailable = await speech.initialize(
        onStatus: (status) => debugPrint('[Native STT Status] $status'),
        onError: (error) => debugPrint('[Native STT Error] $error'),
      );
    } catch (e) {
      debugPrint('[Native STT Init Error] $e');
    }

    if (!isAvailable) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Thiết bị chưa bật hoặc không hỗ trợ nhận diện giọng nói Google/Hệ thống.',
            ),
          ),
        );
      }
      return;
    }

    String recognizedKeyword = '';
    bool isDone = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            if (!speech.isListening && !isDone) {
              speech.listen(
                listenOptions: stt.SpeechListenOptions(
                  localeId: 'vi_VN',
                  listenMode: stt.ListenMode.search,
                  onDevice: false,
                ),
                onResult: (result) {
                  final words = result.recognizedWords.trim();
                  if (words.isNotEmpty) {
                    recognizedKeyword = words;
                    if (ctx.mounted) {
                      setDialogState(() {});
                    }
                    if (widget.searchFieldController != null) {
                      widget.searchFieldController!.text = words;
                    }
                  }
                  if (result.finalResult || !speech.isListening) {
                    isDone = true;
                    speech.stop();
                    if (dialogContext.mounted) {
                      Navigator.of(dialogContext).pop();
                    }
                    if (recognizedKeyword.isNotEmpty && mounted) {
                      setState(() {
                        _searchQuery = recognizedKeyword;
                        _isSearchSubmitted = true;
                      });
                      _performSearch(recognizedKeyword);
                      SystemSettingsManager.instance.speak(
                        'Đã tìm kiếm từ khóa $recognizedKeyword',
                      );
                    }
                  }
                },
              );
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              backgroundColor: Colors.white,
              titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 10,
              ),
              actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              title: Row(
                children: [
                  const Icon(
                    Icons.mic_rounded,
                    color: Color(0xFFD97706),
                    size: 26,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tìm kiếm giọng nói hệ thống',
                      style: GoogleFonts.lexend(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF111827),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 12),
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
                  const SizedBox(height: 16),
                  Text(
                    recognizedKeyword.isNotEmpty
                        ? '🗣️ "$recognizedKeyword"'
                        : '🎙️ Đang lắng nghe giọng nói...',
                    style: GoogleFonts.lexend(
                      fontSize: recognizedKeyword.isNotEmpty ? 16 : 14,
                      fontWeight: FontWeight.bold,
                      color: recognizedKeyword.isNotEmpty
                          ? const Color(0xFFD97706)
                          : const Color(0xFF111827),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Nói từ khóa bạn muốn tìm (Ví dụ: "Thiền định", "Flutter")...',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                ],
              ),
              actions: [
                Center(
                  child: TextButton(
                    onPressed: () {
                      isDone = true;
                      speech.stop();
                      if (dialogContext.mounted) {
                        Navigator.of(dialogContext).pop();
                      }
                    },
                    child: Text(
                      'Hủy',
                      style: GoogleFonts.lexend(
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Thanh tìm kiếm kép (Text input + Nút Mic thu âm kết nối Voice Controller toàn cục + Nút 'X' xóa từ khóa)
  Widget _buildSearchBar() {
    final hasText =
        widget.searchFieldController?.text.isNotEmpty == true ||
        _isSearchSubmitted;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          // Text search input field
          Expanded(
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                color: const Color(0xFFF3F3F8),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: const Color(0xFFE5E3ED)),
              ),
              child: Semantics(
                textField: true,
                label: 'Tìm kiếm bài học audio hoặc kênh tác giả',
                hint: 'Nhập từ khóa và ấn nút tìm kiếm trên bàn phím',
                child: TextFormField(
                  controller: widget.searchFieldController,
                  focusNode: widget.searchFieldFocusNode,
                  textInputAction: TextInputAction.search,
                  onFieldSubmitted: (val) => _performSearch(val),
                  decoration: InputDecoration(
                    hintText: 'Tìm bài học, kênh tác giả...',
                    hintStyle: GoogleFonts.inter(
                      fontSize: 15,
                      color: const Color(0xFF9CA3AF),
                    ),
                    prefixIcon: IconButton(
                      icon: const Icon(
                        Icons.search_rounded,
                        color: Color(0xFF6B7280),
                        size: 24,
                      ),
                      onPressed: () => _performSearch(),
                    ),
                    suffixIcon: hasText
                        ? Semantics(
                            button: true,
                            label: 'Xóa từ khóa tìm kiếm và trở về trang chủ',
                            hint:
                                'Chạm đúp để xóa từ khóa tìm kiếm và trở về trang chủ',
                            child: IconButton(
                              icon: const Icon(
                                Icons.cancel_rounded,
                                color: Color(0xFF6B7280),
                                size: 22,
                              ),
                              onPressed: _clearSearchAndReturnHome,
                            ),
                          )
                        : null,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: _textDark,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Nút Voice Recording Mic Button (Kích hoạt Voice Assistant)
          Semantics(
            button: true,
            label: 'Tìm kiếm bằng giọng nói',
            hint: 'Chạm hai lần để bật thu âm nhận diện giọng nói trợ lý AI',
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _primaryInk,
                boxShadow: [
                  BoxShadow(
                    color: _primaryInk.withValues(alpha: 0.35),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () {
                    HapticFeedback.heavyImpact();
                    _showSearchVoiceDialog();
                  },
                  child: const Center(
                    child: Icon(
                      Icons.mic_rounded,
                      color: Color(0xFF111827),
                      size: 26,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Thẻ "Đang nghe dở" Hero Spotlight Card bố trí đồng nhất với danh sách bên dưới
  Widget _buildContinueListeningCard() {
    final item = _continueListeningLesson!;
    final title = item['title'] ?? 'Bài học chưa hoàn thành';
    final lessonId = item['id'].toString();
    final channelName = _channelName(item);
    final durationStr = _formatDuration(item['duration_seconds']);
    final listenCount = (item['listen_count'] as num?)?.toInt() ?? 0;
    final likeCount = _likeCounts[lessonId] ?? 0;

    final spokenDuration = formatDurationSpoken(item['duration_seconds']);

    return Semantics(
      container: true,
      button: true,
      label:
          'Bài học đang nghe dở: $title. Tác giả $channelName. $listenCount lượt nghe. $likeCount lượt thích. Thời lượng $spokenDuration.',
      child: ExcludeSemantics(
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: const LinearGradient(
              colors: [Color(0xFFFACC15), Color(0xFFEAB308)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: _primaryInk.withValues(alpha: 0.3),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              onTap: () => _onListenAudio(lessonId),
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Hàng 1: Badge "ĐANG NGHE DỞ" Nổi bật
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF111827),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '🎧 Audio nghe gần đây',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: const Color(0xFFFACC15),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // 1. Tên bài học ĐẶT DÒNG ĐẦU TIÊN
                              Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF111827),
                                  height: 1.25,
                                ),
                              ),
                              const SizedBox(height: 6),

                              // 2. Tác giả
                              Row(
                                children: [
                                  const Icon(
                                    Icons.record_voice_over_rounded,
                                    size: 14,
                                    color: Color(0xFF1F2937),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      channelName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF1F2937),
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
                                    '$listenCount',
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
                                    color: Color(0xFF991B1B),
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '$likeCount',
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF111827),
                                    ),
                                  ),
                                  if (durationStr.isNotEmpty) ...[
                                    const SizedBox(width: 12),
                                    const Icon(
                                      Icons.access_time_rounded,
                                      size: 13,
                                      color: Color(0xFF1F2937),
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      durationStr,
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF1F2937),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Nút Play đen nổi bật 48x48dp
                        Container(
                          width: 48,
                          height: 48,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0xFF111827),
                          ),
                          child: const Icon(
                            Icons.play_arrow_rounded,
                            size: 32,
                            color: Color(0xFFFACC15),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Phương án 1: Nút Lọc Chủ đề Học tập + Modal Bottom Sheet chiều dọc (Dành cho Người khiếm thị)
  Widget _buildTopicSelectorSection() {
    final selectedTopicName = _selectedTopicId == null
        ? 'Đề xuất dành cho bạn'
        : (_topics
              .firstWhere(
                (t) => t.id == _selectedTopicId,
                orElse: () => TopicModel(
                  id: '',
                  name: 'Tất cả',
                  createdAt: DateTime.now(),
                ),
              )
              .name);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Semantics(
        button: true,
        label: 'Đổi chủ đề. Đang chọn chủ đề $selectedTopicName',
        hint: 'Chạm hai lần để mở bảng danh sách chọn chủ đề',
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5E3ED), width: 1.5),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: _showTopicSelectionModal,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFACC15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.category_rounded,
                        color: Color(0xFF111827),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Chủ đề',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF6B7280),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            selectedTopicName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF111827),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: Color(0xFFD97706),
                        size: 24,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Mở Modal Bottom Sheet danh sách chủ đề theo chiều dọc chuẩn Trợ năng
  void _showTopicSelectionModal() {
    if (HomeTab.isTopicModalOpen) {
      SystemSettingsManager.instance.speak(
        'Danh sách chọn chủ đề đang được mở trên màn hình.',
      );
      return;
    }

    HapticFeedback.mediumImpact();
    HomeTab.isTopicModalOpen = true;
    AppContextCollector.instance.setCurrentScreen('home_topic_modal');
    final modalHeight = MediaQuery.of(context).size.height * 0.55;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isDismissible: true,
      enableDrag: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (modalContext) {
        HomeTab.activeTopicModalContext = modalContext;
        return StatefulBuilder(
          builder: (context, setModalState) {
            final validTopics = _topics
                .where(
                  (t) =>
                      t.name.trim().toLowerCase() != 'notopic' &&
                      t.id.trim().toLowerCase() != 'notopic',
                )
                .toList();
            final itemCount = validTopics.length + 1;

            return SizedBox(
              height: modalHeight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Handle bar vuốt xuống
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
                      label:
                          'Bảng chọn chủ đề. Vuốt lên xuống để xem danh sách và chọn chủ đề',
                      child: Row(
                        children: [
                          const Icon(
                            Icons.category_rounded,
                            color: Color(0xFFD97706),
                            size: 24,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Chọn chủ đề',
                            style: GoogleFonts.inter(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF111827),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Divider(height: 1),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView.separated(
                        itemCount: itemCount,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final isAll = index == 0;
                          final topicName = isAll
                              ? 'Đề xuất dành cho bạn'
                              : validTopics[index - 1].name;
                          final topicId = isAll
                              ? null
                              : validTopics[index - 1].id;
                          final isSelected = _selectedTopicId == topicId;

                          return Semantics(
                            button: true,
                            selected: isSelected,
                            label: 'Chủ đề: $topicName',
                            hint: isSelected
                                ? 'Đang được chọn'
                                : 'Chạm hai lần để chọn bài học thuộc chủ đề $topicName',
                            child: ExcludeSemantics(
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                leading: CircleAvatar(
                                  radius: 18,
                                  backgroundColor: isSelected
                                      ? const Color(0xFFFACC15)
                                      : const Color(0xFFF3F4F6),
                                  child: Icon(
                                    isAll
                                        ? Icons.auto_awesome_rounded
                                        : Icons.collections_bookmark_rounded,
                                    size: 20,
                                    color: const Color(0xFF111827),
                                  ),
                                ),
                                title: Text(
                                  topicName,
                                  style: GoogleFonts.inter(
                                    fontSize: 15,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: isSelected
                                        ? const Color(0xFFD97706)
                                        : const Color(0xFF111827),
                                  ),
                                ),
                                trailing: isSelected
                                    ? const Icon(
                                        Icons.check_circle_rounded,
                                        color: Color(0xFFD97706),
                                        size: 24,
                                      )
                                    : const SizedBox(width: 24, height: 24),
                                onTap: () {
                                  _onSelectTopic(
                                    topicId,
                                    topicName,
                                    announceAccessibility: true,
                                  );
                                },
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    // Đệm dưới rộng rãi (90px) để không bị nút AI Voice che khuất
                    const SizedBox(height: 90),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      HomeTab.isTopicModalOpen = false;
      HomeTab.activeTopicModalContext = null;
      AppContextCollector.instance.resetToCurrentTabScreen();
    });
  }

  /// Tiêu đề section cho danh sách bài học
  Widget _buildSectionHeader() {
    String headerText = 'Đề xuất dành cho bạn';
    if (_searchQuery.trim().isNotEmpty) {
      headerText = 'Kết quả tìm kiếm';
    } else if (_selectedTopicId != null) {
      final selectedTopic = _topics.firstWhere(
        (t) => t.id == _selectedTopicId,
        orElse: () =>
            TopicModel(id: '', name: 'Chủ đề', createdAt: DateTime.now()),
      );
      headerText = 'Chủ đề: ${selectedTopic.name}';
    }

    return Text(
      headerText,
      style: GoogleFonts.inter(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: _textDark,
      ),
    );
  }

  Widget _buildLessonCard(Map<String, dynamic> item) {
    final title = item['title'] ?? 'Không có tiêu đề';
    final subtitle = item['description'] ?? '';
    final channelName = _channelName(item);
    final lessonId = item['id'].toString();
    final durationStr = _formatDuration(item['duration_seconds']);
    final listenCount = (item['listen_count'] as num?)?.toInt() ?? 0;
    final likeCount = _likeCounts[lessonId] ?? 0;

    final spokenDuration = formatDurationSpoken(item['duration_seconds']);

    return RepaintBoundary(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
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
                  'Bài học: $title. Tác giả $channelName. $listenCount lượt nghe. $likeCount lượt thích. Thời lượng $spokenDuration. ${subtitle.isNotEmpty ? 'Mô tả: $subtitle.' : ''}',
              child: ExcludeSemantics(
                child: InkWell(
                  onTap: () => _onListenAudio(lessonId),
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: _textDark,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Row(
                                children: [
                                  Text(
                                    channelName,
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF4B5563),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Icon(
                                    Icons.headphones_rounded,
                                    size: 13,
                                    color: Color(0xFF111827),
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '$listenCount',
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF111827),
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
                                    '$likeCount',
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFFDC2626),
                                    ),
                                  ),
                                  if (durationStr.isNotEmpty) ...[
                                    const SizedBox(width: 12),
                                    const Icon(
                                      Icons.access_time_rounded,
                                      size: 13,
                                      color: Color(0xFF4B5563),
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      durationStr,
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: const Color(0xFF4B5563),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Nút phát Vàng tròn nổi bật 42x42dp
                        Container(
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
                            size: 28,
                            color: Color(0xFF111827),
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
      ),
    );
  }

  /// Khung hiển thị khi không tìm thấy kết quả
  Widget _buildEmptyState(TextTheme textTheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFFEEECFB),
              ),
              child: const Icon(
                Icons.search_off_rounded,
                size: 40,
                color: _primaryInk,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Không tìm thấy',
              style: GoogleFonts.inter(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Vui lòng thử tìm với từ khóa khác, chọn chủ đề khác hoặc dùng nút trợ lý bằng giọng nói.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: const Color(0xFF6B7280),
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchEntry {
  const _SearchEntry({required this.raw, required this.searchBlob});

  final Map<String, dynamic> raw;
  final String searchBlob;
}

class _ScoredSearchEntry {
  const _ScoredSearchEntry({required this.entry, required this.score});

  final _SearchEntry entry;
  final int score;
}

class _MatchedChannel {
  const _MatchedChannel({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.lessonCount = 0,
  });

  final String id;
  final String name;
  final String? avatarUrl;
  final int lessonCount;
}

/// Skeleton Loading Animation Widget cho Trang chủ (Hallmark Redesign & Accessibility Compliant)
class _HomeSkeletonWidget extends StatefulWidget {
  const _HomeSkeletonWidget();

  @override
  State<_HomeSkeletonWidget> createState() => _HomeSkeletonWidgetState();
}

class _HomeSkeletonWidgetState extends State<_HomeSkeletonWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _animation = Tween<double>(
      begin: 0.35,
      end: 0.95,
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
    Color? color,
  }) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        final baseColor = color ?? const Color(0xFFE2E8F0);
        return Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: baseColor.withValues(alpha: _animation.value),
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Continue Listening Hero Card Skeleton (Đồng nhất tone màu xám trắng với toàn trang)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: AnimatedBuilder(
              animation: _animation,
              builder: (context, child) {
                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFE5E3ED),
                      width: 1.2,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x06000000),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildBox(
                        width: 120,
                        height: 22,
                        borderRadius: 8,
                        color: const Color(0xFFCBD5E1),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildBox(
                                  width: double.infinity,
                                  height: 18,
                                  borderRadius: 6,
                                ),
                                const SizedBox(height: 8),
                                _buildBox(
                                  width: 140,
                                  height: 14,
                                  borderRadius: 6,
                                ),
                                const SizedBox(height: 8),
                                _buildBox(
                                  width: 110,
                                  height: 12,
                                  borderRadius: 6,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          _buildBox(
                            width: 48,
                            height: 48,
                            borderRadius: 24,
                            color: const Color(0xFFCBD5E1),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 14),

          // 2. Topic Selector Section Skeleton
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE5E3ED)),
              ),
              child: Row(
                children: [
                  _buildBox(width: 42, height: 42, borderRadius: 12),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildBox(width: 60, height: 12, borderRadius: 4),
                        const SizedBox(height: 6),
                        _buildBox(width: 160, height: 16, borderRadius: 6),
                      ],
                    ),
                  ),
                  _buildBox(width: 36, height: 36, borderRadius: 18),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // 3. Section Header Skeleton
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                _buildBox(width: 24, height: 24, borderRadius: 6),
                const SizedBox(width: 8),
                _buildBox(width: 160, height: 18, borderRadius: 6),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // 4. Lesson Cards List Skeleton (4 items)
          ...List.generate(4, (index) {
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE5E3ED)),
              ),
              child: Row(
                children: [
                  _buildBox(width: 48, height: 48, borderRadius: 24),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildBox(
                          width: double.infinity,
                          height: 16,
                          borderRadius: 6,
                        ),
                        const SizedBox(height: 8),
                        _buildBox(width: 130, height: 13, borderRadius: 4),
                        const SizedBox(height: 8),
                        _buildBox(width: 100, height: 11, borderRadius: 4),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _buildBox(width: 48, height: 26, borderRadius: 8),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
