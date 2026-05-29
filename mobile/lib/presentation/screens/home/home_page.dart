import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../accessibility/voice_command_controller.dart';
import '../../../config/routes/app_routes.dart';
import '../../../core/services/voice_command_service.dart';
import '../../../core/utils/app_navigator.dart';
import '../favorite/favorite_tab.dart';
import '../history/history_tab.dart';
import '../../widgets/accessible_action_button.dart';
import '../../widgets/voice_command_overlay.dart';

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

    // ─── Voice Command ───────────────────────────────────────────────────
    _voiceController = VoiceCommandController(
      onNavigationResult: _handleVoiceNavigation,
      onCommentResult: _handleVoiceComment,
      onError: (msg) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      },
    );
    _voiceController.startListeningForVolumeButton();
  }

  @override
  void dispose() {
    _voiceController.dispose();
    _tabController.removeListener(_handleTabChanged);
    _tabController.dispose();
    _model.dispose();
    super.dispose();
  }

  // ─── Voice command handlers ──────────────────────────────────────────────

  void _handleVoiceNavigation(VoiceNavigationResult result) {
    if (!mounted) return;

    if (result.isNotExists) {
      SemanticsService.announce(
        'Trang bạn yêu cầu không tồn tại trong hệ thống, vui lòng kiểm tra lại',
        TextDirection.ltr,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Trang bạn yêu cầu không tồn tại trong hệ thống, vui lòng kiểm tra lại',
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
        _announceCurrentTab();
      } else {
        _navigateToScreen(result.target);
      }
    }
  }

  void _navigateToScreen(String target) {
    final routeMap = <String, String>{
      'profile_tab': AppRoutes.profile,
      'notification_tab': AppRoutes.notification,
      'settings_tab': AppRoutes.settings,
      'search_tab': AppRoutes.search,
      'lesson_tab': AppRoutes.lesson,
      'quiz_tab': AppRoutes.quiz,
      'playlist_tab': AppRoutes.playlist,
    };

    final route = routeMap[target];
    if (route != null) {
      AppNavigator.goToNextPageNamed(context, route);
    } else {
      SemanticsService.announce(
        'Không thể điều hướng đến trang $target',
        TextDirection.ltr,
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

  void _onVoiceTextSubmitted(String text) {
    // Phân biệt: nếu text bắt đầu bằng "bình luận" thì là comment,
    // ngược lại là navigate.
    final lower = text.toLowerCase().trim();
    if (lower.startsWith('bình luận') || lower.startsWith('binh luan') ||
        lower.startsWith('comment')) {
      final commentText = lower
          .replaceFirst(RegExp(r'^(bình luận|binh luan|comment)\s*'), '')
          .trim();
      if (commentText.isNotEmpty) {
        _voiceController.commentWithText(commentText);
      }
    } else {
      _voiceController.navigateWithText(text);
    }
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
    final colorScheme = Theme.of(context).colorScheme;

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
            backgroundColor: const Color(0xFFF9F9F9),
            floatingActionButton: Semantics(
              button: true,
              label: 'Kích hoạt lệnh giọng nói',
              child: FloatingActionButton(
                heroTag: 'voice_command_fab',
                backgroundColor: _primaryBlue,
                onPressed: () {
                  if (_voiceController.isIdle) {
                    _showVoiceInputDialog();
                  }
                },
                child: const Icon(Icons.mic, color: Colors.white, size: 28),
              ),
            ),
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
                  final double contentWidth =
                      screenWidth.clamp(320, 720).toDouble();
                  final double tabBarHeight =
                      (contentWidth * 0.18).clamp(76, 104).toDouble();
                  final double searchBarHeight =
                      (contentWidth * 0.16).clamp(54, 68).toDouble();
                  final double searchFieldWidth =
                      (contentWidth - 86).clamp(190, 580).toDouble();
                  final double actionButtonSize =
                      (contentWidth * 0.12).clamp(40, 52).toDouble();
                  final double sectionSpacing =
                      (contentWidth * 0.03).clamp(10, 18).toDouble();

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
                                  _buildPlaceholderTab(
                                    title: 'Trang kênh nội dung',
                                    description:
                                        'Danh sách kênh sẽ hiển thị tại đây.',
                                    textTheme: textTheme,
                                  ),
                                  const HistoryTab(),
                                ],
                              ),
                            ),
                            SizedBox(height: sectionSpacing),
                            Semantics(
                              container: true,
                              label: 'Nhóm nút thao tác cuối màn hình',
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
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
                              label:
                                  'Đang ở tab ${_tabLabels[_currentTabIndex]}',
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
        ),
        // ─── Voice Command Overlay (trên cùng Stack) ───────────────────
        ListenableBuilder(
          listenable: _voiceController,
          builder: (context, _) {
            if (_voiceController.isIdle) return const SizedBox.shrink();
            return Positioned.fill(
              child: VoiceCommandOverlay(
                controller: _voiceController,
                onTextSubmitted: _onVoiceTextSubmitted,
              ),
            );
          },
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

  void _showVoiceInputDialog() {
    final controller = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Lệnh giọng nói (Text Mode)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Nhập lệnh điều hướng (VD: "mở yêu thích") hoặc '
              'bình luận (VD: "bình luận bài viết hay quá")',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Nhập lệnh...',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (text) {
                Navigator.of(dialogContext).pop();
                if (text.trim().isNotEmpty) {
                  _onVoiceTextSubmitted(text.trim());
                }
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () {
              final text = controller.text.trim();
              Navigator.of(dialogContext).pop();
              if (text.isNotEmpty) {
                _onVoiceTextSubmitted(text);
              }
            },
            child: const Text('Gửi'),
          ),
        ],
      ),
    );
  }
}
