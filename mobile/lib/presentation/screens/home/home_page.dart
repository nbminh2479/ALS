import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../config/routes/app_routes.dart';
import '../../../core/utils/app_navigator.dart';
import '../favorite/favorite_tab.dart';
import '../../widgets/accessible_action_button.dart';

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
    'Trang chủ',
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

    _model.searchFieldTextController ??= TextEditingController();
    _model.searchFieldFocusNode ??= FocusNode();
  }

  @override
  void dispose() {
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
              label: 'Trang chủ',
              child: ExcludeSemantics(
                child: Text(
                  'Trang chủ',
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
                                text: 'Trang chủ',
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
                              _buildHomeTab(
                                textTheme: textTheme,
                                colorScheme: colorScheme,
                                searchBarHeight: searchBarHeight,
                                searchFieldWidth: searchFieldWidth,
                                actionButtonSize: actionButtonSize,
                                sectionSpacing: sectionSpacing,
                              ),
                              const FavoriteTab(),
                              
                              _buildPlaceholderTab(
                                title: 'Trang kênh nội dung',
                                description:
                                    'Danh sách kênh sẽ hiển thị tại đây.',
                                textTheme: textTheme,
                              ),
                              _buildPlaceholderTab(
                                title: 'Trang lịch sử',
                                description:
                                    'Lịch sử nghe của bạn sẽ hiển thị tại đây.',
                                textTheme: textTheme,
                              ),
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
                              Padding(
                                padding: const EdgeInsets.all(10),
                                child: AccessibleActionButton(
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
                              ),
                              Padding(
                                padding: const EdgeInsets.all(10),
                                child: AccessibleActionButton(
                                  icon: Icons.exit_to_app,
                                  onPressed: () {
                                    AppNavigator.exitApp();
                                  },
                                  buttonSize: actionButtonSize,
                                  semanticLabel: 'Thoát',
                                  borderRadius: 8,
                                  fillColor: _dangerRed,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Semantics(
                          container: true,
                          liveRegion: true,
                          label: 'Đang ở tab ${_tabLabels[_currentTabIndex]}',
                          child: const SizedBox.shrink(),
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
  Widget _buildHomeTab({
    required TextTheme textTheme,
    required ColorScheme colorScheme,
    required double searchBarHeight,
    required double searchFieldWidth,
    required double actionButtonSize,
    required double sectionSpacing,
  }) {
    const items = <Map<String, String>>[
      {'title': 'Bài học số 1', 'subtitle': 'Giới thiệu cơ bản'},
      
    ];

    return Column(
      children: [
        Container(
          height: searchBarHeight,
          color: colorScheme.surface,
          child: Stack(
            children: [
              Align(
                alignment: const AlignmentDirectional(-0.5, 0),
                child: Semantics(
                  textField: true,
                  label: 'Ô tìm kiếm',
                  hint: 'Nhập nội dung cần tìm',
                  child: SizedBox(
                    width: searchFieldWidth,
                    child: TextFormField(
                      controller: _model.searchFieldTextController,
                      focusNode: _model.searchFieldFocusNode,
                      autofocus: false,
                      obscureText: false,
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Nhập nội dung cần tìm',
                        hintStyle: textTheme.labelMedium?.copyWith(
                          fontFamily: GoogleFonts.inter().fontFamily,
                          fontSize: 18,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderSide: const BorderSide(
                            color: _primaryBlue,
                            width: 1,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: const BorderSide(
                            color: Colors.transparent,
                            width: 1,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        errorBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                            color: colorScheme.error,
                            width: 1,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        focusedErrorBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                            color: colorScheme.error,
                            width: 1,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        filled: true,
                        fillColor: colorScheme.surface,
                      ),
                      style: textTheme.bodyMedium?.copyWith(
                        fontFamily: GoogleFonts.roboto().fontFamily,
                      ),
                      textAlign: TextAlign.start,
                      cursorColor: colorScheme.onSurface,
                      enableInteractiveSelection: true,
                      validator: (value) => _model
                          .searchFieldTextControllerValidator
                          ?.call(context, value),
                    ),
                  ),
                ),
              ),
              Align(
                alignment: const AlignmentDirectional(0.92, 0),
                child: AccessibleActionButton(
                  icon: Icons.mic,
                  onPressed: () {},
                  buttonSize: actionButtonSize,
                  semanticLabel: 'Tìm kiếm bằng giọng nói',
                  borderRadius: 8,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: sectionSpacing),
        Expanded(
          child: Container(
            color: colorScheme.surfaceContainerHighest,
            child: ListView.separated(
              padding: const EdgeInsets.all(10),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final item = items[index];
                return Material(
                  color: Colors.transparent,
                  child: Semantics(
                    container: true,
                    readOnly: true,
                    label: '${item['title']}. ${item['subtitle']}',
                    child: ListTile(
                      title: Text(item['title']!, style: textTheme.titleLarge),
                      subtitle: Text(
                        item['subtitle']!,
                        style: textTheme.labelMedium,
                      ),
                      trailing: ExcludeSemantics(
                        child: Icon(
                          Icons.arrow_forward_ios_rounded,
                          color: colorScheme.onSurface.withValues(alpha: 0.7),
                          size: 24,
                        ),
                      ),
                      tileColor: colorScheme.surface,
                      contentPadding: const EdgeInsetsDirectional.fromSTEB(
                        12,
                        0,
                        12,
                        0,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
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
