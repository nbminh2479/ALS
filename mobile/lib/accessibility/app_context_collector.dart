import '../core/services/supabase_service.dart';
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

  String get currentTabScreen => _currentTabScreen;

  /// Cập nhật danh sách audio item hiển thị đầy đủ
  void setVisibleAudioItems(List<Map<String, dynamic>> items) {
    _visibleAudioItems = List.from(items);
    _visibleAudioTitles = items.map((e) => (e['title'] ?? '').toString()).where((t) => t.isNotEmpty).toList();
  }

  /// Cập nhật danh sách tiêu đề audio đang hiển thị trên màn hình hiện tại
  void setVisibleAudioTitles(List<String> titles) {
    _visibleAudioTitles = List.from(titles);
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

    if (_visibleAudioItems.isNotEmpty) {
      int idx = 1;
      payload['visibleAudioDetails'] = _visibleAudioItems.take(15).map((item) {
        return {
          'orderIndex': idx++,
          'id': item['id']?.toString() ?? '',
          'title': item['title']?.toString() ?? '',
          'creatorName': item['creatorName']?.toString() ?? item['creator_name']?.toString() ?? (item['profiles'] is Map ? item['profiles']['full_name']?.toString() : null) ?? 'Tác giả',
          'listenCount': (item['listenCount'] ?? item['listen_count'] as num?)?.toInt() ?? 0,
          'likeCount': (item['likeCount'] ?? item['like_count'] as num?)?.toInt() ?? 0,
          'durationSeconds': (item['durationSeconds'] ?? item['duration_seconds'] as num?)?.toInt() ?? 0,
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
      'appLanguage': 'Tiếng Việt',
    };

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
    if (_visiblePlaylists.isNotEmpty) {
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

  String get currentScreen => _currentScreen;
  List<String> get visibleAudioTitles => _visibleAudioTitles;
  List<Map<String, dynamic>> get visibleAudioItems => _visibleAudioItems;
  Map<String, dynamic> get playerState => _playerState;
}
