/* Hallmark · genre: interactive-walkthrough · accessibility: TalkBack/VoiceOver, HapticFeedback, High-Contrast Light Theme */

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../config/routes/app_routes.dart';
import '../../../core/services/onboarding_service.dart';
import '../../../core/utils/app_navigator.dart';

/// Class định nghĩa từng bước trong Hướng dẫn tương tác
class _OnboardingStepData {
  const _OnboardingStepData({
    required this.stepIndex,
    required this.title,
    required this.description,
    required this.targetHint,
    required this.talkBackMessage,
    required this.targetRectGetter,
  });

  final int stepIndex;
  final String title;
  final String description;
  final String targetHint;
  final String talkBackMessage;
  final Rect Function(Size screenSize, double topPadding, double bottomPadding) targetRectGetter;
}

/// Màn hình Hướng dẫn Sử dụng Tương tác Lần đầu (Interactive Onboarding)
class InteractiveOnboardingScreen extends StatefulWidget {
  const InteractiveOnboardingScreen({super.key});

  @override
  State<InteractiveOnboardingScreen> createState() =>
      _InteractiveOnboardingScreenState();
}

class _InteractiveOnboardingScreenState
    extends State<InteractiveOnboardingScreen>
    with SingleTickerProviderStateMixin {
  // Hallmark Design Tokens (Light Theme & High Contrast)
  static const Color _primaryInk = Color(0xFFFACC15);
  static const Color _amberDark = Color(0xFFD97706);
  static const Color _surfaceBg = Color(0xFFF6F5FA);
  static const Color _textDark = Color(0xFF111827);

  int _currentStep = 0;
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;

  final List<_OnboardingStepData> _steps = [
    _OnboardingStepData(
      stepIndex: 1,
      title: '1. Trợ lý AI Giọng nói',
      description:
          'Đây là nút Trợ lý AI bằng giọng nói ở trung tâm ứng dụng. Bạn có thể nhấn và nói các câu lệnh như "Nghe bài giảng", "Tua 10 giây", "Chuyển tab Cài đặt"...',
      targetHint: 'Chạm một lần vào Nút Mic Vàng ở thanh tác vụ nằm bên dưới để tiếp tục',
      talkBackMessage:
          'Bước 1 trên 6: Đây là nút Trợ lý AI Giọng nói. Chạm một lần vào Nút Mic Vàng ở thanh tác vụ nằm bên dưới để tiếp tục.',
      targetRectGetter: (size, topPadding, bottomPadding) {
        return Rect.fromCircle(
          center: Offset(size.width / 2, size.height - bottomPadding - 55.0),
          radius: 33,
        );
      },
    ),
    _OnboardingStepData(
      stepIndex: 2,
      title: '2. Thanh Tìm kiếm Bài giảng',
      description:
          'Dùng để tìm kiếm bất kỳ bài học audio, tác giả hoặc chủ đề học tập nào. Bạn chỉ cần nhập từ khóa và nhấn Tìm kiếm.',
      targetHint: 'Chạm một lần vào Ô tìm kiếm ở phía trên màn hình',
      talkBackMessage:
          'Bước 2 trên 6: Thanh tìm kiếm bài học. Chạm một lần vào ô tìm kiếm ở phía trên màn hình để tiếp tục.',
      targetRectGetter: (size, topPadding, bottomPadding) => Rect.fromLTWH(
        16,
        topPadding + 60,
        size.width - 32,
        50,
      ),
    ),
    _OnboardingStepData(
      stepIndex: 3,
      title: '3. Tab Yêu thích & Danh sách phát',
      description:
          'Nơi lưu trữ các danh sách phát cá nhân và bài học bạn yêu thích để dễ dàng nghe lại bất kỳ lúc nào.',
      targetHint: 'Chạm một lần vào Tab Yêu thích ở thanh tác vụ nằm bên dưới',
      talkBackMessage:
          'Bước 3 trên 6: Tab Yêu thích. Chạm một lần vào Tab Yêu thích ở thanh tác vụ nằm bên dưới để tiếp tục.',
      targetRectGetter: (size, topPadding, bottomPadding) {
        final w = size.width;
        final leftWidth = (w - 76) / 2;
        final centerX = leftWidth * 0.75;
        final barCenterY = size.height - bottomPadding - 30.0;
        return Rect.fromCenter(
          center: Offset(centerX, barCenterY),
          width: leftWidth / 2 + 10,
          height: 48,
        );
      },
    ),
    _OnboardingStepData(
      stepIndex: 4,
      title: '4. Tab Kênh Nội dung & Tác giả',
      description:
          'Theo dõi các kênh tác giả bài giảng mà bạn yêu thích để nhận ngay thông báo khi có bài giảng audio mới.',
      targetHint: 'Chạm một lần vào Tab Kênh follow ở thanh tác vụ nằm bên dưới',
      talkBackMessage:
          'Bước 4 trên 6: Tab Kênh nội dung. Chạm một lần vào Tab Kênh follow ở thanh tác vụ nằm bên dưới để tiếp tục.',
      targetRectGetter: (size, topPadding, bottomPadding) {
        final w = size.width;
        final leftWidth = (w - 76) / 2;
        final rightStart = leftWidth + 76;
        final rightWidth = leftWidth;
        final centerX = rightStart + rightWidth * 0.25;
        final barCenterY = size.height - bottomPadding - 30.0;
        return Rect.fromCenter(
          center: Offset(centerX, barCenterY),
          width: rightWidth / 2 + 10,
          height: 48,
        );
      },
    ),
    _OnboardingStepData(
      stepIndex: 5,
      title: '5. Tab Cài đặt & Giọng đọc AI',
      description:
          'Tùy chỉnh tốc độ đọc của AI (từ 0.75x đến 2.0x), bật/tắt phản hồi âm thanh chủ động và quản lý hồ sơ cá nhân.',
      targetHint: 'Chạm một lần vào Tab Cài đặt ở góc phải thanh tác vụ nằm bên dưới',
      talkBackMessage:
          'Bước 5 trên 6: Tab Cài đặt. Chạm một lần vào Tab Cài đặt ở góc phải thanh tác vụ nằm bên dưới để tiếp tục.',
      targetRectGetter: (size, topPadding, bottomPadding) {
        final w = size.width;
        final leftWidth = (w - 76) / 2;
        final rightStart = leftWidth + 76;
        final rightWidth = leftWidth;
        final centerX = rightStart + rightWidth * 0.75;
        final barCenterY = size.height - bottomPadding - 30.0;
        return Rect.fromCenter(
          center: Offset(centerX, barCenterY),
          width: rightWidth / 2 + 10,
          height: 48,
        );
      },
    ),
    _OnboardingStepData(
      stepIndex: 6,
      title: '6. Sẵn sàng Học tập cùng ALS!',
      description:
          'Bạn đã nắm rõ toàn bộ bố cục và cách sử dụng ứng dụng. Hãy đăng nhập ngay để bắt đầu hành trình học tập qua âm thanh!',
      targetHint: 'Chạm một lần nút "Đã hiểu & Bắt đầu Đăng nhập" bên dưới',
      talkBackMessage:
          'Bước 6 trên 6: Bạn đã hoàn thành hướng dẫn. Chạm một lần nút Đã hiểu Bắt đầu Đăng nhập bên dưới để tiến vào màn hình đăng nhập.',
      targetRectGetter: (size, topPadding, bottomPadding) => Rect.zero, // Bước 6/6 không khoanh nền
    ),
  ];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Đọc hướng dẫn bước 1 ngay từ khi mở màn hình
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _announceCurrentStep();
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _announceCurrentStep() {
    if (_currentStep < _steps.length) {
      SemanticsService.announce(
        _steps[_currentStep].talkBackMessage,
        TextDirection.ltr,
      );
    }
  }

  Future<void> _finishOnboarding() async {
    HapticFeedback.mediumImpact();
    await OnboardingService.markCompleted();
    if (!mounted) return;
    AppNavigator.replaceWithNamed(context, AppRoutes.login);
  }

  void _nextStep() {
    HapticFeedback.mediumImpact();
    if (_currentStep < _steps.length - 1) {
      setState(() {
        _currentStep++;
      });
      _announceCurrentStep();
    } else {
      _finishOnboarding();
    }
  }

  void _handleMissedTap() {
    if (_currentStep == _steps.length - 1) {
      // Ở bước 6/6, chạm vào màn hình sẽ kích hoạt hoàn thành hướng dẫn
      _finishOnboarding();
      return;
    }
    HapticFeedback.vibrate();
    SemanticsService.announce(
      'Vui lòng chạm đúng vùng mục tiêu được khoanh vùng. ${_steps[_currentStep].targetHint}',
      TextDirection.ltr,
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final topPadding = MediaQuery.of(context).padding.top;
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final currentStepData = _steps[_currentStep];
    final targetRect = currentStepData.targetRectGetter(screenSize, topPadding, bottomPadding);
    final bool hasTargetRect = targetRect != Rect.zero;

    return Scaffold(
      backgroundColor: _surfaceBg,
      body: Stack(
        children: [
          // 1. GIAO DIỆN MÔ PHỎNG THỰC TẾ 100% CỦA ỨNG DỤNG ALS
          _buildSimulatedAppView(),

          // 2. LỚP PHỦ CHE MỜ (SPOTLIGHT OVERLAY)
          GestureDetector(
            onTap: _handleMissedTap,
            child: CustomPaint(
              size: screenSize,
              painter: _SpotlightOverlayPainter(
                targetRect: targetRect,
                isCircle: _currentStep == 0,
              ),
            ),
          ),

          // 3. VÒNG SÓNG VÀNG THU HÚT THỊ GIÁC (PULSE TARGET RING - CHỈ HIỂN THỊ KHI CÓ TARGET)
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
                        shape: _currentStep == 0 ? BoxShape.circle : BoxShape.rectangle,
                        borderRadius: _currentStep == 0 ? null : BorderRadius.circular(20),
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

          // 4. VÙNG CHẠM TƯƠNG TÁC CHÍNH XÁC VÀO TARGET (CHỈ HIỂN THỊ KHI CÓ TARGET)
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

          // 5. NÚT "BỎ QUA" MÀU TRẮNG SÁNG CỐ ĐỊNH Ở GÓC TRÊN BÊN PHẢI
          Positioned(
            top: topPadding + 10,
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
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  elevation: 4,
                  shadowColor: const Color(0x33000000),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: const BorderSide(color: _amberDark, width: 1.8),
                  ),
                ),
                icon: const Icon(Icons.skip_next_rounded, color: _amberDark, size: 20),
                label: Text(
                  'Bỏ qua',
                  style: GoogleFonts.inter(
                    fontSize: 14.5,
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
    );
  }

  /// Card chứa thông tin văn bản hướng dẫn màu trắng sáng
  Widget _buildGuidanceCard(
    Size screenSize,
    double topPadding,
    _OnboardingStepData step,
    Rect targetRect,
  ) {
    final bool isStep6 = step.stepIndex == 6;
    final bool placeOnBottom = !isStep6 && targetRect.top < screenSize.height / 2;

    return Positioned(
      top: isStep6
          ? (screenSize.height / 2 - 170).clamp(topPadding + 65, screenSize.height - 350)
          : (placeOnBottom ? targetRect.bottom + 20 : null),
      bottom: (!isStep6 && !placeOnBottom) ? (screenSize.height - targetRect.top) + 20 : null,
      left: 18,
      right: 18,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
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
            // Tiêu đề & Badge đếm bước
            Row(
              children: [
                Expanded(
                  child: Text(
                    step.title,
                    style: GoogleFonts.inter(
                      fontSize: 17.5,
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
                    '${step.stepIndex}/6',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: _textDark,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              step.description,
              style: GoogleFonts.inter(
                fontSize: 14.5,
                height: 1.45,
                fontWeight: FontWeight.w500,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(Icons.touch_app_rounded, color: _amberDark, size: 20),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    step.targetHint,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: _amberDark,
                    ),
                  ),
                ),
              ],
            ),
            if (step.stepIndex == 6) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: Semantics(
                  button: true,
                  label: 'Đã hiểu & Bắt đầu Đăng nhập',
                  hint: 'Chạm một lần để hoàn thành hướng dẫn và tiến vào màn hình đăng nhập',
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
                      'Đã hiểu & Bắt đầu Đăng nhập',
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

  /// Khung Giao diện thực tế ALS được mô phỏng mượt mà chuẩn 100% với HomePage
  Widget _buildSimulatedAppView() {
    final topPadding = MediaQuery.of(context).padding.top;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Column(
      children: [
        // Header Vàng Đồng thương hiệu với tiêu đề "Trang chủ"
        Container(
          padding: EdgeInsets.fromLTRB(16, topPadding + 8, 16, 12),
          color: _primaryInk,
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Trang chủ',
                    style: GoogleFonts.inter(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: _textDark,
                    ),
                  ),
                  const CircleAvatar(
                    backgroundColor: Colors.white,
                    child: Icon(Icons.person_rounded, color: _textDark),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Thanh tìm kiếm giả lập
              Container(
                height: 50,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1A000000),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(Icons.search_rounded, color: Colors.grey),
                    const SizedBox(width: 10),
                    Text(
                      'Tìm kiếm bài học, tác giả...',
                      style: GoogleFonts.inter(color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Danh sách Thẻ bài học phù hợp chuẩn nhu cầu học tập của người khiếm thị
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Bài học gợi ý hôm nay',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: _textDark,
                ),
              ),
              const SizedBox(height: 12),
              _buildSimulatedLessonCard(
                'Bài 1: Kỹ năng Sử dụng Trợ lý Giọng nói trong Đời sống Hàng ngày',
                'Tác giả: Trung tâm Khiếm thị ALS • 15 phút',
              ),
              const SizedBox(height: 12),
              _buildSimulatedLessonCard(
                'Bài 2: Bí quyết Đọc sách nói & Học ngoại ngữ qua Âm thanh',
                'Tác giả: Thư viện Âm thanh • 20 phút',
              ),
              const SizedBox(height: 12),
              _buildSimulatedLessonCard(
                'Bài 3: Hướng dẫn Định vị & Sử dụng Công nghệ Trợ năng Di động',
                'Tác giả: Chuyên gia Trợ năng • 18 phút',
              ),
            ],
          ),
        ),

        // Thanh điều hướng đáy giả lập với Nút Mic Nổi Docked Notch chuẩn HomePage (Có SafeArea padding bottom)
        Container(
          color: Colors.white,
          padding: EdgeInsets.only(bottom: bottomPadding),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Container(
                height: 60,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x1A000000),
                      blurRadius: 10,
                      offset: Offset(0, -2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildSimulatedNavItem(Icons.home_rounded, 'Trang chủ', true),
                          _buildSimulatedNavItem(
                            Icons.favorite_rounded,
                            'Yêu thích',
                            false,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 76), // Notch gap cho Mic giữa
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildSimulatedNavItem(
                            Icons.radio_rounded,
                            'Kênh follow',
                            false,
                          ),
                          _buildSimulatedNavItem(
                            Icons.settings_rounded,
                            'Cài đặt',
                            false,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Nút Mic AI Nổi phía trên Thanh điều hướng đáy
              Positioned(
                top: -24,
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: const BoxDecoration(
                    color: _primaryInk,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x33000000),
                        blurRadius: 8,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.mic_rounded, color: _textDark, size: 30),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSimulatedLessonCard(String title, String subtitle) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.amber.shade100,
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
                  style: GoogleFonts.inter(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: _textDark,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSimulatedNavItem(IconData icon, String label, bool isActive) {
    final color = isActive ? _amberDark : Colors.grey.shade600;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 2),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
            color: color,
          ),
        ),
      ],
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
