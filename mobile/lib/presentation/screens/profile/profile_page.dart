import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../config/routes/app_routes.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/utils/app_navigator.dart';
import '../../widgets/accessible_action_button.dart';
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
    final textTheme = Theme.of(context).textTheme;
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
          final appBarHeight = (viewport.maxHeight * 0.17).clamp(96.0, 130.0);
          final sectionSpacing = (contentWidth * 0.03).clamp(10.0, 18.0);
          final logoutButtonSize = (contentWidth * 0.2).clamp(72.0, 92.0);

          return Scaffold(
            key: scaffoldKey,
            backgroundColor: const Color(0xFFF9F9F9),
            appBar: PreferredSize(
              preferredSize: Size.fromHeight(appBarHeight),
              child: AppBar(
                backgroundColor: _primaryBlue,
                automaticallyImplyLeading: false,
                toolbarHeight: appBarHeight,
                titleSpacing: 0,
                title: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 12, 10),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Semantics(
                            button: true,
                            label: 'Quay lại',
                            child: IconButton(
                              onPressed: () {
                                AppNavigator.goBack(context);
                              },
                              icon: const Icon(
                                Icons.arrow_back_rounded,
                                color: Colors.white,
                                size: 30,
                              ),
                              tooltip: 'Quay lại',
                            ),
                          ),
                          Text(
                            'Quay lại',
                            style: textTheme.titleMedium?.copyWith(
                              fontFamily: GoogleFonts.interTight().fontFamily,
                              color: Colors.white,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Align(
                        alignment: Alignment.center,
                        child: Semantics(
                          header: true,
                          namesRoute: true,
                          label: 'Trang thông tin cá nhân',
                          child: ExcludeSemantics(
                            child: Text(
                              'Trang thông tin cá nhân',
                              textAlign: TextAlign.center,
                              style: textTheme.headlineSmall?.copyWith(
                                fontFamily: GoogleFonts.roboto().fontFamily,
                                color: Colors.white,
                                fontSize: (contentWidth * 0.055)
                                    .clamp(22.0, 30.0)
                                    .toDouble(),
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
                        _ProfileInfoTile(
                          title: 'Thông tin cá nhân',
                          subtitle: 'Họ và tên: $displayName',
                          semanticsLabel:
                              'Thông tin cá nhân. Họ và tên: $displayName',
                        ),
                        SizedBox(height: sectionSpacing),
                        _ProfileInfoTile(
                          title: 'Địa chỉ email',
                          subtitle: 'Email: $email',
                          semanticsLabel: 'Địa chỉ email. Email: $email',
                        ),
                        SizedBox(height: sectionSpacing * 1.6),
                        Center(
                          child: Semantics(
                            header: true,
                            label: 'Đăng xuất',
                            child: ExcludeSemantics(
                              child: Text(
                                'Đăng xuất',
                                style: textTheme.titleLarge?.copyWith(
                                  fontFamily: GoogleFonts.roboto().fontFamily,
                                  fontSize: (contentWidth * 0.068)
                                      .clamp(24.0, 32.0)
                                      .toDouble(),
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: sectionSpacing),
                        Center(
                          child: AccessibleActionButton(
                            icon: Icons.logout,
                            semanticLabel: 'Đăng xuất',
                            buttonSize: logoutButtonSize,
                            borderRadius: 12,
                            onPressed: _isSigningOut ? null : _handleSignOut,
                          ),
                        ),
                        if (_isSigningOut) ...[
                          const SizedBox(height: 14),
                          const Center(child: CircularProgressIndicator()),
                        ],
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
  });

  final String title;
  final String subtitle;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: Colors.transparent,
      child: Semantics(
        container: true,
        readOnly: true,
        label: semanticsLabel,
        child: ListTile(
          title: Text(
            title,
            style: textTheme.titleLarge?.copyWith(
              fontFamily: GoogleFonts.interTight().fontFamily,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: textTheme.labelMedium?.copyWith(
              fontFamily: GoogleFonts.inter().fontFamily,
            ),
          ),
          tileColor: colorScheme.surface,
          contentPadding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 0),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
  }
}
