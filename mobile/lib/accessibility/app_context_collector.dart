import 'package:flutter/widgets.dart';
import '../core/services/supabase_service.dart';
import '../presentation/screens/notification/notification_screen.dart';
import 'system_settings_manager.dart';

/// Class quản lý và thu thập ngữ cảnh ứng dụng (Screen, List Audio, Player State)
/// để gửi kèm trong request AI Voice Assistant.
class AppContextCollector {
  AppContextCollector._();
  static final AppContextCollector instance = AppContextCollector._();

  String _currentScreen = 'home_tab';
  String _currentTabScreen = 'home_tab';
  List<String> _visibleAudioTitles = [];
  List<Map<String, dynamic>> _visibleAudioItems = [];
  String? _continueListeningLessonId;
  Map<String, dynamic>? _activePlayingLesson;

  ScrollController? _activeScrollController;
  final Map<String, ScrollController> _screenScrollControllers = {};
  final List<ScrollController> _scrollControllerStack = [];

  /// Đăng ký ScrollController của màn hình hiện tại đang hiển thị
  void registerScrollController(ScrollController controller, {String? screenKey}) {
    _activeScrollController = controller;
    if (screenKey != null && screenKey.isNotEmpty) {
      _screenScrollControllers[screenKey] = controller;
    }
    if (!_scrollControllerStack.contains(controller)) {
      _scrollControllerStack.add(controller);
    }
  }

  /// Hủy đăng ký ScrollController khi màn hình đóng/dispose
  void unregisterScrollController(ScrollController controller, {String? screenKey}) {
    if (screenKey != null && screenKey.isNotEmpty) {
      _screenScrollControllers.remove(screenKey);
    }
    _scrollControllerStack.remove(controller);
    if (_activeScrollController == controller) {
      _activeScrollController = _scrollControllerStack.isNotEmpty ? _scrollControllerStack.last : null;
    }
  }

  /// Lấy ScrollController đang hiển thị trên màn hình hiện tại
  ScrollController? get activeScrollController {
    // 1. Ưu tiên controller của màn hình hiện tại (currentScreen)
    if (_screenScrollControllers.containsKey(_currentScreen)) {
      final ctrl = _screenScrollControllers[_currentScreen];
      if (ctrl != null && ctrl.hasClients) return ctrl;
    }
    // 2. Ưu tiên controller của tab hiện tại (currentTabScreen)
    if (_screenScrollControllers.containsKey(_currentTabScreen)) {
      final ctrl = _screenScrollControllers[_currentTabScreen];
      if (ctrl != null && ctrl.hasClients) return ctrl;
    }
    // 3. Fallback controller gần nhất có clients
    for (final ctrl in _scrollControllerStack.reversed) {
      if (ctrl.hasClients) return ctrl;
    }
    for (final ctrl in _screenScrollControllers.values.toList().reversed) {
      if (ctrl.hasClients) return ctrl;
    }
    return _activeScrollController;
  }

  /// Cuộn trang xuống dưới
  Future<bool> scrollDown({double delta = 450}) async {
    final controller = activeScrollController;
    if (controller != null && controller.hasClients) {
      final max = controller.position.maxScrollExtent;
      final current = controller.offset;
      if (current >= max - 5) {
        debugPrint('[AppContextCollector] Already at bottom (offset=$current, max=$max)');
        return false;
      }
      final target = (current + delta).clamp(0.0, max);
      debugPrint('[AppContextCollector] Scrolling down from $current to $target (max=$max)');
      await controller.animateTo(
        target,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
      return true;
    }
    debugPrint('[AppContextCollector] scrollDown failed: activeScrollController=$controller hasClients=${controller?.hasClients}');
    return false;
  }

  /// Cuộn trang lên trên
  Future<bool> scrollUp({double delta = 450}) async {
    final controller = activeScrollController;
    if (controller != null && controller.hasClients) {
      final max = controller.position.maxScrollExtent;
      final current = controller.offset;
      if (current <= 5) {
        debugPrint('[AppContextCollector] Already at top (offset=$current)');
        return false;
      }
      final target = (current - delta).clamp(0.0, max);
      debugPrint('[AppContextCollector] Scrolling up from $current to $target');
      await controller.animateTo(
        target,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
      return true;
    }
    return false;
  }

  /// Cuộn về đầu trang
  Future<bool> scrollToTop() async {
    final controller = activeScrollController;
    if (controller != null && controller.hasClients) {
      await controller.animateTo(
        0.0,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
      );
      return true;
    }
    return false;
  }

  /// Cuộn xuống cuối cùng của trang
  Future<bool> scrollToBottom() async {
    final controller = activeScrollController;
    if (controller != null && controller.hasClients) {
      await controller.animateTo(
        controller.position.maxScrollExtent,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
      );
      return true;
    }
    return false;
  }

  /// Lấy mô tả chi tiết vị trí cuộn hiện tại của màn hình
  String getScrollPositionDescription() {
    final controller = activeScrollController;
    if (controller != null && controller.hasClients) {
      final max = controller.position.maxScrollExtent;
      final offset = controller.offset;
      if (max <= 0) return 'Toàn bộ nội dung đang nằm trọn trên màn hình.';
      if (offset <= 15) return 'Bạn đang ở ngay đầu trang.';
      if (offset >= max - 15) return 'Bạn đã cuộn xuống cuối cùng của trang.';
      final percent = ((offset / max) * 100).round();
      return 'Bạn đang ở vị trí $percent% của trang (khu vực giữa trang).';
    }
    return 'Vị trí bình thường.';
  }

  final Map<String, dynamic> _playerState = {
    'isPlaying': false,
    'currentTitle': '',
    'positionSeconds': 0,
    'durationSeconds': 0,
    'speed': 1.0,
  };
  Map<String, dynamic>? _activeQuiz;
  String? _channelName;

  /// Đặt tên màn hình hiện tại
  void setCurrentScreen(String screenName, {String? channelName}) {
    _currentScreen = screenName;
    if (channelName != null) {
      _channelName = channelName;
    }
  }

  /// Đặt tên tab màn hình chính hiện tại
  void setCurrentTabScreen(String tabScreenName) {
    _currentTabScreen = tabScreenName;
    _currentScreen = tabScreenName;
  }

  /// Tự động khôi phục tên màn hình về tab chính gần nhất khi đóng audio screen hoặc modal
  void resetToCurrentTabScreen() {
    _currentScreen = _currentTabScreen;
  }

  int lastReadAudioIndex = 0;

  /// Cập nhật danh sách audio item hiển thị đầy đủ
  void setVisibleAudioItems(List<Map<String, dynamic>> items) {
    _visibleAudioItems = List.from(items);
    _visibleAudioTitles = items.map((e) => (e['title'] ?? '').toString()).where((t) => t.isNotEmpty).toList();
    lastReadAudioIndex = 0;
  }

  /// Cập nhật danh sách tiêu đề audio đang hiển thị trên màn hình hiện tại
  void setVisibleAudioTitles(List<String> titles) {
    _visibleAudioTitles = List.from(titles);
    lastReadAudioIndex = 0;
  }

  /// Lấy ID bài học theo vị trí chỉ số 0-indexed trong danh sách hiển thị hoặc lịch sử
  String? getLessonIdAtIndex(int index) {
    if (index >= 0 && index < _visibleAudioItems.length) {
      return _visibleAudioItems[index]['id']?.toString();
    }
    if (index >= 0 && index < _recentHistoryList.length) {
      return _recentHistoryList[index]['id']?.toString();
    }
    return null;
  }

  /// Lấy Map chi tiết bài học theo vị trí chỉ số 0-indexed
  Map<String, dynamic>? getLessonItemAtIndex(int index) {
    if (index >= 0 && index < _visibleAudioItems.length) {
      return _visibleAudioItems[index];
    }
    if (index >= 0 && index < _recentHistoryList.length) {
      return _recentHistoryList[index];
    }
    return null;
  }

  /// Đặt ID bài học nghe dang dở
  void setContinueListeningLessonId(String? lessonId) {
    _continueListeningLessonId = lessonId;
  }

  String? get continueListeningLessonId => _continueListeningLessonId;

  List<Map<String, dynamic>> _recentHistoryList = [];

  /// Cập nhật danh sách lịch sử nghe gần đây (Mới nhất ở index 0)
  void setRecentHistory(List<Map<String, dynamic>> items) {
    _recentHistoryList = List.from(items);
    if (_recentHistoryList.isNotEmpty) {
      _continueListeningLessonId = _recentHistoryList.first['id']?.toString();
    }
  }

  /// Đẩy bài học vừa phát vào vị trí index 0 (mới nghe nhất)
  void pushRecentHistory({required String id, required String title, String? creatorName}) {
    _recentHistoryList.removeWhere((item) => item['id']?.toString() == id);
    _recentHistoryList.insert(0, {
      'id': id,
      'title': title,
      'creatorName': creatorName ?? '',
    });
    if (_recentHistoryList.length > 10) {
      _recentHistoryList = _recentHistoryList.sublist(0, 10);
    }
    _continueListeningLessonId = id;
  }

  List<Map<String, dynamic>> get recentHistory => _recentHistoryList;

  /// Đặt thông tin bài học đang mở trong AudioScreen
  void setActivePlayingLesson({
    required String id,
    required String title,
    required String creatorId,
    String? creatorName,
  }) {
    _activePlayingLesson = {
      'id': id,
      'title': title,
      'creatorId': creatorId,
      'creatorName': creatorName,
    };
    _playerState['currentTitle'] = title;
    _playerState['creatorId'] = creatorId;
    _playerState['creatorName'] = creatorName;
    pushRecentHistory(id: id, title: title, creatorName: creatorName);
  }

  Map<String, dynamic>? get activePlayingLesson => _activePlayingLesson;

  /// Cập nhật trạng thái Trình phát âm thanh
  void updatePlayerState({
    bool? isPlaying,
    String? currentTitle,
    int? positionSeconds,
    int? durationSeconds,
    double? speed,
    int? likeCount,
    int? listenCount,
    bool? isFavorite,
    bool? isSavedInPlaylist,
    String? creatorName,
  }) {
    if (isPlaying != null) _playerState['isPlaying'] = isPlaying;
    if (currentTitle != null) _playerState['currentTitle'] = currentTitle;
    if (positionSeconds != null) _playerState['positionSeconds'] = positionSeconds;
    if (durationSeconds != null) _playerState['durationSeconds'] = durationSeconds;
    if (speed != null) _playerState['speed'] = speed;
    if (likeCount != null) _playerState['likeCount'] = likeCount;
    if (listenCount != null) _playerState['listenCount'] = listenCount;
    if (isFavorite != null) _playerState['isFavorite'] = isFavorite;
    if (isSavedInPlaylist != null) _playerState['isSavedInPlaylist'] = isSavedInPlaylist;
    if (creatorName != null) _playerState['creatorName'] = creatorName;
  }

  /// Cập nhật thông tin bài trắc nghiệm đang hiển thị
  void setActiveQuiz(Map<String, dynamic>? quizData) {
    _activeQuiz = quizData;
  }

  Map<String, dynamic>? get activeQuiz => _activeQuiz;

  List<Map<String, dynamic>> _visiblePlaylists = [];
  List<Map<String, dynamic>> _followedChannels = [];
  List<Map<String, dynamic>> _visibleTopics = [];
  String? _selectedTopicName;
  String? _activePlaylistId;
  String? _activePlaylistName;
  List<Map<String, dynamic>> _activePlaylistItems = [];

  // Creator Channel specific context
  int _creatorChannelActiveTab = 0;
  Map<String, dynamic>? _creatorChannelSummary;
  List<Map<String, dynamic>> _creatorChannelRoadmaps = [];
  List<Map<String, dynamic>> _creatorChannelTopMembers = [];
  Map<String, dynamic>? _creatorChannelCommunity;
  Map<String, dynamic>? _historyGroupedContext;

  void setVisiblePlaylists(List<Map<String, dynamic>> playlists) {
    _visiblePlaylists = List.from(playlists);
  }

  void setVisibleTopics(List<Map<String, dynamic>> topics, {String? selectedTopicName}) {
    _visibleTopics = List.from(topics);
    if (selectedTopicName == null || selectedTopicName.isEmpty || selectedTopicName == 'Tất cả') {
      _selectedTopicName = 'Đề xuất dành cho bạn';
    } else {
      _selectedTopicName = selectedTopicName;
    }
  }

  void setActivePlaylist(String? name, List<Map<String, dynamic>> items, {String? id}) {
    _activePlaylistName = name;
    _activePlaylistItems = List.from(items);
    if (id != null) _activePlaylistId = id;
  }

  List<Map<String, dynamic>> _joinedCommunities = [];
  List<Map<String, dynamic>> _visibleCommunities = [];

  void setCommunityContext({
    List<Map<String, dynamic>>? joinedCommunities,
    List<Map<String, dynamic>>? visibleCommunities,
  }) {
    if (joinedCommunities != null) _joinedCommunities = List.from(joinedCommunities);
    if (visibleCommunities != null) _visibleCommunities = List.from(visibleCommunities);
  }

  void setFollowedChannels(List<Map<String, dynamic>> channels) {
    _followedChannels = List.from(channels);
  }

  void setHistoryGroupedContext(Map<String, dynamic> groupedPayload) {
    _historyGroupedContext = Map.from(groupedPayload);
  }

  void setCreatorChannelContext({
    required int activeTab,
    required Map<String, dynamic> summary,
    List<Map<String, dynamic>>? roadmaps,
    List<Map<String, dynamic>>? topMembers,
    Map<String, dynamic>? community,
  }) {
    _creatorChannelActiveTab = activeTab;
    _creatorChannelSummary = summary;
    if (roadmaps != null) _creatorChannelRoadmaps = List.from(roadmaps);
    if (topMembers != null) _creatorChannelTopMembers = List.from(topMembers);
    _creatorChannelCommunity = community;
  }

  List<Map<String, dynamic>> get visiblePlaylists => _visiblePlaylists;
  List<Map<String, dynamic>> get visibleTopics => _visibleTopics;
  String? get selectedTopicName => _selectedTopicName;
  List<Map<String, dynamic>> get followedChannels => _followedChannels;
  String? get activePlaylistName => _activePlaylistName;
  String? get activePlaylistId => _activePlaylistId;
  List<Map<String, dynamic>> get activePlaylistItems => _activePlaylistItems;
  int get creatorChannelActiveTab => _creatorChannelActiveTab;
  Map<String, dynamic>? get creatorChannelSummary => _creatorChannelSummary;
  List<Map<String, dynamic>> get creatorChannelRoadmaps => _creatorChannelRoadmaps;
  List<Map<String, dynamic>> get creatorChannelTopMembers => _creatorChannelTopMembers;
  Map<String, dynamic>? get creatorChannelCommunity => _creatorChannelCommunity;

  String? _searchQuery;
  List<String> _matchedChannelNames = [];

  void setSearchContext({String? query, List<String>? channelNames}) {
    _searchQuery = query;
    _matchedChannelNames = channelNames != null ? List.from(channelNames) : [];
  }

  String? get searchQuery => _searchQuery;
  List<String> get matchedChannelNames => _matchedChannelNames;

  String? _userProfileName;

  void setUserProfileName(String name) {
    _userProfileName = name;
  }

  String? get userProfileName => _userProfileName;
  List<Map<String, dynamic>> get recentHistoryList => _recentHistoryList;

  /// Lấy toàn bộ Map ngữ cảnh để gửi lên Server Gemini AI (Rút gọn tối ưu dung lượng)
  Map<String, dynamic> collectPayload() {
    final now = DateTime.now();
    final daysOfWeek = ['Chủ Nhật', 'Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm', 'Thứ Sáu', 'Thứ Bảy'];
    final dayOfWeek = daysOfWeek[now.weekday % 7];
    final hour = now.hour.toString().padLeft(2, '0');
    final minute = now.minute.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');
    final month = now.month.toString().padLeft(2, '0');
    final year = now.year;

    final payload = <String, dynamic>{
      'currentScreen': _currentScreen,
      'visibleAudioTitles': _visibleAudioTitles.take(15).toList(),
      'playerState': _playerState,
      'deviceTime': {
        'formatted': '$hour:$minute, $dayOfWeek, ngày $day/$month/$year',
        'hour': now.hour,
        'minute': now.minute,
        'dayOfWeek': dayOfWeek,
        'day': now.day,
        'month': now.month,
        'year': year,
      },
    };

  String formatDuration(int seconds) {
    if (seconds <= 0) return '0 giây';
    final m = seconds ~/ 60;
    final s = seconds % 60;
    if (m == 0) return '$s giây';
    if (s == 0) return '$m phút';
    return '$m phút $s giây';
  }

    final playerSecs = (_playerState['durationSeconds'] as num?)?.toInt() ?? 0;
    if (playerSecs > 0) {
      _playerState['formattedDuration'] = formatDuration(playerSecs);
    }

    if (_visibleAudioItems.isNotEmpty && _currentScreen != 'favorite_tab' && _currentScreen != 'playlist_tab') {
      int idx = 1;
      payload['visibleAudioDetails'] = _visibleAudioItems.take(15).map((item) {
        final durationSecs = (item['durationSeconds'] ?? item['duration_seconds'] as num?)?.toInt() ?? 0;
        return {
          'orderIndex': idx++,
          'id': item['id']?.toString() ?? '',
          'title': item['title']?.toString() ?? '',
          'creatorName': item['creatorName']?.toString() ?? item['creator_name']?.toString() ?? (item['profiles'] is Map ? item['profiles']['full_name']?.toString() : null) ?? 'Tác giả',
          'listenCount': (item['listenCount'] ?? item['listen_count'] as num?)?.toInt() ?? 0,
          'likeCount': (item['likeCount'] ?? item['like_count'] as num?)?.toInt() ?? 0,
          'durationSeconds': durationSecs,
          'formattedDuration': formatDuration(durationSecs),
        };
      }).toList();
    }

    final currentUser = SupabaseService.currentUser;
    if (currentUser != null || _userProfileName != null) {
      payload['userProfile'] = {
        'name': _userProfileName ?? currentUser?.userMetadata?['full_name'] ?? currentUser?.email?.split('@')[0] ?? 'Người dùng Audify',
        'email': currentUser?.email ?? '',
      };
    }

    payload['userSettings'] = {
      'speechRate': SystemSettingsManager.instance.speechRate,
      'notificationsEnabled': SystemSettingsManager.instance.isNotificationsEnabled,
      'aiVoiceEnabled': SystemSettingsManager.instance.isAiVoiceEnabled,
      'showFloatingMic': SystemSettingsManager.instance.showFloatingMic,
      'appLanguage': 'Tiếng Việt',
    };

    if (_currentScreen == 'settings_tab') {
      payload['settingsScreenInfo'] = {
        'userName': _userProfileName ?? currentUser?.userMetadata?['full_name'] ?? currentUser?.email?.split('@')[0] ?? 'Người dùng Audify',
        'userEmail': currentUser?.email ?? '',
        'aiVoiceEnabled': SystemSettingsManager.instance.isAiVoiceEnabled,
        'showFloatingMic': SystemSettingsManager.instance.showFloatingMic,
        'notificationsEnabled': SystemSettingsManager.instance.isNotificationsEnabled,
        'speechRate': SystemSettingsManager.instance.speechRate,
        'sections': [
          'Hồ sơ người dùng (Tên hiển thị và Email, Nút đổi tên tài khoản)',
          'Kênh nội dung (Xem danh sách các kênh bạn đang theo dõi)',
          'Lịch sử nghe (Xem lại các bài giảng đã nghe gần đây)',
          'Cài đặt giọng nói phản hồi (Bật/tắt giọng AI phản hồi, Bật/tắt nút Mic AI ở giữa thanh điều hướng, Bật/tắt thông báo bài học & lộ trình, Tùy chỉnh tốc độ đọc AI)',
          'Đăng xuất tài khoản'
        ]
      };
    }

    if (_currentScreen == 'channel_tab') {
      payload['followedChannelsScreenInfo'] = {
        'count': _followedChannels.length,
        'channels': _followedChannels.take(15).map((c) => {
          'id': c['id']?.toString() ?? '',
          'name': (c['name'] ?? c['title'] ?? '').toString(),
          'followerCount': c['followerCount'] ?? 0,
          'lessonCount': c['lessonCount'] ?? 0,
          'bio': c['bio']?.toString() ?? '',
        }).toList(),
      };
    }

    if (_currentScreen == 'history_tab') {
      payload['historyScreenInfo'] = {
        'recentHistoryCount': _recentHistoryList.length,
        'groupedDates': _historyGroupedContext?.keys.toList() ?? [],
        'historyGrouped': _historyGroupedContext ?? {},
        'recentHistory': _recentHistoryList.take(15).toList(),
      };
    }

    if (_currentScreen == 'notification_screen') {
      final activeList = NotificationScreen.activeGetNotificationsHandler?.call() ?? [];
      payload['notificationScreenInfo'] = {
        'totalCount': activeList.length,
        'unreadCount': activeList.where((n) => !n.isRead).length,
        'notifications': activeList.take(15).map((n) => {
          'id': n.id,
          'title': n.title,
          'body': n.body ?? '',
          'isRead': n.isRead,
          'createdAt': n.createdAt.toIso8601String(),
        }).toList(),
      };
    }

    if (_searchQuery != null) {
      payload['searchQuery'] = _searchQuery;
    }
    if (_matchedChannelNames.isNotEmpty) {
      payload['matchedChannelNames'] = _matchedChannelNames;
    }
    if (_visibleTopics.isNotEmpty) {
      payload['visibleTopics'] = _visibleTopics.take(15).map((t) => {
        'id': t['id']?.toString() ?? '',
        'name': t['name']?.toString() ?? '',
      }).toList();
    }
    if (_selectedTopicName != null) {
      payload['selectedTopicName'] = _selectedTopicName;
    }
    if (_recentHistoryList.isNotEmpty) {
      int idx = 1;
      payload['recentHistory'] = _recentHistoryList.take(10).map((item) => {
        'orderIndex': idx++,
        'id': item['id']?.toString() ?? '',
        'title': item['title']?.toString() ?? '',
        'creatorName': item['creatorName']?.toString() ?? '',
      }).toList();
    }
    if (_visiblePlaylists.isNotEmpty && _currentScreen != 'settings_tab') {
      payload['visiblePlaylists'] = _visiblePlaylists.take(10).map((p) => {
        'id': p['id']?.toString() ?? '',
        'name': (p['name'] ?? p['title'] ?? '').toString(),
      }).toList();
    }
    if (_activePlaylistName != null) {
      payload['activePlaylistName'] = _activePlaylistName;
      if (_activePlaylistId != null) payload['activePlaylistId'] = _activePlaylistId;
      payload['activePlaylistItems'] = _activePlaylistItems.take(15).map((item) => {
        'id': item['id']?.toString() ?? '',
        'title': (item['title'] ?? item['name'] ?? '').toString(),
      }).toList();
    }
    if (_followedChannels.isNotEmpty) {
      int idx = 1;
      payload['followedChannels'] = _followedChannels.take(10).map((c) => {
        'orderIndex': idx++,
        'id': c['id']?.toString() ?? '',
        'name': (c['name'] ?? c['full_name'] ?? '').toString(),
      }).toList();
    }
    if (_activePlayingLesson != null) {
      payload['activePlayingLesson'] = _activePlayingLesson;
    }
    if (_continueListeningLessonId != null) {
      payload['continueListeningLessonId'] = _continueListeningLessonId;
    }
    if (_channelName != null) {
      payload['channelName'] = _channelName;
    }
    if (_joinedCommunities.isNotEmpty) {
      int idx = 1;
      payload['joinedCommunities'] = _joinedCommunities.take(10).map((c) => {
        'orderIndex': idx++,
        'id': c['id']?.toString() ?? '',
        'name': c['name']?.toString() ?? '',
        'tier': c['tier']?.toString() ?? '',
        'level': c['level'] ?? 1,
        'pointsContributed': c['pointsContributed'] ?? 0,
        'todayXpContributed': c['todayXpContributed'] ?? 0,
        'streakCount': c['streakCount'] ?? 0,
      }).toList();
    }
    if (_visibleCommunities.isNotEmpty) {
      int idx = 1;
      payload['visibleCommunities'] = _visibleCommunities.take(15).map((c) => {
        'orderIndex': idx++,
        'id': c['id']?.toString() ?? '',
        'name': c['name']?.toString() ?? '',
        'tier': c['tier']?.toString() ?? '',
        'level': c['level'] ?? 1,
        'memberCount': c['memberCount'] ?? 0,
        'seasonPoints': c['seasonPoints'] ?? 0,
        'isJoined': c['isJoined'] == true,
      }).toList();
    }

    if (_activeQuiz != null) {
      payload['activeQuiz'] = _activeQuiz;
    }

    if (_currentScreen == 'creator_channel' || _currentScreen == 'channel_detail_screen') {
      payload['creatorChannelActiveTab'] = _creatorChannelActiveTab;
      if (_creatorChannelSummary != null) {
        payload['creatorChannelSummary'] = _creatorChannelSummary;
      }
      if (_creatorChannelRoadmaps.isNotEmpty) {
        payload['creatorChannelRoadmaps'] = _creatorChannelRoadmaps.take(5).toList();
      }
      if (_creatorChannelTopMembers.isNotEmpty) {
        payload['creatorChannelTopMembers'] = _creatorChannelTopMembers.take(5).toList();
      }
      if (_creatorChannelCommunity != null) {
        payload['creatorChannelCommunity'] = _creatorChannelCommunity;
      }
    }

    if (_currentScreen == 'history_tab' || _currentScreen == 'history') {
      if (_historyGroupedContext != null) {
        payload['historyGrouped'] = _historyGroupedContext;
      }
    }

    return payload;
  }

  /// Đặt lại toàn bộ ngữ cảnh khi đăng xuất hoặc đổi tài khoản
  void reset() {
    _currentScreen = 'home_tab';
    _currentTabScreen = 'home_tab';
    _visibleAudioTitles = [];
    _visibleAudioItems = [];
    _continueListeningLessonId = null;
    _activePlayingLesson = null;
    _visiblePlaylists = [];
    _visibleTopics = [];
    _userProfileName = null;
    _followedChannels = [];
    _visibleCommunities = [];
    _historyGroupedContext = null;
    _activeQuiz = null;
  }

  String get currentScreen => _currentScreen;
  List<String> get visibleAudioTitles => _visibleAudioTitles;
  List<Map<String, dynamic>> get visibleAudioItems => _visibleAudioItems;
  Map<String, dynamic> get playerState => _playerState;
}
