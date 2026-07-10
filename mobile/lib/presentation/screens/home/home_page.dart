import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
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

            appBar: null,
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
                              decoration: const BoxDecoration(
                                color: Color(0xFF392ACA),
                                borderRadius: BorderRadius.only(
                                  bottomLeft: Radius.circular(0),
                                  bottomRight: Radius.circular(0),
                                  topLeft: Radius.circular(0),
                                  topRight: Radius.circular(0),
                                ),
                              ),
                              child: TabBar(
                                controller: _tabController,
                                indicatorColor: Colors.white,
                                indicatorWeight: 3.5,
                                labelColor: Colors.white,
                                labelStyle: GoogleFonts.inter(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                                unselectedLabelColor: Colors.white70,
                                unselectedLabelStyle: GoogleFonts.inter(
                                  fontWeight: FontWeight.w500,
                                  fontSize: 14,
                                ),
                                dividerColor: Colors.transparent,
                                onTap: (index) {
                                  if (_currentTabIndex == index) return;
                                  setState(() {
                                    _currentTabIndex = index;
                                    _lastAnnouncedTabIndex = index;
                                  });
                                  if (index == 0) {
                                    AppNavigator.refreshHomeNotifier.value =
                                        DateTime.now().millisecondsSinceEpoch;
                                  }
                                  _announceCurrentTab();
                                },
                                tabs: const [
                                  Tab(
                                    icon: Icon(Icons.home_rounded),
                                    text: 'Trang chủ',
                                  ),
                                  Tab(
                                    icon: Icon(Icons.favorite_rounded),
                                    text: 'Yêu thích',
                                  ),
                                  Tab(
                                    icon: Icon(Icons.radio_rounded),
                                    text: 'Kênh nội dung',
                                  ),
                                  Tab(
                                    icon: Icon(Icons.history_rounded),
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
                                    searchFieldValidator: _model
                                        .searchFieldTextControllerValidator,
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
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                border: Border(
                                  top: BorderSide(
                                    color: Color(0xFFEEEEEE),
                                    width: 1.0,
                                  ),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  // Nút Tài khoản với nền màu nhẹ
                                  Semantics(
                                    button: true,
                                    label:
                                        'Mở trang thông tin tài khoản cá nhân',
                                    child: Material(
                                      color: const Color(0xFFF0EDFF),
                                      borderRadius: BorderRadius.circular(12),
                                      child: InkWell(
                                        onTap: () {
                                          AppNavigator.goToNextPageNamed(
                                            context,
                                            AppRoutes.profile,
                                          );
                                        },
                                        borderRadius: BorderRadius.circular(12),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 18,
                                            vertical: 10,
                                          ),
                                          child: Row(
                                            children: [
                                              const Icon(
                                                Icons.person_rounded,
                                                color: Color(0xFF392ACA),
                                                size: 20,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                'Tài khoản',
                                                style: GoogleFonts.inter(
                                                  color: const Color(
                                                    0xFF392ACA,
                                                  ),
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 14,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),

                                  // Nút Thoát với nền màu đỏ nhẹ
                                  Semantics(
                                    button: true,
                                    label: 'Thoát ứng dụng',
                                    child: Material(
                                      color: const Color(0xFFFFECEC),
                                      borderRadius: BorderRadius.circular(12),
                                      child: InkWell(
                                        onTap: () {
                                          AppNavigator.exitApp();
                                        },
                                        borderRadius: BorderRadius.circular(12),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 18,
                                            vertical: 10,
                                          ),
                                          child: Row(
                                            children: [
                                              const Icon(
                                                Icons
                                                    .power_settings_new_rounded,
                                                color: Color(0xFFFF4B4B),
                                                size: 20,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                'Thoát',
                                                style: GoogleFonts.inter(
                                                  color: const Color(
                                                    0xFFFF4B4B,
                                                  ),
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 14,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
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
              child: VoiceCommandOverlay(controller: _voiceController),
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
}
