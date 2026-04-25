import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../widgets/accessible_action_button.dart';

class HomeTab extends StatelessWidget {
  const HomeTab({
    super.key,
    required this.searchFieldController,
    required this.searchFieldFocusNode,
    this.searchFieldValidator,
    required this.searchBarHeight,
    required this.searchFieldWidth,
    required this.actionButtonSize,
    required this.sectionSpacing,
  });

  final TextEditingController? searchFieldController;
  final FocusNode? searchFieldFocusNode;
  final String? Function(BuildContext, String?)? searchFieldValidator;
  final double searchBarHeight;
  final double searchFieldWidth;
  final double actionButtonSize;
  final double sectionSpacing;

  static const Color _primaryBlue = Color(0xFF392ACA);

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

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
                      controller: searchFieldController,
                      focusNode: searchFieldFocusNode,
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
                      validator: (value) =>
                          searchFieldValidator?.call(context, value),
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
                      title:
                          Text(item['title']!, style: textTheme.titleLarge),
                      subtitle: Text(
                        item['subtitle']!,
                        style: textTheme.labelMedium,
                      ),
                      trailing: ExcludeSemantics(
                        child: Icon(
                          Icons.arrow_forward_ios_rounded,
                          color:
                              colorScheme.onSurface.withValues(alpha: 0.7),
                          size: 24,
                        ),
                      ),
                      tileColor: colorScheme.surface,
                      contentPadding:
                          const EdgeInsetsDirectional.fromSTEB(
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
}
