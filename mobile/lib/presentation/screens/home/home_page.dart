import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../config/routes/app_routes.dart';
import '../../../core/utils/app_navigator.dart';
import '../../widgets/accessible_action_button.dart';
import '../favorite/favorite_tab.dart';
import '../history/history_tab.dart';
import '../playlist/playlist_tab.dart';
import 'home_tab.dart';

import 'home_page_model.dart';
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
    'Màn hình chính',
    'Yêu thích',
    'Kênh nội dung',
    'Lịch sử',
  ];

  final scaffoldKey = GlobalKey<ScaffoldState>();

  static const Color _primaryBlue = Color(0xFF392ACA);
  static const Color _dangerRed = Color(0xFFDF1519);

  @override
  void initState() {
    super.initState();
    _model = HomePageModel()..initState(context);
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(_handleTabChanged);
    _tabController.animation?.addListener(_handleTabAnimation);

    _model.searchFieldTextController ??= TextEditingController();
    _model.searchFieldFocusNode ??= FocusNode();
  }

  @override
  void dispose() {
    _tabController.animation?.removeListener(_handleTabAnimation);
    _tabController.removeListener(_handleTabChanged);
    _tabController.dispose();
    _model.dispose();
    super.dispose();
  }

  void _handleTabChanged() {
    if (!mounted) return;
    if (_tabController.indexIsChanging) return;

    final currentIndex = _tabController.index;
    if (_lastAnnouncedTabIndex == currentIndex) return;

    _lastAnnouncedTabIndex = currentIndex;
    setState(() {
      _currentTabIndex = currentIndex;
    });
    _announceCurrentTab();
  }

  /// Monitors the tab animation value to catch swipe-based tab changes.
  /// When the animation settles near an integer value (within 0.01),
  /// it triggers the announcement — more reliable than the standard
  /// TabController listener for two-finger swipe gestures in TalkBack.
  void _handleTabAnimation() {
    if (!mounted) return;
    final animValue = _tabController.animation!.value;
    final newIndex = animValue.round();
    if (newIndex != _currentTabIndex && (animValue - newIndex).abs() < 0.01) {
      if (_lastAnnouncedTabIndex == newIndex) return;
      _lastAnnouncedTabIndex = newIndex;
      setState(() {
        _currentTabIndex = newIndex;
      });
      _announceCurrentTab();
    }
  }

  void _announceCurrentTab() {
    if (!mounted) return;
    final textDirection = Directionality.maybeOf(context) ?? TextDirection.ltr;
    // Use Future.delayed instead of addPostFrameCallback to avoid
    // timing conflict with TalkBack's own scroll feedback processing.
    Future.delayed(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      SemanticsService.announce(
        'Đang ở trang ${_tabLabels[_currentTabIndex]}',
        textDirection,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
        FocusManager.instance.primaryFocus?.unfocus();
      },
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: const Color(0xFFF9F9F9),
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: AppBar(
            backgroundColor: _primaryBlue,
            automaticallyImplyLeading: false,
            centerTitle: true,
            title: Semantics(
              header: true,
              namesRoute: true,
              label: '',
              child: ExcludeSemantics(
                child: Text(
                  '',
                  style: textTheme.headlineMedium?.copyWith(
                    fontFamily: GoogleFonts.roboto().fontFamily,
                    color: Colors.white,
                    fontSize: 30,
                  ),
                ),
              ),
            ),
            elevation: 2,
          ),
        ),
        body: SafeArea(
          top: true,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final double screenWidth = constraints.maxWidth;
              final double contentWidth = screenWidth
                  .clamp(320, 720)
                  .toDouble();
              final double tabBarHeight = (contentWidth * 0.18)
                  .clamp(76, 104)
                  .toDouble();
              final double searchBarHeight = (contentWidth * 0.16)
                  .clamp(54, 68)
                  .toDouble();
              final double searchFieldWidth = (contentWidth - 86)
                  .clamp(190, 580)
                  .toDouble();
              final double actionButtonSize = (contentWidth * 0.12)
                  .clamp(40, 52)
                  .toDouble();
              final double sectionSpacing = (contentWidth * 0.03)
                  .clamp(10, 18)
                  .toDouble();

              return Semantics(
                container: true,
                explicitChildNodes: true,
                label: 'Màn hình trang chủ',
                child: Center(
                  child: SizedBox(
                    width: contentWidth,
                    child: Column(
                      children: [
                        Container(
                          width: double.infinity,
                          height: tabBarHeight,
                          color: colorScheme.surface,
                          child: TabBar(
                            controller: _tabController,
                            indicatorColor: _primaryBlue,
                            labelColor: _primaryBlue,
                            unselectedLabelColor: colorScheme.onSurface
                                .withValues(alpha: 0.65),
                            onTap: (index) {
                              if (_currentTabIndex == index) return;
                              setState(() {
                                _currentTabIndex = index;
                                _lastAnnouncedTabIndex = index;
                              });
                              _announceCurrentTab();
                            },
                            tabs: const [
                              Tab(
                                icon: Icon(Icons.home_outlined),
                                text: 'Màn hình chính',
                              ),
                              Tab(
                                icon: Icon(Icons.favorite_border_outlined),
                                text: 'Yêu thích',
                              ),
                              Tab(
                                icon: Icon(Icons.radio_outlined),
                                text: 'Kênh nội dung',
                              ),
                              Tab(
                                icon: Icon(Icons.history_outlined),
                                text: 'Lịch sử',
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: sectionSpacing),
                        Expanded(
                          child: TabBarView(
                            controller: _tabController,
                            children: [
                              HomeTab(
                                searchFieldController:
                                    _model.searchFieldTextController,
                                searchFieldFocusNode:
                                    _model.searchFieldFocusNode,
                                searchFieldValidator:
                                    _model.searchFieldTextControllerValidator,
                                searchBarHeight: searchBarHeight,
                                searchFieldWidth: searchFieldWidth,
                                actionButtonSize: actionButtonSize,
                                sectionSpacing: sectionSpacing,
                              ),
                              const FavoriteTab(),
                              const PlaylistTab(),
                              const HistoryTab(),
                            ],
                          ),
                        ),
                        SizedBox(height: sectionSpacing),
                        Semantics(
                          container: true,
                          label: 'Nhóm nút thao tác cuối màn hình',
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              AccessibleActionButton(
                                icon: Icons.person,
                                onPressed: () {
                                  AppNavigator.goToNextPageNamed(
                                    context,
                                    AppRoutes.profile,
                                  );
                                },
                                buttonSize: actionButtonSize,
                                semanticLabel: 'Tài khoản',
                                borderRadius: 8,
                              ),
                              AccessibleActionButton(
                                icon: Icons.exit_to_app,
                                onPressed: () {
                                  AppNavigator.exitApp();
                                },
                                buttonSize: actionButtonSize,
                                semanticLabel: 'Thoát',
                                borderRadius: 8,
                                fillColor: _dangerRed,
                              ),
                            ],
                          ),
                        ),
                        Semantics(
                          key: ValueKey('tab_live_region_$_currentTabIndex'),
                          container: true,
                          liveRegion: true,
                          label: 'Đang ở trang ${_tabLabels[_currentTabIndex]}',
                          child: const SizedBox(width: 1, height: 1),
                        ),
                        SizedBox(height: sectionSpacing),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

}
