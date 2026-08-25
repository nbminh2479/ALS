/* Hallmark · genre: interactive-walkthrough · accessibility: TalkBack/VoiceOver, HapticFeedback, High-Contrast Light Theme */

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../accessibility/system_settings_manager.dart';
import '../../../config/routes/app_routes.dart';
import '../../../core/services/onboarding_service.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/utils/app_navigator.dart';

/// Loại màn hình giả lập trong phần hướng dẫn
enum _SimulatedViewType {
  homeTab,
  audioScreen,
  communityTab,
  favoriteTab,
  settingsTab,
}

/// Class định nghĩa từng bước trong Hướng dẫn tương tác
class _OnboardingStepData {
  const _OnboardingStepData({
    required this.stepIndex,
    required this.title,
    required this.description,
    required this.targetHint,
    required this.talkBackMessage,
    required this.simulatedView,
    required this.activeTabIndex,
    required this.targetKey,
  });

  final int stepIndex;
  final String title;
  final String description;
  final String targetHint;
  final String talkBackMessage;
  final _SimulatedViewType simulatedView;
  final int activeTabIndex;
  final GlobalKey? targetKey;
}

/// Màn hình Hướng dẫn Sử dụng Tương tác Lần đầu (Interactive Onboarding)
class InteractiveOnboardingScreen extends StatefulWidget {
  const InteractiveOnboardingScreen({super.key});

  /// Cờ tĩnh đánh dấu màn hình hướng dẫn đang hiển thị (để GlobalVoiceWrapper ẩn hoàn toàn mic thật & không kích hoạt lệnh thật)
  static final ValueNotifier<bool> isActive = ValueNotifier<bool>(false);

  @override
  State<InteractiveOnboardingScreen> createState() =>
      _InteractiveOnboardingScreenState();
}

class _InteractiveOnboardingScreenState
    extends State<InteractiveOnboardingScreen>
    with SingleTickerProviderStateMixin {
  // Hallmark Design Tokens (Trùng khớp 100% với HomePage, HomeTab, AudioScreen, CommunityTab, FavoriteTab, SettingsTab)
  static const Color _primaryInk = Color(0xFFFACC15);
  static const Color _amberDark = Color(0xFFD97706);
  static const Color _surfaceBg = Color(0xFFF3F1FA);
  static const Color _cardBorder = Color(0xFFE5E3ED);
  static const Color _textDark = Color(0xFF111827);
  static const Color _tealAccent = Color(0xFF00897B);

  int _currentStep = 0;
  bool _isPlayingSimulatedAudio = true;
  final bool _isAudioFavorited = false;
  final String _selectedTopicName = 'Đề xuất dành cho bạn';

  // GlobalKeys xác định vị trí thực tế của từng widget mục tiêu (Zero Misalignment)
  final GlobalKey _micButtonKey = GlobalKey();
  final GlobalKey _searchBarKey = GlobalKey();
  final GlobalKey _continueListeningCardKey = GlobalKey();
  final GlobalKey _firstLessonCardKey = GlobalKey();
  final GlobalKey _playPauseButtonKey = GlobalKey();
  final GlobalKey _playerBackButtonKey = GlobalKey();
  final GlobalKey _communityTabKey = GlobalKey();
  final GlobalKey _communityCardKey = GlobalKey();
  final GlobalKey _favoriteTabKey = GlobalKey();
  final GlobalKey _playlistCardKey = GlobalKey();
  final GlobalKey _settingsTabKey = GlobalKey();
  final GlobalKey _settingsChannelsKey = GlobalKey();
  final GlobalKey _settingsHistoryKey = GlobalKey();

  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;
  late final List<_OnboardingStepData> _steps;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        InteractiveOnboardingScreen.isActive.value = true;
      }
    });

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _initSteps();

    // Đọc hướng dẫn bước 1 ngay khi mở màn hình và tính toán lại vị trí RenderBox
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _announceCurrentStep();
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      InteractiveOnboardingScreen.isActive.value = false;
    });
    // Dừng âm thanh TTS ngay khi rời khỏi màn hình hướng dẫn
    unawaited(SystemSettingsManager.instance.stop());
    _pulseController.dispose();
    super.dispose();
  }

  void _initSteps() {
    _steps = [
      // BƯỚC 1: NÚT MIC AI VOICE NỔI Ở GIỮA (ĐIỀU KHIỂN GIỌNG NÓI QUAN TRỌNG NHẤT)
      _OnboardingStepData(
        stepIndex: 1,
        title: '1. Trợ lý Giọng nói AI',
        description:
            'Nút Mic Vàng hình tròn nằm ở chính giữa mép dưới cùng màn hình (cách đáy khoảng 3cm). Giúp bạn điều khiển toàn bộ ứng dụng rảnh tay.\n\nBạn có thể nhấn giữ phím Giảm âm lượng 1.5 giây hoặc chạm vào nút Mic này để ra lệnh bằng giọng nói mọi lúc, ví dụ: "Mở trang lịch sử", "Về trang chủ", "Mở cài đặt", hay "Tìm kiếm bài học".\n\nChạm vào Nút Mic Vàng để tiếp tục.',
        targetHint: 'Chạm vào Nút Mic Vàng ở chính giữa đáy màn hình',
        talkBackMessage:
            'Bước 1: Trợ lý Giọng nói AI. Nút Mic Vàng hình tròn nằm ở chính giữa mép dưới cùng màn hình. Bạn có thể nhấn giữ phím Giảm âm lượng 1.5 giây hoặc chạm vào nút Mic để ra lệnh giọng nói mọi lúc như Mở trang lịch sử, Về trang chủ, hoặc Mở cài đặt. Chạm một lần vào nút Mic Vàng để tiếp tục.',
        simulatedView: _SimulatedViewType.homeTab,
        activeTabIndex: 0,
        targetKey: _micButtonKey,
      ),

      // BƯỚC 2: Ô TÌM KIẾM BÀI HỌC
      _OnboardingStepData(
        stepIndex: 2,
        title: '2. Ô Tìm kiếm Bài học',
        description:
            'Thanh tìm kiếm giúp bạn tìm bài học audio, kênh tác giả hoặc từ khóa học tập. Ô tìm kiếm hình chữ nhật nằm ở phần trên cùng màn hình Trang chủ (ngay dưới thanh tiêu đề vàng). Bạn cũng có thể bấm nút Mic nhỏ ở góc phải ô tìm kiếm để nói từ khóa.',
        targetHint: 'Chạm vào Ô Tìm kiếm ở phần trên cùng màn hình Trang chủ',
        talkBackMessage:
            'Ô tìm kiếm bài học. Nằm ở phần trên cùng màn hình Trang chủ, ngay dưới thanh tiêu đề. Chạm một lần vào ô tìm kiếm để tiếp tục.',
        simulatedView: _SimulatedViewType.homeTab,
        activeTabIndex: 0,
        targetKey: _searchBarKey,
      ),

      // BƯỚC 3: THẺ ĐANG NGHE DỞ
      _OnboardingStepData(
        stepIndex: 3,
        title: '3. Thẻ Bài học Đang nghe dở',
        description:
            'Thẻ Đang nghe dở tự động lưu vị trí bài giảng bạn vừa nghe gần nhất để tiếp tục học tập mà không bị gián đoạn. Thẻ màu trắng lớn này nằm ở giữa màn hình Trang chủ, ngay bên dưới ô tìm kiếm.',
        targetHint: 'Chạm vào Thẻ Đang nghe dở ở giữa màn hình Trang chủ',
        talkBackMessage:
            'Thẻ bài học đang nghe dở. Thẻ màu trắng lớn nằm ở giữa màn hình Trang chủ. Chạm một lần vào thẻ đang nghe dở để tiếp tục.',
        simulatedView: _SimulatedViewType.homeTab,
        activeTabIndex: 0,
        targetKey: _continueListeningCardKey,
      ),

      // BƯỚC 4: MỞ BÀI HỌC AUDIO GỢI Ý
      _OnboardingStepData(
        stepIndex: 4,
        title: '4. Mở Phát Bài học Audio',
        description:
            'Danh sách bài học audio gợi ý nằm ở nửa dưới màn hình. Thẻ bài học số 1 nằm ngay bên dưới phần Đang nghe dở. Chạm đúp vào thẻ bài học này để bắt đầu Trình phát âm thanh.',
        targetHint: 'Chạm vào Thẻ Bài 1: Kỹ năng Định vị & Di chuyển bằng Âm thanh ở nửa dưới màn hình',
        talkBackMessage:
            'Thẻ bài học gợi ý. Nằm ở nửa dưới màn hình, ngay dưới mục Đang nghe dở. Chạm một lần vào bài học đầu tiên để mở Trình phát âm thanh.',
        simulatedView: _SimulatedViewType.homeTab,
        activeTabIndex: 0,
        targetKey: _firstLessonCardKey,
      ),

      // BƯỚC 5: ĐIỀU KHIỂN TRÌNH PHÁT AUDIO
      _OnboardingStepData(
        stepIndex: 5,
        title: '5. Màn hình Trình phát Audio',
        description:
            'Cụm điều khiển nằm ở phần dưới màn hình phát: Nút Tạm dừng/Phát hình tròn màu vàng lớn nhất nằm ở chính giữa; Nút Tua lùi 10 giây nằm bên trái; Nút Tua tiến 10 giây nằm bên phải.',
        targetHint: 'Chạm vào Nút Tạm dừng/Phát Vàng hình tròn lớn nhất ở chính giữa cụm điều khiển',
        talkBackMessage:
            'Trình phát Audio bài học. Nút Tạm dừng hoặc Phát màu vàng hình tròn lớn nhất nằm ở chính giữa phần dưới màn hình. Chạm một lần vào nút Tạm dừng hoặc Phát để trải nghiệm điều khiển âm thanh.',
        simulatedView: _SimulatedViewType.audioScreen,
        activeTabIndex: 0,
        targetKey: _playPauseButtonKey,
      ),

      // BƯỚC 6: QUAY VỀ TRANG CHỦ
      _OnboardingStepData(
        stepIndex: 6,
        title: '6. Quay về Trang chính',
        description:
            'Để thoát Trình phát Audio về Trang chủ, bạn chạm Nút Mũi tên ngược ở góc trên cùng bên trái màn hình HOẶC vuốt ngang ngón tay từ mép trái sang mép phải màn hình.',
        targetHint: 'Chạm Nút Mũi tên ở góc trên bên trái HOẶC Vuốt ngang từ trái sang phải',
        talkBackMessage:
            'Nút quay về trang chủ. Nằm ở góc trên cùng bên trái màn hình. Chạm một lần vào nút mũi tên hoặc vuốt ngang ngón tay từ mép trái sang phải để đóng Trình phát Audio.',
        simulatedView: _SimulatedViewType.audioScreen,
        activeTabIndex: 0,
        targetKey: _playerBackButtonKey,
      ),

      // BƯỚC 7: MỞ TAB CỘNG ĐỒNG THI ĐUA
      _OnboardingStepData(
        stepIndex: 7,
        title: '7. Mở Tab Cộng Đồng Thi Đua',
        description:
            'Thanh điều hướng đáy màn hình gồm 4 biểu tượng. Tab Cộng đồng nằm ở vị trí thứ hai từ trái sang. Nơi bạn tham gia cộng đồng học tập, làm trắc nghiệm tích lũy XP và thi đua xếp hạng.',
        targetHint: 'Chạm vào Tab Cộng đồng (vị trí thứ 2 từ trái sang ở thanh đáy màn hình)',
        talkBackMessage:
            'Tab Cộng đồng thi đua. Nằm ở vị trí thứ hai từ trái sang trên thanh tác vụ đáy màn hình. Chạm một lần vào Tab Cộng đồng để chuyển giao diện.',
        simulatedView: _SimulatedViewType.homeTab,
        activeTabIndex: 0,
        targetKey: _communityTabKey,
      ),

      // BƯỚC 8: TƯƠNG TÁC THẺ CỘNG ĐỒNG HỌC TẬP
      _OnboardingStepData(
        stepIndex: 8,
        title: '8. Khám phá Cộng đồng Học tập',
        description:
            'Mỗi cộng đồng học tập sẽ có bảng xếp hạng XP và tiến độ cày điểm học tập hàng ngày. Thẻ CLB Định vị nằm ở ngay đầu danh sách giữa màn hình Cộng đồng.',
        targetHint: 'Chạm vào Thẻ "CLB Định vị & Học tập Audify" ở giữa màn hình',
        talkBackMessage:
            'Khám phá cộng đồng học tập. Thẻ câu lạc bộ định vị nằm ở đầu danh sách giữa màn hình. Chạm một lần vào thẻ này để tiếp tục.',
        simulatedView: _SimulatedViewType.communityTab,
        activeTabIndex: 1,
        targetKey: _communityCardKey,
      ),

      // BƯỚC 9: MỞ TAB YÊU THÍCH
      _OnboardingStepData(
        stepIndex: 9,
        title: '9. Mở Tab Bài học Yêu thích',
        description:
            'Tab Yêu thích nằm ở vị trí thứ ba từ trái sang trên thanh tác vụ đáy màn hình (ngay bên phải nút Mic vàng). Nơi quản lý danh sách phát và bài học bạn yêu thích.',
        targetHint: 'Chạm vào Tab Yêu thích (vị trí thứ 3 từ trái sang ở thanh đáy màn hình)',
        talkBackMessage:
            'Tab Bài học yêu thích. Nằm ở vị trí thứ ba từ trái sang trên thanh tác vụ đáy màn hình, bên phải nút Mic. Chạm một lần vào Tab Yêu thích để tiếp tục.',
        simulatedView: _SimulatedViewType.communityTab,
        activeTabIndex: 1,
        targetKey: _favoriteTabKey,
      ),

      // BƯỚC 10: TƯƠNG TÁC DANH SÁCH PHÁT
      _OnboardingStepData(
        stepIndex: 10,
        title: '10. Danh sách Phát Audio Yêu thích',
        description:
            'Thẻ Danh sách phát màu trắng nằm ở giữa màn hình Yêu thích giúp bạn phát liên tục nhiều bài học đã lưu mà không cần chọn từng bài.',
        targetHint: 'Chạm vào Thẻ Danh sách phát "Bài học Định vị Âm thanh Cơ bản" ở giữa màn hình',
        talkBackMessage:
            'Danh sách phát Audio yêu thích. Thẻ danh sách phát nằm ở giữa màn hình Yêu thích. Chạm một lần vào thẻ này để tiếp tục.',
        simulatedView: _SimulatedViewType.favoriteTab,
        activeTabIndex: 2,
        targetKey: _playlistCardKey,
      ),

      // BƯỚC 11: MỞ TAB CÀI ĐẶT
      _OnboardingStepData(
        stepIndex: 11,
        title: '11. Mở Tab Cài đặt Hệ thống',
        description:
            'Tab Cài đặt nằm ở góc ngoài cùng bên phải của thanh tác vụ đáy màn hình. Nơi bạn tùy chỉnh giọng đọc trợ lý, kiểm tra kênh nội dung, lịch sử nghe và phát lại hướng dẫn.',
        targetHint: 'Chạm vào Tab Cài đặt (góc ngoài cùng bên phải thanh tác vụ đáy màn hình)',
        talkBackMessage:
            'Tab Cài đặt hệ thống. Nằm ở góc ngoài cùng bên phải của thanh tác vụ đáy màn hình. Chạm một lần vào Tab Cài đặt để tiếp tục.',
        simulatedView: _SimulatedViewType.favoriteTab,
        activeTabIndex: 2,
        targetKey: _settingsTabKey,
      ),

      // BƯỚC 12: MỤC KÊNH NỘI DUNG ĐANG THEO DÕI
      _OnboardingStepData(
        stepIndex: 12,
        title: '12. Quản lý Kênh Nội dung',
        description:
            'Thẻ Kênh nội dung nằm ở hàng đầu tiên trong màn hình Cài đặt. Chạm để xem các tác giả và kênh audio học tập mà bạn đang theo dõi.',
        targetHint: 'Chạm vào Thẻ "Kênh nội dung đang theo dõi" ở phần trên màn hình Cài đặt',
        talkBackMessage:
            'Kênh nội dung đang theo dõi. Nằm ở thẻ đầu tiên trong màn hình Cài đặt. Chạm một lần vào mục này để tiếp tục.',
        simulatedView: _SimulatedViewType.settingsTab,
        activeTabIndex: 3,
        targetKey: _settingsChannelsKey,
      ),

      // BƯỚC 13: MỤC LỊCH SỬ NGHE
      _OnboardingStepData(
        stepIndex: 13,
        title: '13. Nhật ký & Lịch sử Nghe',
        description:
            'Thẻ Lịch sử nghe nằm ngay bên dưới mục Kênh nội dung trong màn hình Cài đặt. Giúp bạn xem lại toàn bộ tiến độ nghe và làm bài trắc nghiệm của các bài học đã nghe.',
        targetHint: 'Chạm vào Thẻ "Lịch sử nghe & Trắc nghiệm" ở giữa màn hình Cài đặt',
        talkBackMessage:
            'Nhật ký và lịch sử nghe. Nằm ở thẻ thứ hai trong màn hình Cài đặt. Chạm một lần vào mục này để tiếp tục.',
        simulatedView: _SimulatedViewType.settingsTab,
        activeTabIndex: 3,
        targetKey: _settingsHistoryKey,
      ),

      // BƯỚC 14: HOÀN TẤT HƯỚNG DẪN
      const _OnboardingStepData(
        stepIndex: 14,
        title: '14. Hoàn tất Hướng dẫn Sử dụng',
        description:
            'Bạn đã nắm vững toàn bộ cách sử dụng ứng dụng! Bấm nút "Đã hiểu & Bắt đầu" màu vàng lớn ở góc dưới màn hình để bắt đầu học tập ngay.',
        targetHint: 'Chạm vào Nút "Đã hiểu & Bắt đầu" màu vàng lớn ở góc dưới màn hình',
        talkBackMessage:
            'Chúc mừng bạn đã hoàn tất toàn bộ hướng dẫn sử dụng ứng dụng! Hãy chạm vào nút Đã hiểu màu vàng lớn ở góc dưới màn hình để bắt đầu.',
        simulatedView: _SimulatedViewType.settingsTab,
        activeTabIndex: 3,
        targetKey: null,
      ),
    ];
  }

  /// Tính toán tọa độ Rect thực tế của GlobalKey từ RenderBox (Chính xác 100% mọi màn hình)
  Rect _getRectFromKey(GlobalKey? key) {
    if (key == null) return Rect.zero;
    final renderObject = key.currentContext?.findRenderObject();
    if (renderObject is RenderBox && renderObject.hasSize && renderObject.attached) {
      final position = renderObject.localToGlobal(Offset.zero);
      final size = renderObject.size;
      return position & size;
    }
    return Rect.zero;
  }

  void _announceCurrentStep() {
    if (!mounted) return;
    if (_currentStep < _steps.length) {
      final msg = _steps[_currentStep].talkBackMessage;

      // 1. Phát âm thanh giọng đọc TTS tiếng Việt qua SystemSettingsManager
      unawaited(SystemSettingsManager.instance.speak(msg, force: true));

      // 2. Gửi thông điệp đến trình đọc màn hình TalkBack/VoiceOver
      try {
        SemanticsService.announce(
          msg,
          TextDirection.ltr,
        );
      } catch (_) {}
    }
  }

  Future<void> _finishOnboarding() async {
    HapticFeedback.mediumImpact();
    // TẮT NGAY LẬP TỨC GIỌNG NÓI TTS KHI BẤM ĐÃ HIỂU / BỎ QUA
    unawaited(SystemSettingsManager.instance.stop());
    await OnboardingService.markCompleted();
    if (!mounted) return;
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      final user = SupabaseService.currentUser;
      if (user != null) {
        AppNavigator.replaceWithNamed(context, AppRoutes.home);
      } else {
        AppNavigator.replaceWithNamed(context, AppRoutes.login);
      }
    }
  }

  void _nextStep() {
    HapticFeedback.mediumImpact();

    if (_currentStep == 4) {
      _isPlayingSimulatedAudio = !_isPlayingSimulatedAudio;
    }

    if (_currentStep < _steps.length - 1) {
      setState(() {
        _currentStep++;
      });
      _announceCurrentStep();
      // Cập nhật lại vị trí RenderBox ở frame tiếp theo sau khi layout lại
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      _finishOnboarding();
    }
  }

  void _handleMissedTap() {
    if (_currentStep == _steps.length - 1) {
      _finishOnboarding();
      return;
    }
    HapticFeedback.vibrate();
    final msg = 'Vui lòng chạm đúng vùng mục tiêu được khoanh vùng. ${_steps[_currentStep].targetHint}';
    unawaited(SystemSettingsManager.instance.speak(msg, force: true));
    try {
      SemanticsService.announce(
        msg,
        TextDirection.ltr,
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final topPadding = MediaQuery.of(context).padding.top;
    final currentStepData = _steps[_currentStep];
    final targetRect = _getRectFromKey(currentStepData.targetKey);
    final bool hasTargetRect = targetRect != Rect.zero;

    return Scaffold(
      backgroundColor: _surfaceBg,
      body: GestureDetector(
        // Hỗ trợ cử chỉ vuốt ngang từ trái sang phải ở Bước 6 để quay về Trang chủ
        onHorizontalDragEnd: (details) {
          if (_currentStep == 5 && details.primaryVelocity != null && details.primaryVelocity! > 250) {
            _nextStep();
          }
        },
        child: Stack(
          children: [
            // 1. GIAO DIỆN MÔ PHỎNG THỰC TẾ 100% CỦA ỨNG DỤNG ALS (TẤT CẢ WIDGET CHUẨN KÍCH THƯỚC)
            _buildSimulatedAppView(currentStepData),

            // 2. LỚP PHỦ CHE MỜ (SPOTLIGHT OVERLAY MASK)
            Semantics(
              label: 'Màn hình hướng dẫn',
              hint: currentStepData.targetHint,
              child: GestureDetector(
                onTap: _handleMissedTap,
                child: CustomPaint(
                  size: screenSize,
                  painter: _SpotlightOverlayPainter(
                    targetRect: targetRect,
                    isCircle: _currentStep == 0 || _currentStep == 4,
                  ),
                ),
              ),
            ),

            // 3. VÒNG SÓNG VÀNG THU HÚT THỊ GIÁC (PULSE TARGET RING)
            if (hasTargetRect)
              Positioned(
                left: targetRect.left - 6,
                top: targetRect.top - 6,
                width: targetRect.width + 12,
                height: targetRect.height + 12,
                child: AnimatedBuilder(
                  animation: _pulseAnimation,
                  builder: (context, child) {
                    return Transform.scale(
                      scale: _pulseAnimation.value,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: (_currentStep == 0 || _currentStep == 4) ? BoxShape.circle : BoxShape.rectangle,
                          borderRadius: (_currentStep == 0 || _currentStep == 4) ? null : BorderRadius.circular(20),
                          border: Border.all(color: _primaryInk, width: 3.5),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x88FACC15),
                              blurRadius: 18,
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

            // 4. VÙNG CHẠM TƯƠNG TÁC CHÍNH XÁC VÀO TARGET
            if (hasTargetRect)
              Positioned(
                left: targetRect.left,
                top: targetRect.top,
                width: targetRect.width,
                height: targetRect.height,
                child: Semantics(
                  button: true,
                  enabled: true,
                  label: currentStepData.title,
                  hint: currentStepData.targetHint,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _nextStep,
                    child: Container(color: Colors.transparent),
                  ),
                ),
              ),

            // 5. NÚT "BỎ QUA" CỐ ĐỊNH Ở GÓC TRÊN BÊN PHẢI
            Positioned(
              top: topPadding + 6,
              right: 16,
              child: Semantics(
                button: true,
                label: 'Bỏ qua hướng dẫn',
                hint: 'Chạm một lần để bỏ qua hướng dẫn và tiến vào màn hình đăng nhập ngay',
                child: TextButton.icon(
                  onPressed: _finishOnboarding,
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: _textDark,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    elevation: 4,
                    shadowColor: const Color(0x33000000),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: const BorderSide(color: _amberDark, width: 1.8),
                    ),
                  ),
                  icon: const Icon(Icons.skip_next_rounded, color: _amberDark, size: 18),
                  label: Text(
                    'Bỏ qua',
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: _textDark,
                    ),
                  ),
                ),
              ),
            ),

            // 6. CARD VĂN BẢN HƯỚNG DẪN MÀU TRẮNG SÁNG
            _buildGuidanceCard(screenSize, topPadding, currentStepData, targetRect),
          ],
        ),
      ),
    );
  }

  /// Card chứa thông tin văn bản hướng dẫn màu trắng sáng (Co giãn vừa vặn theo nội dung chữ)
  Widget _buildGuidanceCard(
    Size screenSize,
    double topPadding,
    _OnboardingStepData step,
    Rect targetRect,
  ) {
    final bool isStepLast = step.stepIndex == _steps.length;
    final bool placeOnBottom = !isStepLast && targetRect != Rect.zero && targetRect.top < screenSize.height / 2;

    double? posTop;
    double? posBottom;

    if (isStepLast || targetRect == Rect.zero) {
      posTop = screenSize.height / 2 - 130;
      posBottom = null;
    } else if (placeOnBottom) {
      posTop = targetRect.bottom + 16;
      posBottom = null;
    } else {
      posBottom = (screenSize.height - targetRect.top) + 16;
      posTop = null;
    }

    return Positioned(
      top: posTop,
      bottom: posBottom,
      left: 18,
      right: 18,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: _primaryInk, width: 2),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 20,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    step.title,
                    style: GoogleFonts.inter(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: _amberDark,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _primaryInk,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${step.stepIndex}/${_steps.length}',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: _textDark,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              step.description,
              style: GoogleFonts.inter(
                fontSize: 14,
                height: 1.4,
                fontWeight: FontWeight.w500,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(Icons.touch_app_rounded, color: _amberDark, size: 18),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    step.targetHint,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: _amberDark,
                    ),
                  ),
                ),
              ],
            ),
            if (isStepLast) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: Semantics(
                  button: true,
                  label: SupabaseService.currentUser != null ? 'Đã hiểu & Hoàn tất hướng dẫn' : 'Đã hiểu & Bắt đầu Đăng nhập',
                  hint: 'Chạm một lần để hoàn thành hướng dẫn',
                  child: ElevatedButton(
                    onPressed: _finishOnboarding,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryInk,
                      foregroundColor: _textDark,
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      SupabaseService.currentUser != null ? 'Đã hiểu & Hoàn tất hướng dẫn' : 'Đã hiểu & Bắt đầu Đăng nhập',
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Khung Giao diện thực tế ALS được mô phỏng chuẩn 100% với HomePage & AudioScreen
  Widget _buildSimulatedAppView(_OnboardingStepData step) {
    final viewType = step.simulatedView;

    Widget bodyWidget;
    switch (viewType) {
      case _SimulatedViewType.homeTab:
        bodyWidget = _buildSimulatedHomeContent();
        break;
      case _SimulatedViewType.audioScreen:
        bodyWidget = _buildSimulatedAudioScreenContent();
        break;
      case _SimulatedViewType.communityTab:
        bodyWidget = _buildSimulatedCommunityContent();
        break;
      case _SimulatedViewType.favoriteTab:
        bodyWidget = _buildSimulatedFavoriteContent();
        break;
      case _SimulatedViewType.settingsTab:
        bodyWidget = _buildSimulatedSettingsContent();
        break;
    }

    final bool isAudioView = viewType == _SimulatedViewType.audioScreen;

    const tabTitles = ['Trang chủ', 'Cộng đồng', 'Yêu thích', 'Cài đặt'];

    return Scaffold(
      backgroundColor: _surfaceBg,
      // ─── Header Vàng Trùng khớp 100% với HomePage & AudioScreen ───────────────────────
      appBar: isAudioView
          ? AppBar(
              backgroundColor: _primaryInk,
              elevation: 0,
              leading: Container(
                key: _playerBackButtonKey,
                margin: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: Colors.transparent,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.arrow_back_rounded, color: Color(0xFF111827), size: 24),
              ),
              title: Text(
                'Đang phát audio',
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF111827),
                ),
              ),
            )
          : PreferredSize(
              preferredSize: const Size.fromHeight(60),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                color: _primaryInk,
                child: SafeArea(
                  bottom: false,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        tabTitles[step.activeTabIndex],
                        style: GoogleFonts.inter(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: _textDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

      body: SafeArea(
        top: false,
        child: bodyWidget,
      ),

      // ─── Floating Mic AI Notch Docked Center (72x72dp Giống 100% HomePage) ────────
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: Container(
        key: _micButtonKey,
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: const Color(0xFFFACC15),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFACC15).withValues(alpha: 0.4),
              blurRadius: 16,
              spreadRadius: 2,
            ),
          ],
        ),
        child: const Icon(Icons.mic_rounded, color: Color(0xFF111827), size: 36),
      ),

      // ─── Bottom Navigation Bar (60dp Giống 100% HomePage) ──────────────────────
      bottomNavigationBar: !isAudioView
          ? BottomAppBar(
              shape: const CircularNotchedRectangle(),
              notchMargin: 8.0,
              color: Colors.white,
              elevation: 10.0,
              padding: EdgeInsets.zero,
              height: 60,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildNavItem(0, Icons.home_rounded, 'Trang chủ', step.activeTabIndex == 0),
                        _buildNavItem(1, Icons.groups_rounded, 'Cộng đồng', step.activeTabIndex == 1, navKey: _communityTabKey),
                      ],
                    ),
                  ),
                  const SizedBox(width: 76),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildNavItem(2, Icons.favorite_rounded, 'Yêu thích', step.activeTabIndex == 2, navKey: _favoriteTabKey),
                        _buildNavItem(3, Icons.settings_rounded, 'Cài đặt', step.activeTabIndex == 3, navKey: _settingsTabKey),
                      ],
                    ),
                  ),
                ],
              ),
            )
          : null,
    );
  }

  /// Giao diện Trang Chủ Mô Phỏng (Dữ liệu giả chuẩn mục tiêu học tập người khiếm thị)
  Widget _buildSimulatedHomeContent() {
    return Column(
      children: [
        // 1. Search Bar chuẩn HomeTab
        Container(
          key: _searchBarKey,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Color(0x0A000000),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  height: 52,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F3F8),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: _cardBorder),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.search_rounded, color: Color(0xFF6B7280), size: 24),
                      const SizedBox(width: 10),
                      Text(
                        'Tìm bài học, kênh tác giả...',
                        style: GoogleFonts.inter(fontSize: 15, color: const Color(0xFF9CA3AF)),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 52,
                height: 52,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: _primaryInk,
                ),
                child: const Icon(Icons.mic_rounded, color: _textDark, size: 26),
              ),
            ],
          ),
        ),

        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(top: 12, bottom: 24),
            children: [
              // 2. Thẻ Đang nghe dở Hero Spotlight Card
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  key: _continueListeningCardKey,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFACC15), Color(0xFFEAB308)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x33FACC15),
                        blurRadius: 14,
                        offset: Offset(0, 5),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: _textDark,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '🎧 ĐANG NGHE DỞ',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: _primaryInk,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Kỹ năng Định vị & Di chuyển bằng Âm thanh',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: _textDark,
                                    height: 1.25,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(Icons.record_voice_over_rounded, size: 14, color: Color(0xFF1F2937)),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        'Kênh Học tập Audify',
                                        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF1F2937)),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(Icons.headphones_rounded, size: 13, color: _textDark),
                                    const SizedBox(width: 3),
                                    Text('1,280', style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: _textDark)),
                                    const SizedBox(width: 12),
                                    const Icon(Icons.favorite_rounded, size: 13, color: Color(0xFF991B1B)),
                                    const SizedBox(width: 3),
                                    Text('340', style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: _textDark)),
                                    const SizedBox(width: 12),
                                    const Icon(Icons.access_time_rounded, size: 13, color: Color(0xFF1F2937)),
                                    const SizedBox(width: 3),
                                    Text('15:00', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF1F2937))),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            width: 48,
                            height: 48,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: _textDark,
                            ),
                            child: const Icon(Icons.play_arrow_rounded, size: 32, color: _primaryInk),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // 3. Section Chọn Chủ Đề Học Tập
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _cardBorder, width: 1.5),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0A000000),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.tune_rounded, size: 24, color: _amberDark),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Chủ đề bài học',
                              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: const Color(0xFF6B7280)),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _selectedTopicName,
                              style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w800, color: _textDark),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_drop_down_circle_rounded, color: _amberDark, size: 28),
                    ],
                  ),
                ),
              ),

              // 4. Section Header Bài học gợi ý
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
                child: Row(
                  children: [
                    Text(
                      'Bài học gợi ý cho bạn',
                      style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w800, color: _textDark),
                    ),
                  ],
                ),
              ),

              // 5. Danh sách Bài học gợi ý
              _buildSimulatedLessonCard(
                'Bài 1: Kỹ năng Định vị & Di chuyển bằng Âm thanh',
                'Kênh Học tập Audify',
                '2,150',
                '480',
                '18:30',
                true,
                cardKey: _firstLessonCardKey,
              ),
              _buildSimulatedLessonCard(
                'Bài 2: Sử dụng Trợ lý Giọng nói AI trong Đời sống',
                'Thư viện Âm thanh Trợ năng',
                '1,820',
                '310',
                '22:15',
                false,
              ),
              _buildSimulatedLessonCard(
                'Bài 3: Bí quyết Đọc Sách nói & Học Ngoại ngữ qua Audio',
                'Chuyên gia Trợ năng Di động',
                '950',
                '195',
                '14:40',
                false,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Giao diện Trình phát Audio Mô Phỏng
  Widget _buildSimulatedAudioScreenContent() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Player Card chuẩn 100% audio_screen.dart
          Card(
            color: Colors.white,
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Bài 1: Kỹ năng Định vị & Di chuyển bằng Âm thanh',
                    style: GoogleFonts.inter(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF111827),
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.headphones_rounded, size: 14, color: _amberDark),
                            const SizedBox(width: 4),
                            Text(
                              '2,150 lượt nghe',
                              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: _amberDark),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.favorite_rounded, size: 14, color: Color(0xFFDC2626)),
                            const SizedBox(width: 4),
                            Text(
                              '480 lượt thích',
                              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFFDC2626)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Hướng dẫn chi tiết phương pháp nhận diện môi trường xung quanh bằng cảm giác âm thanh và tiếng vang.',
                    style: GoogleFonts.inter(fontSize: 13.5, color: const Color(0xFF4B5563), height: 1.35),
                  ),
                  const SizedBox(height: 14),

                  // Kênh tác giả
                  Row(
                    children: [
                      const CircleAvatar(
                        radius: 22,
                        backgroundColor: _primaryInk,
                        child: Text('A', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _textDark)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Trung tâm Khiếm thị Audify',
                              style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: _textDark),
                            ),
                            Text(
                              '1,250 người theo dõi',
                              style: GoogleFonts.inter(fontSize: 12.5, color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: _primaryInk,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.person_add_rounded, size: 14, color: _textDark),
                            const SizedBox(width: 4),
                            Text(
                              'Follow',
                              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w800, color: _textDark),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Thanh Slider tua audio
                  SliderTheme(
                    data: SliderThemeData(
                      trackHeight: 6,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
                      activeTrackColor: _primaryInk,
                      inactiveTrackColor: const Color(0xFFE5E7EB),
                      thumbColor: _textDark,
                    ),
                    child: Slider(
                      value: 225,
                      min: 0,
                      max: 1110,
                      onChanged: (val) {},
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('03:45', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: const Color(0xFF374151))),
                        Text('18:30', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: const Color(0xFF374151))),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Hàng nút điều khiển nghe nhạc 5 NÚT NỀN VÀNG TRÒN
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildYellowCircleIconButton(Icons.skip_previous_rounded, 44, 22),
                      _buildYellowCircleIconButton(Icons.replay_10_rounded, 44, 22),
                      Container(
                        key: _playPauseButtonKey,
                        width: 64,
                        height: 64,
                        decoration: const BoxDecoration(
                          color: _primaryInk,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _isPlayingSimulatedAudio ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          size: 38,
                          color: _textDark,
                        ),
                      ),
                      _buildYellowCircleIconButton(Icons.forward_10_rounded, 44, 22),
                      _buildYellowCircleIconButton(Icons.skip_next_rounded, 44, 22),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Action Row Card
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _cardBorder),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Row(
                  children: [
                    Icon(
                      _isAudioFavorited ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      color: _isAudioFavorited ? Colors.red : _textDark,
                      size: 20,
                    ),
                    const SizedBox(width: 6),
                    Text('Yêu thích', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold, color: _textDark)),
                  ],
                ),
                Row(
                  children: [
                    const Icon(Icons.playlist_add_rounded, color: _textDark, size: 20),
                    const SizedBox(width: 6),
                    Text('Lưu', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold, color: _textDark)),
                  ],
                ),
                Row(
                  children: [
                    const Icon(Icons.speed_rounded, color: _textDark, size: 20),
                    const SizedBox(width: 6),
                    Text('1.25x', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold, color: _textDark)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Sub Tabs Bình luận & Audio gợi ý
          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Text('Bình luận (12)', style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold, color: _amberDark)),
                    const SizedBox(height: 6),
                    Container(height: 3, color: _amberDark),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text('Audio gợi ý', style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.grey.shade600)),
                    const SizedBox(height: 6),
                    Container(height: 1, color: Colors.grey.shade300),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Comment Input Bar
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 46,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(23),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Nhập bình luận...', style: GoogleFonts.inter(fontSize: 14, color: Colors.grey.shade500)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(color: Color(0xFF0F172A), shape: BoxShape.circle),
                child: const Icon(Icons.auto_awesome_rounded, color: _primaryInk, size: 20),
              ),
              const SizedBox(width: 8),
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(color: _primaryInk, shape: BoxShape.circle),
                child: const Icon(Icons.send_rounded, color: _textDark, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Comment Item
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _cardBorder)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const CircleAvatar(radius: 18, backgroundColor: Color(0xFFE0F2FE), child: Text('M', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0284C7)))),
                    const SizedBox(width: 10),
                    Text('Học viên Minh Anh', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold, color: _textDark)),
                    const SizedBox(width: 6),
                    Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(6)), child: Text('Audify', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _amberDark))),
                    const Spacer(),
                    Text('2 ngày', style: GoogleFonts.inter(fontSize: 12, color: Colors.grey.shade500)),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Bài giảng rất dễ hiểu và thực tế cho người khiếm thị như mình!', style: GoogleFonts.inter(fontSize: 13.5, color: _textDark)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text('Trả lời', style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: _amberDark)),
                    const SizedBox(width: 16),
                    Text('v Xem 3 phản hồi', style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: _amberDark)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildYellowCircleIconButton(IconData icon, double boxSize, double iconSize) {
    return Container(
      width: boxSize,
      height: boxSize,
      decoration: const BoxDecoration(
        color: _primaryInk,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: iconSize, color: _textDark),
    );
  }

  /// Giao diện Tab Cộng Đồng Mô Phỏng
  Widget _buildSimulatedCommunityContent() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Search Bar CommunityTab
        TextField(
          decoration: InputDecoration(
            hintText: 'Nhập tên Cộng đồng, Tác giả...',
            hintStyle: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF6B7280)),
            prefixIcon: const Icon(Icons.search_rounded, color: _amberDark, size: 24),
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
            contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
          ),
        ),
        const SizedBox(height: 14),

        // Filter Chips Row
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: ['Tất cả', 'Diamond', 'Platinum', 'Gold', 'Silver', 'Bronze'].map((tier) {
              final isSel = tier == 'Tất cả';
              return Container(
                margin: const EdgeInsets.only(right: 8),
                child: Chip(
                  label: Text(tier, style: GoogleFonts.inter(fontSize: 12.5, fontWeight: isSel ? FontWeight.bold : FontWeight.w600, color: isSel ? Colors.white : _textDark)),
                  backgroundColor: isSel ? _amberDark : const Color(0xFFF1F5F9),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 16),

        // Card 1: Khối Tiến Độ XP Hôm Nay
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _amberDark.withValues(alpha: 0.3), width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.bolt_rounded, color: _primaryInk, size: 20),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'TIẾN ĐỘ TÍCH LŨY XP HÔM NAY',
                      style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text('1,450 / 15K', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w900, color: _primaryInk)),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: const LinearProgressIndicator(value: 0.1, minHeight: 8, backgroundColor: Colors.white12, color: _primaryInk),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Card 2: Section Cộng đồng đã tham gia (Có TargetKey tương tác)
        Container(
          key: _communityCardKey,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.verified_rounded, color: _tealAccent, size: 20),
                  const SizedBox(width: 8),
                  Text('CỘNG ĐỒNG ĐÃ THAM GIA (1)', style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: _textDark)),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE2E8F0))),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: Colors.amber.shade100, borderRadius: BorderRadius.circular(8)),
                      child: Text('🥇 Bronze', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: _amberDark)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('CLB Định vị & Học tập Audify', style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.bold, color: _textDark)),
                          Text('128 thành viên thi đua • 1,450 XP', style: GoogleFonts.inter(fontSize: 12, color: Colors.grey.shade600)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Card 3: Top 10 Bảng xếp hạng XP
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.emoji_events_rounded, color: _amberDark, size: 20),
                  const SizedBox(width: 8),
                  Text('TOP 10 BẢNG XẾP HẠNG XP MÙA GIẢI', style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: _textDark)),
                ],
              ),
              const SizedBox(height: 12),
              _buildLeaderboardRow(1, 'CLB Định vị & Học tập Audify', '1,450 XP', '128 thành viên'),
              const Divider(height: 16),
              _buildLeaderboardRow(2, 'Cộng đồng Sách nói Trợ năng', '1,120 XP', '95 thành viên'),
              const Divider(height: 16),
              _buildLeaderboardRow(3, 'Hội Độc giả Khiếm thị Việt Nam', '980 XP', '82 thành viên'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLeaderboardRow(int rank, String name, String xp, String members) {
    final colors = [const Color(0xFFD97706), const Color(0xFF64748B), const Color(0xFFB45309)];
    return Row(
      children: [
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(color: rank <= 3 ? colors[rank - 1].withValues(alpha: 0.15) : Colors.grey.shade100, shape: BoxShape.circle),
          child: Center(child: Text('$rank', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: rank <= 3 ? colors[rank - 1] : Colors.grey.shade700, fontSize: 13))),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold, color: _textDark), maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(members, style: GoogleFonts.inter(fontSize: 12, color: Colors.grey.shade600)),
            ],
          ),
        ),
        Text(xp, style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w800, color: _amberDark)),
      ],
    );
  }

  /// Giao diện Tab Yêu Thích Mô Phỏng
  Widget _buildSimulatedFavoriteContent() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Hero Header Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFEF9C3), Color(0xFFFEF08A)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFFEF08A), width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: const Icon(Icons.folder_special_rounded, color: _amberDark, size: 30),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Thư viện yêu thích', style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.bold, color: _textDark)),
                        Text('2 danh sách phát • 17 audio', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: _amberDark)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(color: _primaryInk, borderRadius: BorderRadius.circular(14)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.add_circle_rounded, color: _textDark, size: 22),
                    const SizedBox(width: 10),
                    Text('Tạo danh sách phát mới', style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold, color: _textDark)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        Text('Danh sách của bạn (2)', style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.bold, color: _textDark)),
        const SizedBox(height: 12),

        // Default Favorite Playlist Card
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _cardBorder)),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.favorite_rounded, color: Color(0xFFDC2626), size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Bài học đã thích', style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold, color: _textDark)),
                    Text('Yêu thích mặc định • 12 bài học', style: GoogleFonts.inter(fontSize: 12.5, color: Colors.grey.shade600)),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Custom Playlist Card (Có TargetKey tương tác)
        Container(
          key: _playlistCardKey,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _cardBorder)),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.folder_rounded, color: _amberDark, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Kỹ năng Trợ năng & Độc lập', style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold, color: _textDark)),
                    Text('5 bài học audio cá nhân', style: GoogleFonts.inter(fontSize: 12.5, color: Colors.grey.shade600)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Giao diện Tab Cài Đặt Mô Phỏng
  Widget _buildSimulatedSettingsContent() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 1. Profile Card (Dữ liệu giả chuẩn học viên Audify)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _cardBorder)),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 28,
                backgroundColor: Color(0xFF0284C7),
                child: Text('N', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Nguyễn Văn Nam', style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.bold, color: _textDark)),
                    const SizedBox(height: 2),
                    Text('nam.nguyen@audify.app', style: GoogleFonts.inter(fontSize: 12.5, color: Colors.grey.shade600)),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.edit_rounded, size: 14, color: _textDark),
                label: Text('Đổi tên', style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: _textDark)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. Kênh nội dung Card (TargetKey cho Bước 12)
        Container(
          key: _settingsChannelsKey,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _cardBorder)),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: const Color(0xFFE0F2FE), borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.podcasts_rounded, color: Color(0xFF0284C7), size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Kênh nội dung', style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold, color: _textDark)),
                    const SizedBox(height: 2),
                    Text('Xem các kênh nội dung bạn đang theo dõi', style: GoogleFonts.inter(fontSize: 12.5, color: Colors.grey.shade600)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.grey, size: 24),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. Lịch sử nghe Card (TargetKey cho Bước 13)
        Container(
          key: _settingsHistoryKey,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _cardBorder)),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.history_rounded, color: _amberDark, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Lịch sử nghe', style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold, color: _textDark)),
                    const SizedBox(height: 2),
                    Text('Xem lại các bài giảng đã nghe gần đây', style: GoogleFonts.inter(fontSize: 12.5, color: Colors.grey.shade600)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.grey, size: 24),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 4. Cài đặt giọng nói phản hồi Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _cardBorder)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.equalizer_rounded, color: _amberDark, size: 22),
                  const SizedBox(width: 10),
                  Text('Cài đặt giọng nói phản hồi', style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold, color: _textDark)),
                ],
              ),
              const Divider(height: 24),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: true,
                onChanged: (v) {},
                title: Text('Phản hồi bằng giọng AI', style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.bold, color: _textDark)),
                subtitle: Text('Đọc thông báo và kết quả lệnh giọng nói', style: GoogleFonts.inter(fontSize: 12.5, color: Colors.grey.shade600)),
                activeThumbColor: _amberDark,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: true,
                onChanged: (v) {},
                title: Text('Nút Mic AI ở giữa thanh điều hướng', style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.bold, color: _textDark)),
                subtitle: Text('Hiển thị nút Mic tròn nổi ở đáy màn hình', style: GoogleFonts.inter(fontSize: 12.5, color: Colors.grey.shade600)),
                activeThumbColor: _amberDark,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: true,
                onChanged: (v) {},
                title: Text('Thông báo bài học mới', style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.bold, color: _textDark)),
                subtitle: Text('Nhận thông báo bài học mới từ kênh theo dõi', style: GoogleFonts.inter(fontSize: 12.5, color: Colors.grey.shade600)),
                activeThumbColor: _amberDark,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSimulatedLessonCard(String title, String channel, String listens, String likes, String duration, bool isFirst, {GlobalKey? cardKey}) {
    return Semantics(
      container: true,
      button: true,
      label: 'Bài học: $title, Kênh: $channel, Thời lượng: $duration',
      hint: 'Chạm để tiếp tục',
      child: Container(
        key: cardKey,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isFirst ? _primaryInk : _cardBorder, width: isFirst ? 1.8 : 1.2),
          boxShadow: const [
            BoxShadow(
              color: Color(0x06000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.play_arrow_rounded, color: _amberDark, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold, color: _textDark),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.record_voice_over_rounded, size: 12, color: Color(0xFF6B7280)),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(channel, style: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFF6B7280)), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.headphones_rounded, size: 12, color: Color(0xFF6B7280)),
                      const SizedBox(width: 3),
                      Text(listens, style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF6B7280))),
                      const SizedBox(width: 10),
                      const Icon(Icons.favorite_rounded, size: 12, color: Color(0xFFDC2626)),
                      const SizedBox(width: 3),
                      Text(likes, style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF6B7280))),
                      const SizedBox(width: 10),
                      const Icon(Icons.access_time_rounded, size: 12, color: Color(0xFF6B7280)),
                      const SizedBox(width: 3),
                      Text(duration, style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF6B7280))),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label, bool isSelected, {GlobalKey? navKey}) {
    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      label: 'Tab $label',
      child: Container(
        key: navKey,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSelected ? _primaryInk : Colors.grey.shade600,
              size: index == 1 ? 34.0 : 30.0,
            ),
          ],
        ),
      ),
    );
  }
}

/// CustomPainter đục lỗ sáng Target (Spotlight Mask)
class _SpotlightOverlayPainter extends CustomPainter {
  _SpotlightOverlayPainter({
    required this.targetRect,
    required this.isCircle,
  });

  final Rect targetRect;
  final bool isCircle;

  @override
  void paint(Canvas canvas, Size size) {
    final backgroundPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));

    final spotlightPath = Path();
    if (targetRect != Rect.zero) {
      if (isCircle) {
        spotlightPath.addOval(
          Rect.fromCircle(
            center: targetRect.center,
            radius: targetRect.width / 2 + 4,
          ),
        );
      } else {
        spotlightPath.addRRect(
          RRect.fromRectAndRadius(
            targetRect.inflate(6),
            const Radius.circular(16),
          ),
        );
      }
    }

    final maskPath = Path.combine(
      PathOperation.difference,
      backgroundPath,
      spotlightPath,
    );

    final paint = Paint()
      ..color = const Color(0x8C000000) // Màng mờ 55%
      ..style = PaintingStyle.fill;

    canvas.drawPath(maskPath, paint);
  }

  @override
  bool shouldRepaint(covariant _SpotlightOverlayPainter oldDelegate) {
    return oldDelegate.targetRect != targetRect || oldDelegate.isCircle != isCircle;
  }
}
