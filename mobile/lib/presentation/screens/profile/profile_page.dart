import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../config/routes/app_routes.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/utils/app_navigator.dart';
import 'profile_page_model.dart';
export 'profile_page_model.dart';

class ProfilePageWidget extends StatefulWidget {
  const ProfilePageWidget({super.key});

  static String routeName = 'ProfilePage';
  static String routePath = AppRoutes.profile;

  @override
  State<ProfilePageWidget> createState() => _ProfilePageWidgetState();
}

class _ProfilePageWidgetState extends State<ProfilePageWidget> {
  late ProfilePageModel _model;

  final scaffoldKey = GlobalKey<ScaffoldState>();
  bool _isSigningOut = false;

  static const Color _primaryBlue = Color(0xFF392ACA);
  static const Color _dangerRed = Color(0xFFDF1519);

  @override
  void initState() {
    super.initState();
    _model = ProfilePageModel()..initState(context);
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = SupabaseService.currentUser;
    final displayName = _resolveDisplayName(user);
    final email = _resolveEmail(user);

    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
        FocusManager.instance.primaryFocus?.unfocus();
      },
      child: LayoutBuilder(
        builder: (context, viewport) {
          final contentWidth = viewport.maxWidth.clamp(320.0, 720.0).toDouble();
          final sectionSpacing = (contentWidth * 0.03).clamp(10.0, 18.0);

          return Scaffold(
            key: scaffoldKey,
            backgroundColor: const Color(0xFFF3F1FA),
            appBar: null,
            body: SafeArea(
              top: true,
              child: Semantics(
                container: true,
                explicitChildNodes: true,
                label: 'Màn hình thông tin cá nhân',
                child: Center(
                  child: SizedBox(
                    width: contentWidth,
                    child: ListView(
                      padding: EdgeInsets.all(sectionSpacing),
                      children: [
                        // Inline Header Bar (Spotify/YouTube style)
                        Semantics(
                          header: true,
                          label: 'Thông tin cá nhân',
                          child: Container(
                            margin: EdgeInsets.only(bottom: sectionSpacing * 1.5),
                            child: Row(
                              children: [
                                Semantics(
                                  button: true,
                                  label: 'Quay lại',
                                  child: InkWell(
                                    onTap: () => AppNavigator.goBack(context),
                                    borderRadius: BorderRadius.circular(50),
                                    child: const Padding(
                                      padding: EdgeInsets.all(8),
                                      child: Icon(
                                        Icons.arrow_back_ios_new_rounded,
                                        color: Color(0xFF1E1E2C),
                                        size: 22,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Thông tin cá nhân',
                                  style: GoogleFonts.roboto(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    color: const Color(0xFF1E1E2C),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Avatar + Tên người dùng
                        Center(
                          child: Semantics(
                            label: 'Ảnh đại diện: $displayName',
                            child: Column(
                              children: [
                                Container(
                                  width: 80,
                                  height: 80,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Color(0xFF6C5CE7),
                                        Color(0xFF392ACA),
                                      ],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF392ACA).withValues(alpha: 0.25),
                                        blurRadius: 16,
                                        offset: const Offset(0, 6),
                                      ),
                                    ],
                                  ),
                                  child: Center(
                                    child: Text(
                                      _getInitials(displayName),
                                      style: GoogleFonts.inter(
                                        fontSize: 28,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  displayName,
                                  style: GoogleFonts.roboto(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF1E1E2C),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  email,
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    color: const Color(0xFF8E8E9E),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 28),

                        _ProfileInfoTile(
                          title: 'Họ và tên',
                          subtitle: displayName,
                          semanticsLabel: 'Họ và tên của bạn: $displayName',
                          accentColor: _primaryBlue,
                        ),
                        SizedBox(height: sectionSpacing),
                        _ProfileInfoTile(
                          title: 'Địa chỉ email đăng nhập',
                          subtitle: email,
                          semanticsLabel: 'Địa chỉ email đăng nhập: $email',
                          accentColor: const Color(0xFF00796B),
                        ),
                        const SizedBox(height: 32),
                        
                        // Nút Đăng xuất tối giản
                        Semantics(
                          button: true,
                          label: 'Đăng xuất tài khoản của bạn',
                          child: Material(
                            color: const Color(0xFFFFECEC),
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              onTap: _isSigningOut ? null : _handleSignOut,
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.logout_rounded,
                                      color: Color(0xFFFF4B4B),
                                      size: 22,
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      'Đăng xuất tài khoản',
                                      style: GoogleFonts.inter(
                                        color: const Color(0xFFFF4B4B),
                                        fontWeight: FontWeight.w700,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        
                        if (_isSigningOut) ...[
                          const SizedBox(height: 14),
                          const Center(child: CircularProgressIndicator(color: _dangerRed)),
                        ],
                        
                        const SizedBox(height: 12),
                        
                        // Nút Quay lại tối giản
                        Semantics(
                          button: true,
                          label: 'Quay lại trang chính',
                          child: Material(
                            color: const Color(0xFFF0EDFF),
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              onTap: () {
                                AppNavigator.goBack(context);
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.arrow_back_rounded,
                                      color: _primaryBlue,
                                      size: 22,
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      'Quay lại trang chủ',
                                      style: GoogleFonts.inter(
                                        color: _primaryBlue,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 16,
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
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  String _resolveDisplayName(User? user) {
    final metadataName =
        user?.userMetadata?['full_name'] ??
        user?.userMetadata?['name'] ??
        user?.userMetadata?['display_name'];
    final resolved = metadataName?.toString().trim();
    if (resolved != null && resolved.isNotEmpty) {
      return resolved;
    }
    return 'Chưa cập nhật';
  }

  String _getInitials(String name) {
    if (name.isEmpty || name == 'Chưa cập nhật') return '?';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return parts.first[0].toUpperCase();
  }

  String _resolveEmail(User? user) {
    final value = user?.email?.trim();
    if (value != null && value.isNotEmpty) {
      return value;
    }
    return 'Chưa cập nhật';
  }

  Future<void> _handleSignOut() async {
    setState(() => _isSigningOut = true);
    try {
      await SupabaseService.signOut();
      if (!mounted) return;

      AppNavigator.resetToNamed<void>(context, AppRoutes.login);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Đăng xuất thất bại: $error')));
    } finally {
      if (mounted) {
        setState(() => _isSigningOut = false);
      }
    }
  }
}

class _ProfileInfoTile extends StatelessWidget {
  const _ProfileInfoTile({
    required this.title,
    required this.subtitle,
    required this.semanticsLabel,
    this.accentColor,
  });

  final String title;
  final String subtitle;
  final String semanticsLabel;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFEAEAEA),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Material(
          color: Colors.transparent,
          child: Semantics(
            container: true,
            readOnly: true,
            label: semanticsLabel,
            child: Container(
              decoration: BoxDecoration(
                border: accentColor != null
                    ? Border(
                        left: BorderSide(
                          color: accentColor!,
                          width: 4,
                        ),
                      )
                    : null,
              ),
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.roboto(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: accentColor ?? const Color(0xFF8E8E9E),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1E1E2C),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
