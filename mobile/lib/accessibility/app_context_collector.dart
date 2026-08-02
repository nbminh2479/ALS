/// Class quản lý và thu thập ngữ cảnh ứng dụng (Screen, List Audio, Player State)
/// để gửi kèm trong request AI Voice Assistant.
class AppContextCollector {
  AppContextCollector._();
  static final AppContextCollector instance = AppContextCollector._();

  String _currentScreen = 'home_tab';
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

  /// Cập nhật danh sách audio item hiển thị đầy đủ
  void setVisibleAudioItems(List<Map<String, dynamic>> items) {
    _visibleAudioItems = List.from(items);
    _visibleAudioTitles = items.map((e) => (e['title'] ?? '').toString()).where((t) => t.isNotEmpty).toList();
  }

  /// Cập nhật danh sách tiêu đề audio đang hiển thị trên màn hình hiện tại
  void setVisibleAudioTitles(List<String> titles) {
    _visibleAudioTitles = List.from(titles);
  }

  /// Lấy ID bài học theo vị trí chỉ số 0-indexed trong danh sách hiển thị
  String? getLessonIdAtIndex(int index) {
    if (index >= 0 && index < _visibleAudioItems.length) {
      return _visibleAudioItems[index]['id']?.toString();
    }
    return null;
  }

  /// Đặt ID bài học nghe dang dở
  void setContinueListeningLessonId(String? lessonId) {
    _continueListeningLessonId = lessonId;
  }

  String? get continueListeningLessonId => _continueListeningLessonId;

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
  }

  Map<String, dynamic>? get activePlayingLesson => _activePlayingLesson;

  /// Cập nhật trạng thái Trình phát âm thanh
  void updatePlayerState({
    bool? isPlaying,
    String? currentTitle,
    int? positionSeconds,
    int? durationSeconds,
    double? speed,
  }) {
    if (isPlaying != null) _playerState['isPlaying'] = isPlaying;
    if (currentTitle != null) _playerState['currentTitle'] = currentTitle;
    if (positionSeconds != null) _playerState['positionSeconds'] = positionSeconds;
    if (durationSeconds != null) _playerState['durationSeconds'] = durationSeconds;
    if (speed != null) _playerState['speed'] = speed;
  }

  /// Cập nhật thông tin bài trắc nghiệm đang hiển thị
  void setActiveQuiz(Map<String, dynamic>? quizData) {
    _activeQuiz = quizData;
  }

  List<Map<String, dynamic>> _visiblePlaylists = [];
  List<Map<String, dynamic>> _followedChannels = [];

  void setVisiblePlaylists(List<Map<String, dynamic>> playlists) {
    _visiblePlaylists = List.from(playlists);
  }

  void setFollowedChannels(List<Map<String, dynamic>> channels) {
    _followedChannels = List.from(channels);
  }

  List<Map<String, dynamic>> get visiblePlaylists => _visiblePlaylists;
  List<Map<String, dynamic>> get followedChannels => _followedChannels;

  /// Lấy toàn bộ Map ngữ cảnh để gửi lên Server Gemini AI
  Map<String, dynamic> collectPayload() {
    final payload = <String, dynamic>{
      'currentScreen': _currentScreen,
      'visibleAudioTitles': _visibleAudioTitles,
      'playerState': _playerState,
    };
    if (_visiblePlaylists.isNotEmpty) {
      payload['visiblePlaylists'] = _visiblePlaylists;
    }
    if (_followedChannels.isNotEmpty) {
      payload['followedChannels'] = _followedChannels;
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
    if (_activeQuiz != null) {
      payload['activeQuiz'] = _activeQuiz;
    }
    return payload;
  }

  String get currentScreen => _currentScreen;
  List<String> get visibleAudioTitles => _visibleAudioTitles;
  List<Map<String, dynamic>> get visibleAudioItems => _visibleAudioItems;
  Map<String, dynamic> get playerState => _playerState;
}
