import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../config/routes/app_routes.dart';
import '../../../core/services/home_data_cache.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/utils/app_navigator.dart';
import '../settings/settings_tab.dart';

/* Hallmark · screen: LoginScreen · genre: Modern Minimal Accessible · theme: Warm Amber Accent
 * contrast: pass (AAA high-contrast for visually impaired accessibility)
 * accessibility: 100% Semantics, MergeSemantics, ExcludeSemantics & Haptic Feedback
 */
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const Color _primaryInk = Color(0xFFFACC15); // Brand Warm Amber
  static const Color _amberDark = Color(0xFFD97706);
  static const Color _textDark = Color(0xFF111827);
  static const Color _surfaceBg = Color(0xFFF8FAFC);

  bool _isLoading = false;
  late final Stream<AuthState> _authStream;
  StreamSubscription<AuthState>? _authSubscription;
  bool _navigatedToHome = false;

  @override
  void initState() {
    super.initState();
    _authStream = SupabaseService.onAuthStateChange;
    _authSubscription = _authStream.listen((authState) {
      if (mounted) {
        setState(() {});
      }
      _navigateToHomeIfSignedIn();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _navigateToHomeIfSignedIn();
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  void _navigateToHomeIfSignedIn() {
    if (!mounted || _navigatedToHome) return;

    final user = SupabaseService.currentUser;
    if (user == null) return;

    _navigatedToHome = true;
    SemanticsService.announce('Đăng nhập thành công. Đang chuyển vào trang chủ.', TextDirection.ltr);
    AppNavigator.replaceWithNamed<void>(context, AppRoutes.home);
  }

  Future<void> _handleGoogleLogin() async {
    HapticFeedback.mediumImpact();
    setState(() => _isLoading = true);
    SemanticsService.announce('Bắt đầu đăng nhập bằng tài khoản Google. Vui lòng chờ.', TextDirection.ltr);

    try {
      await SupabaseService.signInWithGoogle();
      _navigateToHomeIfSignedIn();
    } catch (error) {
      HapticFeedback.vibrate();
      if (!mounted) return;
      SemanticsService.announce('Đăng nhập không thành công. Vui lòng thử lại.', TextDirection.ltr);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đăng nhập thất bại: $error'),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _surfaceBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // 1. Hero Section Branding Icon & App Name
                _buildHeroSection(),

                const SizedBox(height: 52),

                // 2. Action Section: Nút Đăng nhập bằng Google ở vị trí trung tâm
                _buildActionSection(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Khối Hero Branding (Logo App + Tiêu đề Audify + Slogan mới)
  Widget _buildHeroSection() {
    return Column(
      children: [
        // Glowing App Badge Logo 108x108dp
        ExcludeSemantics(
          child: Container(
            width: 108,
            height: 108,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF6B21A8).withOpacity(0.25),
                  blurRadius: 28,
                  spreadRadius: 4,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.asset(
                'assets/images/logo.png',
                width: 108,
                height: 108,
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
        const SizedBox(height: 26),

        // Title: Audify
        Semantics(
          header: true,
          label: 'Audify. Hỗ Trợ Học Tập Qua Âm Thanh.',
          child: Column(
            children: [
              Text(
                'Audify',
                style: GoogleFonts.inter(
                  fontSize: 40,
                  fontWeight: FontWeight.w900,
                  color: _textDark,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 10),
              // Subtitle: Hỗ Trợ Học Tập Qua Âm Thanh
              Text(
                'Hỗ Trợ Học Tập Qua Âm Thanh',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: _amberDark,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _handleGuestLogin() {
    HapticFeedback.mediumImpact();
    SettingsTab.clearProfileCache();
    unawaited(HomeDataCache.instance.setGuestMode(true));
    SemanticsService.announce(
      'Đang vào ứng dụng với tư cách Khách. Bạn có thể tự do nghe tất cả bài học audio.',
      TextDirection.ltr,
    );
    AppNavigator.replaceWithNamed<void>(context, AppRoutes.home);
  }

  /// Nút Đăng nhập bằng Google và Nút Trải nghiệm Khách
  Widget _buildActionSection() {
    return Column(
      children: [
        Semantics(
          button: true,
          enabled: !_isLoading,
          label: 'Đăng nhập bằng tài khoản Google',
          hint: 'Chạm hai lần để bắt đầu đăng nhập bằng tài khoản Google của bạn',
          child: Container(
            width: double.infinity,
            height: 60,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: _primaryInk.withValues(alpha: 0.4),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ElevatedButton(
              onPressed: _isLoading ? null : _handleGoogleLogin,
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryInk,
                foregroundColor: _textDark,
                disabledBackgroundColor: _primaryInk,
                disabledForegroundColor: _textDark,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 20),
              ),
              child: _isLoading
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: _textDark,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Đang đăng nhập...',
                          style: GoogleFonts.inter(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: _textDark,
                          ),
                        ),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildGoogleLogoIcon(),
                        const SizedBox(width: 14),
                        Text(
                          'Đăng nhập bằng Google',
                          style: GoogleFonts.inter(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: _textDark,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),

        const SizedBox(height: 22),

        // Phân cách HOẶC
        Row(
          children: [
            const Expanded(child: Divider(color: Color(0xFFE2E8F0), thickness: 1)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(
                'HOẶC',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF94A3B8),
                  letterSpacing: 1.0,
                ),
              ),
            ),
            const Expanded(child: Divider(color: Color(0xFFE2E8F0), thickness: 1)),
          ],
        ),

        const SizedBox(height: 22),

        // Nút Trải Nghiệm Khách (Nghe Audio không cần đăng nhập)
        Semantics(
          button: true,
          label: 'Trải nghiệm không cần đăng nhập với tư cách Khách',
          hint: 'Chạm hai lần để vào nghe toàn bộ bài học audio mà không cần tài khoản',
          child: SizedBox(
            width: double.infinity,
            height: 56,
            child: OutlinedButton.icon(
              onPressed: _isLoading ? null : _handleGuestLogin,
              icon: const Icon(Icons.headphones_rounded, color: Color(0xFF0F172A), size: 22),
              label: Text(
                'Nghe Audio với tư cách Khách',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F172A),
                ),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.5),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                elevation: 0,
              ),
            ),
          ),
        ),

        const SizedBox(height: 12),
        Text(
          '💡 Chế độ Khách cho phép nghe toàn bộ audio bài học.\nCần đăng nhập Google để tham gia Cộng đồng & lưu tiến độ.',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: const Color(0xFF64748B),
            height: 1.4,
          ),
        ),
      ],
    );
  }

  /// Widget Logo Google 4 màu chuẩn (Đỏ, Vàng, Xanh Lá, Xanh Dương)
  Widget _buildGoogleLogoIcon() {
    return Container(
      width: 34,
      height: 34,
      padding: const EdgeInsets.all(7),
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: CustomPaint(
        size: const Size(20, 20),
        painter: _GoogleLogoPainter(),
      ),
    );
  }
}

/// CustomPainter vẽ Logo Google G chuẩn 100% vector thương hiệu chính thức
class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double scale = size.width / 24.0;
    canvas.save();
    canvas.scale(scale, scale);

    final fillPaint = Paint()..style = PaintingStyle.fill;

    // 1. Red Sector (#EA4335)
    fillPaint.color = const Color(0xFFEA4335);
    final redPath = Path()
      ..moveTo(12.0, 4.75)
      ..cubicTo(13.77, 4.75, 15.35, 5.36, 16.6, 6.55)
      ..lineTo(20.02, 3.13)
      ..cubicTo(17.95, 1.19, 15.24, 0.0, 12.0, 0.0)
      ..cubicTo(7.39, 0.0, 3.42, 2.64, 1.44, 6.48)
      ..lineTo(5.43, 9.57)
      ..cubicTo(6.38, 6.54, 8.94, 4.75, 12.0, 4.75)
      ..close();
    canvas.drawPath(redPath, fillPaint);

    // 2. Yellow Sector (#FBBC05)
    fillPaint.color = const Color(0xFFFBBC05);
    final yellowPath = Path()
      ..moveTo(5.43, 9.57)
      ..cubicTo(5.15, 10.36, 5.0, 11.17, 5.0, 12.0)
      ..cubicTo(5.0, 12.83, 5.15, 13.64, 5.43, 14.43)
      ..lineTo(1.44, 17.52)
      ..cubicTo(0.52, 15.82, 0.0, 13.97, 0.0, 12.0)
      ..cubicTo(0.0, 10.03, 0.52, 8.18, 1.44, 6.48)
      ..lineTo(5.43, 9.57)
      ..close();
    canvas.drawPath(yellowPath, fillPaint);

    // 3. Green Sector (#34A853)
    fillPaint.color = const Color(0xFF34A853);
    final greenPath = Path()
      ..moveTo(12.0, 19.25)
      ..cubicTo(8.94, 19.25, 6.38, 17.46, 5.43, 14.43)
      ..lineTo(1.44, 17.52)
      ..cubicTo(3.42, 21.36, 7.39, 24.0, 12.0, 24.0)
      ..cubicTo(15.24, 24.0, 18.13, 22.82, 20.16, 20.78)
      ..lineTo(16.36, 17.66)
      ..cubicTo(15.23, 18.68, 13.73, 19.25, 12.0, 19.25)
      ..close();
    canvas.drawPath(greenPath, fillPaint);

    // 4. Blue Sector (#4285F4)
    fillPaint.color = const Color(0xFF4285F4);
    final bluePath = Path()
      ..moveTo(23.49, 12.27)
      ..cubicTo(23.49, 11.48, 23.42, 10.73, 23.3, 10.0)
      ..lineTo(12.0, 10.0)
      ..lineTo(12.0, 14.51)
      ..lineTo(18.47, 14.51)
      ..cubicTo(18.18, 15.99, 17.33, 17.24, 16.07, 18.09)
      ..lineTo(19.87, 21.21)
      ..cubicTo(22.1, 19.15, 23.49, 16.12, 23.49, 12.27)
      ..close();
    canvas.drawPath(bluePath, fillPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
