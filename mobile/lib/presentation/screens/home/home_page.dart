import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../accessibility/app_context_collector.dart';
import '../../../accessibility/global_search_controller.dart';
import '../../../accessibility/system_settings_manager.dart';
import '../../../config/routes/app_routes.dart';
import '../../../core/utils/app_navigator.dart';
import '../../../core/services/notification_service.dart';
import '../community/community_tab.dart';
import '../settings/settings_tab.dart';
import '../favorite/favorite_tab.dart';
import '../notification/notification_screen.dart';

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

class _HomePageWidgetState extends State<HomePageWidget> {
  late HomePageModel _model;
  int _currentTabIndex = 0;

  static const List<String> _tabLabels = <String>[
    'Trang chủ',
    'Cộng đồng',
    'Yêu thích',
    'Cài đặt',
  ];

  final scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _model = HomePageModel()..initState(context);
    _syncTabScreenContext(_currentTabIndex);

    _model.searchFieldTextController ??= TextEditingController();
    _model.searchFieldFocusNode ??= FocusNode();

    AppNavigator.homeTabIndexNotifier.addListener(_onHomeTabNotifierChanged);
    SystemSettingsManager.instance.addListener(_onSettingsChanged);
    NotificationService.instance.init();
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
      }
    }
  }

  @override
  void dispose() {
    SystemSettingsManager.instance.removeListener(_onSettingsChanged);
    AppNavigator.homeTabIndexNotifier.removeListener(_onHomeTabNotifierChanged);
    _model.dispose();
    super.dispose();
  }

  // ─── Tab handling ────────────────────────────────────────────────────────

  void _syncTabScreenContext(int index) {
    const screens = ['home_tab', 'community_tab', 'favorite_tab', 'settings_tab'];
    if (index >= 0 && index < screens.length) {
      AppContextCollector.instance.setCurrentTabScreen(screens[index]);
    }
  }

  // ─── Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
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

                        // Nút Chuông Thông Báo với Badge Số lượng Chưa đọc Realtime
                        ValueListenableBuilder<int>(
                          valueListenable: NotificationService.instance.unreadCountNotifier,
                          builder: (context, unreadCount, _) {
                            final label = unreadCount > 0
                                ? 'Thông báo. Có $unreadCount thông báo mới chưa đọc. Chạm hai lần để mở.'
                                : 'Thông báo. Không có thông báo mới. Chạm hai lần để mở.';
                            return Semantics(
                              button: true,
                              label: label,
                              child: Material(
                                color: Colors.transparent,
                                shape: const CircleBorder(),
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: () {
                                    HapticFeedback.lightImpact();
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => const NotificationScreen(),
                                      ),
                                    );
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.all(8.0),
                                    child: Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        const Icon(
                                          Icons.notifications_rounded,
                                          color: Color(0xFF111827),
                                          size: 26,
                                        ),
                                        if (unreadCount > 0)
                                          Positioned(
                                            top: -4,
                                            right: -4,
                                            child: Container(
                                              padding: const EdgeInsets.all(3),
                                              decoration: const BoxDecoration(
                                                color: Color(0xFFDC2626),
                                                shape: BoxShape.circle,
                                              ),
                                              constraints: const BoxConstraints(
                                                minWidth: 18,
                                                minHeight: 18,
                                              ),
                                              child: Center(
                                                child: Text(
                                                  unreadCount > 99 ? '99+' : '$unreadCount',
                                                  style: GoogleFonts.inter(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w900,
                                                    color: Colors.white,
                                                    height: 1,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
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

            // ─── Body Tabs (IndexedStack: Hiệu năng tối đa, chuyển tab 0ms không lag) ───
            body: SafeArea(
              top: false,
              child: IndexedStack(
                index: _currentTabIndex,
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
        );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final isSelected = _currentTabIndex == index;
    final tabLabel = label == 'Kênh follow' ? 'Kênh nội dung' : label;

    void selectTab() {
      HapticFeedback.lightImpact();
      if (index == 0) {
        GlobalSearchController.instance.clearSearch();
        AppNavigator.refreshHomeNotifier.value++;
      }
      if (_currentTabIndex == index) return;
      _syncTabScreenContext(index);
      setState(() {
        _currentTabIndex = index;
      });
    }

    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      label: 'Tab $tabLabel',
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
