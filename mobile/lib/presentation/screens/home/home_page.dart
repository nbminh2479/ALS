import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../../../accessibility/voice_command_controller.dart';
import '../../../config/routes/app_routes.dart';
import '../../../core/services/voice_command_service.dart';
import '../../../core/utils/app_navigator.dart';
import '../favorite/favorite_tab.dart';
import '../history/history_tab.dart';
import '../../widgets/voice_command_overlay.dart';
import '../../../core/services/supabase_service.dart';
import '../audio/audio_screen.dart';

import 'home_page_model.dart';
import 'home_tab.dart';
export 'home_page_model.dart';

class HomePageWidget extends StatefulWidget {
  const HomePageWidget({super.key});

  static String routeName = 'HomePage';
  static String routePath = AppRoutes.home;

  @override
  State<HomePageWidget> createState() => _HomePageWidgetState();
}

class _HomePageWidgetState extends State<HomePageWidget>
    with SingleTickerProviderStateMixin {
  late HomePageModel _model;
  late TabController _tabController;
  late VoiceCommandController _voiceController;
  int _lastAnnouncedTabIndex = 0;
  int _currentTabIndex = 0;

  static const List<String> _tabLabels = <String>[
    'Trang chủ',
    'Yêu thích',
    'Kênh nội dung',
    'Lịch sử',
  ];

  /// Map target name → tab index cho điều hướng bằng giọng nói.
  static const Map<String, int> _targetToTabIndex = <String, int>{
    'home_tab': 0,
    'favorite_tab': 1,
    'channel_tab': 2,
    'history_tab': 3,
  };

  final scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _model = HomePageModel()..initState(context);
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(_handleTabChanged);

    _model.searchFieldTextController ??= TextEditingController();
    _model.searchFieldFocusNode ??= FocusNode();

    // ─── Voice Command ───────────────────────────────────────────────────
    _voiceController = VoiceCommandController(
      onNavigationResult: _handleVoiceNavigation,
      onCommentResult: _handleVoiceComment,
      onError: (msg) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(msg)));
      },
    );
    _voiceController.startListeningForVolumeButton();

    AppNavigator.homeTabIndexNotifier.addListener(_onHomeTabNotifierChanged);
  }

  void _onHomeTabNotifierChanged() {
    final newIndex = AppNavigator.homeTabIndexNotifier.value;
    if (newIndex != null && newIndex >= 0 && newIndex < 4) {
      if (!mounted) return;
      setState(() {
        _currentTabIndex = newIndex;
        _lastAnnouncedTabIndex = newIndex;
        _tabController.animateTo(newIndex);
      });

      if (newIndex == 0) {
        AppNavigator.refreshHomeNotifier.value =
            DateTime.now().millisecondsSinceEpoch;
      }

      // Reset sau khi chuyển tab thành công
      AppNavigator.homeTabIndexNotifier.value = null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map<String, dynamic> && args['tabIndex'] != null) {
      final int initialTab = args['tabIndex'];
      if (initialTab >= 0 && initialTab < 4) {
        _currentTabIndex = initialTab;
        _lastAnnouncedTabIndex = initialTab;
        _tabController.index = initialTab;
      }
    }
  }

  @override
  void dispose() {
    AppNavigator.homeTabIndexNotifier.removeListener(_onHomeTabNotifierChanged);
    _voiceController.dispose();
    _tabController.removeListener(_handleTabChanged);
    _tabController.dispose();
    _model.dispose();
    super.dispose();
  }

  // ─── Voice command handlers ──────────────────────────────────────────────

  void _handleVoiceNavigation(VoiceNavigationResult result) async {
    if (!mounted) return;

    final tts = FlutterTts()
      ..setLanguage('vi-VN')
      ..setSpeechRate(0.5);

    if (result.isNotExists) {
      await tts.speak(
        'Trang bạn yêu cầu chuyển đến không tồn tại trong hệ thống.',
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Trang bạn yêu cầu chuyển đến không tồn tại trong hệ thống.',
          ),
        ),
      );
      return;
    }

    if (result.isNavigate) {
      final tabIndex = _targetToTabIndex[result.target];
      if (tabIndex != null) {
        setState(() {
          _currentTabIndex = tabIndex;
          _lastAnnouncedTabIndex = tabIndex;
          _tabController.animateTo(tabIndex);
        });
        final targetName = _getTargetName(result.target);
        await tts.speak('Đã chuyển đến trang $targetName thành công.');
      } else {
        if (result.target == 'audio_tab' || result.target == 'lesson_tab') {
          await _openLatestAudioFromHistory('navigate', tts);
          return;
        }
        _navigateToScreen(result.target, tts);
      }
    } else {
      // intent là media control (next, previous, pause, forward, rewind)
      // Chơi "đường tà đạo": truy xuất bài audio mới nhất từ lịch sử nghe và mở lên
      await _openLatestAudioFromHistory(result.intent, tts);
    }
  }

  Future<void> _openLatestAudioFromHistory(
    String intent,
    FlutterTts tts,
  ) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) {
      await tts.speak('Vui lòng đăng nhập để sử dụng chức năng này.');
      return;
    }

    try {
      final response = await SupabaseService.client
          .from('listening_history')
          .select('lesson_id')
          .eq('user_id', userId)
          .order('listened_at', ascending: false)
          .limit(1);

      final historyList = response as List;

      if (historyList.isNotEmpty) {
        final lessonId = historyList[0]['lesson_id'] as String;
        // Chúng ta giả lập Voice Command "đóng gói" intent vào arguments nếu cần,
        // nhưng hiện tại chỉ cần push tới AudioScreen là đủ. Bên trong AudioScreen,
        // nếu người dùng nói tiếp thì nó sẽ bắt đúng intent.
        // Hoặc ta có thể pass qua tham số. Ở đây, ta cứ mở bài gần nhất lên trước!
        await tts.speak('Đang mở lại đoạn âm thanh gần nhất.');
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AudioScreenWidget(lessonId: lessonId),
          ),
        );
      } else {
        await tts.speak('Chưa có lịch sử nghe âm thanh nào.');
      }
    } catch (e) {
      debugPrint('Error fetching latest audio: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('[LỖI TRUY XUẤT LỊCH SỬ] $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
      await tts.speak('Có lỗi xảy ra khi lấy lịch sử nghe.');
    }
  }

  String _getTargetName(String target) {
    const map = {
      'home_tab': 'trang chủ',
      'favorite_tab': 'yêu thích',
      'channel_tab': 'kênh nội dung',
      'history_tab': 'lịch sử',
      'profile_tab': 'tài khoản',
      'notification_tab': 'thông báo',
      'settings_tab': 'cài đặt',
      'search_tab': 'tìm kiếm',
      'lesson_tab': 'bài học',
      'quiz_tab': 'bài kiểm tra',
      'playlist_tab': 'danh sách phát',
    };
    return map[target] ?? target;
  }

  void _navigateToScreen(String target, FlutterTts tts) async {
    final routeMap = <String, String>{
      'profile_tab': AppRoutes.profile,
      'notification_tab': AppRoutes.notification,
      'settings_tab': AppRoutes.settings,
      'search_tab': AppRoutes.search,
      'quiz_tab': AppRoutes.quiz,
      'playlist_tab': AppRoutes.playlist,
    };

    final route = routeMap[target];
    if (route != null) {
      AppNavigator.goToNextPageNamed(context, route);
      final targetName = _getTargetName(target);
      await tts.speak('Đã chuyển đến trang $targetName thành công.');
    } else {
      await tts.speak(
        'Trang bạn yêu cầu chuyển đến không tồn tại trong hệ thống.',
      );
    }
  }

  void _handleVoiceComment(VoiceCommentResult result) {
    if (!mounted) return;

    if (result.isToxic) {
      SemanticsService.announce(
        'Vui lòng không sử dụng từ ngữ tục tĩu hoặc xúc phạm người khác. '
        'Hãy cải thiện lại từ ngữ và thử lại',
        TextDirection.ltr,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Vui lòng không sử dụng từ ngữ tục tĩu hoặc xúc phạm người khác. '
            'Hãy cải thiện lại từ ngữ và thử lại',
          ),
          duration: Duration(seconds: 5),
        ),
      );
      return;
    }

    if (result.isValid) {
      SemanticsService.announce(
        'Bình luận đã được tạo: ${result.content}',
        TextDirection.ltr,
      );
      _showCommentConfirmDialog(result.content);
    }
  }

  void _showCommentConfirmDialog(String content) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xác nhận bình luận'),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Viết lại'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              // TODO: Gửi bình luận lên server (cần lessonId context)
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Đã đăng bình luận thành công!')),
              );
            },
            child: const Text('Đăng'),
          ),
        ],
      ),
    );
  }

  // ─── Tab handling ────────────────────────────────────────────────────────

  void _handleTabChanged() {
    if (!mounted) return;
    if (_tabController.indexIsChanging) return;

    final currentIndex = _tabController.index;
    if (_lastAnnouncedTabIndex == currentIndex) return;

    _lastAnnouncedTabIndex = currentIndex;
    setState(() {
      _currentTabIndex = currentIndex;
    });

    if (currentIndex == 0) {
      AppNavigator.refreshHomeNotifier.value =
          DateTime.now().millisecondsSinceEpoch;
    }
    _announceCurrentTab();
  }

  void _announceCurrentTab() {
    if (!mounted) return;
    final textDirection = Directionality.maybeOf(context) ?? TextDirection.ltr;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      SemanticsService.announce(
        'Đang ở tab ${_tabLabels[_currentTabIndex]}',
        textDirection,
      );
    });
  }

  // ─── Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Stack(
      children: [
        // ─── Main content ──────────────────────────────────────────────
        GestureDetector(
          onTap: () {
            FocusScope.of(context).unfocus();
            FocusManager.instance.primaryFocus?.unfocus();
          },
          child: Scaffold(
            key: scaffoldKey,
            backgroundColor: const Color(0xFFF3F1FA),

            // ─── Top Header Bar với Semantics Header ───────────────────────
            appBar: PreferredSize(
              preferredSize: const Size.fromHeight(60),
              child: Semantics(
                header: true,
                label: 'Màn hình ${_tabLabels[_currentTabIndex]}',
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: const BoxDecoration(
                    color: Color(0xFF392ACA),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _currentTabIndex == 0 ? 'Home' : _tabLabels[_currentTabIndex],
                          style: GoogleFonts.inter(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        Row(
                          children: [
                            Semantics(
                              button: true,
                              label: 'Thông tin tài khoản cá nhân',
                              hint: 'Chạm đúp để mở hồ sơ tài khoản',
                              child: IconButton(
                                icon: const Icon(Icons.person_rounded, color: Colors.white),
                                onPressed: () {
                                  HapticFeedback.lightImpact();
                                  AppNavigator.goToNextPageNamed(
                                    context,
                                    AppRoutes.profile,
                                  );
                                },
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

            // ─── Body Tabs ──────────────────────────────────────────────────
            body: SafeArea(
              top: false,
              child: TabBarView(
                controller: _tabController,
                children: [
                  HomeTab(
                    searchFieldController: _model.searchFieldTextController,
                    searchFieldFocusNode: _model.searchFieldFocusNode,
                    searchFieldValidator: _model.searchFieldTextControllerValidator,
                    searchBarHeight: 56,
                    searchFieldWidth: 320,
                    actionButtonSize: 44,
                    sectionSpacing: 12,
                  ),
                  const FavoriteTab(),
                  _buildPlaceholderTab(
                    title: 'Trang kênh nội dung',
                    description: 'Danh sách kênh bạn đã theo dõi sẽ hiển thị tại đây.',
                    textTheme: textTheme,
                  ),
                  const HistoryTab(),
                ],
              ),
            ),

            // ─── Floating Mic AI Button Nổi Ở Giữa Dock ───────────────────
            floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
            floatingActionButton: ListenableBuilder(
              listenable: _voiceController,
              builder: (context, _) {
                final isListening = _voiceController.isListening;
                return Semantics(
                  button: true,
                  label: isListening ? 'Dừng thu âm giọng nói AI' : 'Nút trợ lý AI bằng giọng nói',
                  hint: 'Chạm đúp để ${isListening ? "dừng thu âm và gửi câu hỏi" : "bật thu âm nhận diện giọng nói"}',
                  child: Container(
                    width: 74,
                    height: 74,
                    margin: const EdgeInsets.only(top: 14),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isListening ? const Color(0xFFFF4B4B) : const Color(0xFF392ACA),
                      boxShadow: [
                        BoxShadow(
                          color: (isListening ? const Color(0xFFFF4B4B) : const Color(0xFF392ACA)).withOpacity(0.45),
                          blurRadius: 16,
                          spreadRadius: 3,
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
                          _voiceController.toggleRecording();
                        },
                        child: Center(
                          child: Icon(
                            isListening ? Icons.mic_off_rounded : Icons.mic_rounded,
                            color: Colors.white,
                            size: 40,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),

            // ─── Bottom Navigation Bar với Notch Lõm Đáy ───────────────────
            bottomNavigationBar: BottomAppBar(
              shape: const CircularNotchedRectangle(),
              notchMargin: 10.0,
              color: Colors.white,
              elevation: 12.0,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: SizedBox(
                height: 64,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    // Left 2 items
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildNavItem(0, Icons.home_rounded, 'Trang chủ'),
                          _buildNavItem(1, Icons.favorite_rounded, 'Yêu thích'),
                        ],
                      ),
                    ),
                    // Notch Gap cho Nút Mic giữa
                    const SizedBox(width: 68),
                    // Right 2 items
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildNavItem(2, Icons.radio_rounded, 'Kênh follow'),
                          _buildNavItem(3, Icons.history_rounded, 'Lịch sử'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // ─── Voice Command Overlay (trên cùng Stack) ───────────────────
        ListenableBuilder(
          listenable: _voiceController,
          builder: (context, _) {
            if (_voiceController.isIdle) return const SizedBox.shrink();
            return Positioned.fill(
              child: VoiceCommandOverlay(controller: _voiceController),
            );
          },
        ),
      ],
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final isSelected = _currentTabIndex == index;
    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Tab $label',
      hint: isSelected ? 'Đang ở tab này' : 'Chạm đúp để chuyển sang tab $label',
      child: InkWell(
        onTap: () {
          if (_currentTabIndex == index) return;
          HapticFeedback.lightImpact();
          setState(() {
            _currentTabIndex = index;
            _lastAnnouncedTabIndex = index;
            _tabController.animateTo(index);
          });
          if (index == 0) {
            AppNavigator.refreshHomeNotifier.value = DateTime.now().millisecondsSinceEpoch;
          }
          _announceCurrentTab();
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Center(
            child: Icon(
              icon,
              color: isSelected ? const Color(0xFF392ACA) : Colors.grey.shade600,
              size: 32,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlaceholderTab({
    required String title,
    required String description,
    required TextTheme textTheme,
  }) {
    return Semantics(
      container: true,
      label: title,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: textTheme.headlineSmall?.copyWith(
                  fontFamily: GoogleFonts.roboto().fontFamily,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                description,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  fontFamily: GoogleFonts.inter().fontFamily,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
