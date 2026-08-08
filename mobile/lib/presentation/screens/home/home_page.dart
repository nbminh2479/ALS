import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../accessibility/app_context_collector.dart';
import '../../../accessibility/global_search_controller.dart';
import '../../../accessibility/system_settings_manager.dart';
import '../../../config/routes/app_routes.dart';
import '../../../core/services/voice_command_service.dart';
import '../../../core/utils/app_navigator.dart';
import '../community/community_tab.dart';
import '../settings/settings_tab.dart';
import '../channel/channel_tab.dart';
import '../favorite/favorite_tab.dart';
import '../history/history_tab.dart';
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
  int _lastAnnouncedTabIndex = 0;
  int _currentTabIndex = 0;

  static const List<String> _tabLabels = <String>[
    'Trang chủ',
    'Cộng đồng',
    'Yêu thích',
    'Cài đặt',
  ];

  /// Map target name → tab index cho điều hướng bằng giọng nói.
  static const Map<String, int> _targetToTabIndex = <String, int>{
    'home_tab': 0,
    'community_tab': 1,
    'favorite_tab': 2,
    'favorite': 2,
    'favorites': 2,
    'settings_tab': 3,
    'profile_tab': 3,
    'channel_tab': 3,
    'playlist_tab': 3,
    'playlist': 3,
    'history_tab': 3,
  };

  final scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _model = HomePageModel()..initState(context);
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(_handleTabChanged);
    _tabController.animation?.addListener(_handleTabAnimation);
    _syncTabScreenContext(_currentTabIndex);

    _model.searchFieldTextController ??= TextEditingController();
    _model.searchFieldFocusNode ??= FocusNode();

    AppNavigator.homeTabIndexNotifier.addListener(_onHomeTabNotifierChanged);
    SystemSettingsManager.instance.addListener(_onSettingsChanged);
  }

  void _onSettingsChanged() {
    if (mounted) setState(() {});
  }

  void _onHomeTabNotifierChanged() {
    final newIndex = AppNavigator.homeTabIndexNotifier.value;
    if (newIndex != null && newIndex >= 0 && newIndex < 4) {
      if (!mounted) return;
      _syncTabScreenContext(newIndex);
      setState(() {
        _currentTabIndex = newIndex;
        _lastAnnouncedTabIndex = newIndex;
        _tabController.animateTo(newIndex);
      });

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
    SystemSettingsManager.instance.removeListener(_onSettingsChanged);
    AppNavigator.homeTabIndexNotifier.removeListener(_onHomeTabNotifierChanged);
    _tabController.animation?.removeListener(_handleTabAnimation);
    _tabController.removeListener(_handleTabChanged);
    _tabController.dispose();
    _model.dispose();
    super.dispose();
  }

  // ─── Voice command handlers ──────────────────────────────────────────────

  void _handleVoiceNavigation(VoiceNavigationResult result) async {
    if (!mounted) return;

    if (result.isNotExists) {
      await SystemSettingsManager.instance.speak(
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
        if (tabIndex == 0) {
          GlobalSearchController.instance.clearSearch();
        }
        setState(() {
          _currentTabIndex = tabIndex;
          _lastAnnouncedTabIndex = tabIndex;
          _tabController.animateTo(tabIndex);
        });
        final targetName = _getTargetName(result.target);
        await SystemSettingsManager.instance.speak('Đã chuyển đến trang $targetName thành công.');
      } else {
        if (result.target == 'audio_tab' || result.target == 'lesson_tab') {
          await _openLatestAudioFromHistory(result.intent);
          return;
        }
        _navigateToScreen(result.target);
      }
    } else {
      // intent là media control (next, previous, pause, forward, rewind)
      // Chơi "đường tà đạo": truy xuất bài audio mới nhất từ lịch sử nghe và mở lên
      await _openLatestAudioFromHistory(result.intent);
    }
  }

  Future<void> _openLatestAudioFromHistory(String intent) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) {
      await SystemSettingsManager.instance.speak('Vui lòng đăng nhập để sử dụng chức năng này.');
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
        await SystemSettingsManager.instance.speak('Đang mở lại đoạn âm thanh gần nhất.');
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AudioScreenWidget(lessonId: lessonId),
          ),
        );
      } else {
        await SystemSettingsManager.instance.speak('Chưa có lịch sử nghe âm thanh nào.');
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
      await SystemSettingsManager.instance.speak('Có lỗi xảy ra khi lấy lịch sử nghe.');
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
      'playlist_tab': 'danh sách phát',
    };
    return map[target] ?? target;
  }

  void _navigateToScreen(String target) async {
    final routeMap = <String, String>{
      'profile_tab': AppRoutes.profile,
      'notification_tab': AppRoutes.notification,
      'settings_tab': AppRoutes.settings,
      'search_tab': AppRoutes.search,
      'playlist_tab': AppRoutes.playlist,
    };

    final route = routeMap[target];
    if (route != null) {
      AppNavigator.goToNextPageNamed(context, route);
      final targetName = _getTargetName(target);
      await SystemSettingsManager.instance.speak('Đã chuyển đến trang $targetName thành công.');
    } else {
      await SystemSettingsManager.instance.speak(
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

  void _syncTabScreenContext(int index) {
    const screens = ['home_tab', 'community_tab', 'favorite_tab', 'settings_tab'];
    if (index >= 0 && index < screens.length) {
      AppContextCollector.instance.setCurrentTabScreen(screens[index]);
    }
  }

  void _handleTabAnimation() {
    if (!mounted) return;
    final isChanging = _tabController.indexIsChanging;
    final animValue = _tabController.animation?.value;
    if (!isChanging && animValue != null) {
      final roundIndex = animValue.round();
      if ((animValue - roundIndex).abs() < 0.05 && roundIndex != _currentTabIndex && roundIndex >= 0 && roundIndex < 4) {
        _lastAnnouncedTabIndex = roundIndex;
        _syncTabScreenContext(roundIndex);
        setState(() {
          _currentTabIndex = roundIndex;
        });
      }
    }
  }

  void _handleTabChanged() {
    if (!mounted) return;
    final currentIndex = _tabController.index;
    if (_lastAnnouncedTabIndex == currentIndex) return;

    _lastAnnouncedTabIndex = currentIndex;
    _syncTabScreenContext(currentIndex);
    setState(() {
      _currentTabIndex = currentIndex;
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
                    color: Color(0xFFFACC15),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        ValueListenableBuilder<bool>(
                          valueListenable: GlobalSearchController.instance.isSearchActive,
                          builder: (context, isSearchActive, _) {
                            final titleText = (_currentTabIndex == 0 && isSearchActive)
                                ? 'Kết quả tìm kiếm'
                                : _tabLabels[_currentTabIndex];
                            return Text(
                              titleText,
                              style: GoogleFonts.inter(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF111827),
                              ),
                            );
                          },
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
                  const CommunityTab(),
                  const FavoriteTab(),
                  const SettingsTab(),
                ],
              ),
            ),

            // ─── Floating Mic AI Notch Placeholder ─────────────────────────
            floatingActionButtonLocation: SystemSettingsManager.instance.showFloatingMic
                ? FloatingActionButtonLocation.centerDocked
                : null,
            floatingActionButton: SystemSettingsManager.instance.showFloatingMic
                ? const SizedBox(width: 76, height: 76)
                : null,

            // ─── Bottom Navigation Bar với Notch Lõm Đáy ───────────────────
            bottomNavigationBar: BottomAppBar(
              shape: SystemSettingsManager.instance.showFloatingMic
                  ? const CircularNotchedRectangle()
                  : null,
              notchMargin: 8.0,
              color: Colors.white,
              elevation: 10.0,
              padding: EdgeInsets.zero,
              height: 60,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  // Left items
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildNavItem(0, Icons.home_rounded, 'Trang chủ'),
                        _buildNavItem(1, Icons.groups_rounded, 'Cộng đồng'),
                      ],
                    ),
                  ),
                  // Notch Gap cho Nút Mic giữa (chỉ hiển thị nếu BẬT trong Cài đặt)
                  if (SystemSettingsManager.instance.showFloatingMic)
                    const SizedBox(width: 76),
                  // Right items
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildNavItem(2, Icons.favorite_rounded, 'Yêu thích'),
                        _buildNavItem(3, Icons.settings_rounded, 'Cài đặt'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final isSelected = _currentTabIndex == index;
    final tabLabel = label == 'Kênh follow' ? 'Kênh nội dung' : label;

    void selectTab() {
      if (index == 0) {
        GlobalSearchController.instance.clearSearch();
      }
      if (_currentTabIndex == index) return;
      HapticFeedback.lightImpact();
      _syncTabScreenContext(index);
      setState(() {
        _currentTabIndex = index;
        _lastAnnouncedTabIndex = index;
        _tabController.animateTo(index);
      });
    }

    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      label: 'Tab $tabLabel',
      hint: isSelected
          ? 'Đang ở Tab $tabLabel'
          : 'Chạm đúp hai lần để chuyển sang màn hình $tabLabel',
      onTap: selectTab,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: selectTab,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Center(
              child: Icon(
                icon,
                color: isSelected ? const Color(0xFFFACC15) : Colors.grey.shade600,
                size: index == 1 ? 34.0 : 30.0,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
