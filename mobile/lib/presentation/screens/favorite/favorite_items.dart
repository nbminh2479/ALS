import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../config/routes/app_routes.dart';
import '../../../core/utils/app_navigator.dart';
import '../../widgets/accessible_action_button.dart';

class FavorieItemsWidget extends StatefulWidget {
  const FavorieItemsWidget({super.key});

  static String routeName = 'FavorieItems';
  static String routePath = AppRoutes.favorites;

  @override
  State<FavorieItemsWidget> createState() => _FavorieItemsWidgetState();
}

class _FavorieItemsWidgetState extends State<FavorieItemsWidget> {
  late final TextEditingController _searchFieldTextController;
  late final FocusNode _searchFieldFocusNode;
  String _sortValue = 'Mới nhất';

  final scaffoldKey = GlobalKey<ScaffoldState>();

  static const Color _primaryBlue = Color(0xFF392ACA);
  static const Color _dangerRed = Color(0xFFDF1519);

  static const List<String> _sortOptions = ['Mới nhất', 'Cũ nhất'];

  @override
  void initState() {
    super.initState();
    _searchFieldTextController = TextEditingController();
    _searchFieldFocusNode = FocusNode();
  }

  @override
  void dispose() {
    _searchFieldTextController.dispose();
    _searchFieldFocusNode.dispose();
    super.dispose();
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
        backgroundColor: const Color(0xFFF3F1FA),
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: AppBar(
            backgroundColor: _primaryBlue,
            automaticallyImplyLeading: false,
            centerTitle: true,
            title: Semantics(
              header: true,
              namesRoute: true,
              label: 'Danh sách yêu thích',
              child: ExcludeSemantics(
                child: Text(
                  'Danh sách yêu thích',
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
              final contentWidth = constraints.maxWidth
                  .clamp(320.0, 720.0)
                  .toDouble();
              final searchBarHeight = (contentWidth * 0.16)
                  .clamp(54.0, 68.0)
                  .toDouble();
              final searchFieldWidth = (contentWidth - 140)
                  .clamp(170.0, 520.0)
                  .toDouble();
              final actionButtonSize = (contentWidth * 0.12)
                  .clamp(42.0, 52.0)
                  .toDouble();
              final sectionSpacing = (contentWidth * 0.03)
                  .clamp(10.0, 18.0)
                  .toDouble();

              return Semantics(
                container: true,
                explicitChildNodes: true,
                label: 'Màn hình danh sách yêu thích',
                child: Center(
                  child: SizedBox(
                    width: contentWidth,
                    child: Column(
                      children: [
                        Container(
                          height: searchBarHeight,
                          color: colorScheme.surface,
                          child: Row(
                            children: [
                              AccessibleActionButton(
                                icon: Icons.arrow_back,
                                semanticLabel: 'Quay lại',
                                buttonSize: actionButtonSize,
                                fillColor: _primaryBlue,
                                borderRadius: 8,
                                onPressed: () {
                                  AppNavigator.goBack(context);
                                },
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Semantics(
                                  textField: true,
                                  label: 'Ô tìm kiếm',
                                  hint: 'Nhập nội dung cần tìm',
                                  child: SizedBox(
                                    width: searchFieldWidth,
                                    child: TextFormField(
                                      controller: _searchFieldTextController,
                                      focusNode: _searchFieldFocusNode,
                                      autofocus: false,
                                      obscureText: false,
                                      decoration: InputDecoration(
                                        isDense: true,
                                        hintText: 'Nhập nội dung cần tìm',
                                        hintStyle: textTheme.labelMedium
                                            ?.copyWith(
                                              fontFamily: GoogleFonts.inter()
                                                  .fontFamily,
                                              fontSize: 18,
                                            ),
                                        enabledBorder: OutlineInputBorder(
                                          borderSide: const BorderSide(
                                            color: _primaryBlue,
                                            width: 1,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderSide: const BorderSide(
                                            color: Colors.transparent,
                                            width: 1,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        errorBorder: OutlineInputBorder(
                                          borderSide: BorderSide(
                                            color: colorScheme.error,
                                            width: 1,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        focusedErrorBorder: OutlineInputBorder(
                                          borderSide: BorderSide(
                                            color: colorScheme.error,
                                            width: 1,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        filled: true,
                                        fillColor: colorScheme.surface,
                                      ),
                                      style: textTheme.bodyMedium?.copyWith(
                                        fontFamily:
                                            GoogleFonts.roboto().fontFamily,
                                      ),
                                      cursorColor: colorScheme.onSurface,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              AccessibleActionButton(
                                icon: Icons.mic,
                                semanticLabel: 'Tìm kiếm bằng giọng nói',
                                buttonSize: actionButtonSize,
                                fillColor: _primaryBlue,
                                borderRadius: 8,
                                onPressed: () {},
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: sectionSpacing),
                        Expanded(
                          child: Container(
                            color: colorScheme.surface,
                            child: ListView(
                              padding: EdgeInsets.all(sectionSpacing),
                              children: [
                                Semantics(
                                  label: 'Bộ lọc danh sách yêu thích',
                                  child: SizedBox(
                                    width: 220,
                                    child: DropdownButtonFormField<String>(
                                      value: _sortValue,
                                      decoration: InputDecoration(
                                        hintText: 'Bộ lọc',
                                        enabledBorder: OutlineInputBorder(
                                          borderSide: const BorderSide(
                                            color: _primaryBlue,
                                            width: 1,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        contentPadding:
                                            const EdgeInsetsDirectional.fromSTEB(
                                              12,
                                              10,
                                              12,
                                              10,
                                            ),
                                      ),
                                      icon: Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        color: colorScheme.onSurface,
                                      ),
                                      items: _sortOptions
                                          .map(
                                            (option) =>
                                                DropdownMenuItem<String>(
                                                  value: option,
                                                  child: Text(option),
                                                ),
                                          )
                                          .toList(),
                                      onChanged: (value) {
                                        if (value == null) return;
                                        setState(() {
                                          _sortValue = value;
                                        });
                                      },
                                    ),
                                  ),
                                ),
                                SizedBox(height: sectionSpacing),
                                Container(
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
                                        button: true,
                                        label: 'Bài học yêu thích: Bài mẫu 1. Kênh: Kênh VTV. Nhấn hai lần để nghe bài học này.',
                                        child: InkWell(
                                          onTap: () {
                                            // Chơi audio bài mẫu
                                          },
                                          borderRadius: BorderRadius.circular(12),
                                          child: Padding(
                                            padding: const EdgeInsets.all(16),
                                            child: Row(
                                              children: [
                                                // Nội dung
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        'Bài mẫu 1',
                                                        style: GoogleFonts.roboto(
                                                          fontSize: 16,
                                                          fontWeight: FontWeight.w700,
                                                          color: const Color(0xFF1E1E2C),
                                                        ),
                                                      ),
                                                      const SizedBox(height: 6),
                                                      Row(
                                                        children: [
                                                          const Icon(
                                                            Icons.record_voice_over_rounded,
                                                            size: 14,
                                                            color: Color(0xFFD81B60),
                                                          ),
                                                          const SizedBox(width: 4),
                                                          Text(
                                                            'Kênh VTV',
                                                            style: GoogleFonts.inter(
                                                              fontSize: 13,
                                                              fontWeight: FontWeight.w600,
                                                              color: const Color(0xFFD81B60),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(width: 12),

                                                // Icon Play màu rose bên phải
                                                Container(
                                                  width: 42,
                                                  height: 42,
                                                  decoration: const BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    color: Color(0xFFD81B60),
                                                  ),
                                                  child: const Icon(
                                                    Icons.play_arrow_rounded,
                                                    size: 24,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: sectionSpacing),
                        AccessibleActionButton(
                          icon: Icons.exit_to_app,
                          semanticLabel: 'Thoát ứng dụng',
                          buttonSize: actionButtonSize + 4,
                          fillColor: _dangerRed,
                          borderRadius: 8,
                          onPressed: () {
                            AppNavigator.exitApp();
                          },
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
}
