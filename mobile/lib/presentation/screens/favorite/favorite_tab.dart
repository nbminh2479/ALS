import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../config/routes/app_routes.dart';
import '../../../core/utils/app_navigator.dart';
import '../../widgets/accessible_action_button.dart';

class FavoriteTab extends StatelessWidget {
  const FavoriteTab({super.key});

  static const Color _primaryBlue = Color(0xFF392ACA);

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidth = constraints.maxWidth
            .clamp(320.0, 720.0)
            .toDouble();
        final actionButtonSize = (contentWidth * 0.12)
            .clamp(40.0, 52.0)
            .toDouble();
        final sectionSpacing = (contentWidth * 0.03)
            .clamp(10.0, 18.0)
            .toDouble();

        return Semantics(
          container: true,
          explicitChildNodes: true,
          label: 'Trang danh sách playlist yêu thích',
          child: ListView(
            padding: EdgeInsets.symmetric(
              horizontal: sectionSpacing,
              vertical: sectionSpacing,
            ),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: AccessibleActionButton(
                  icon: Icons.add,
                  semanticLabel: 'Thêm playlist yêu thích',
                  buttonSize: actionButtonSize,
                  fillColor: _primaryBlue,
                  borderRadius: 8,
                  onPressed: () {},
                ),
              ),
              SizedBox(height: sectionSpacing),
              Semantics(
                header: true,
                label: 'Danh sách playlist yêu thích',
                child: ExcludeSemantics(
                  child: Text(
                    'Danh sách playlist yêu thích:',
                    style: textTheme.titleMedium?.copyWith(
                      fontFamily: GoogleFonts.roboto().fontFamily,
                      fontSize: 20,
                    ),
                  ),
                ),
              ),
              SizedBox(height: sectionSpacing),
              Material(
                color: Colors.transparent,
                child: Semantics(
                  container: true,
                  readOnly: true,
                  label: 'Playlist yêu thích',
                  hint: 'Mở danh sách chi tiết',
                  child: ListTile(
                    onTap: () {
                      AppNavigator.goToNextPageNamed<void>(
                        context,
                        AppRoutes.favorites,
                      );
                    },
                    title: Text(
                      'Yêu thích',
                      style: textTheme.titleLarge?.copyWith(
                        fontFamily: GoogleFonts.interTight().fontFamily,
                      ),
                    ),
                    trailing: ExcludeSemantics(
                      child: Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: _primaryBlue,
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
              ),
            ],
          ),
        );
      },
    );
  }
}
