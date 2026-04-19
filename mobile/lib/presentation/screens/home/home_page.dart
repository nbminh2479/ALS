import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../config/routes/app_routes.dart';
import '../../../core/utils/app_navigator.dart';
import '../../widgets/accessible_action_button.dart';

import 'home_page_model.dart';
export 'home_page_model.dart';

class HomePageWidget extends StatefulWidget {
  const HomePageWidget({super.key});

  static String routeName = 'HomePage';
  static String routePath = AppRoutes.home;

  @override
  State<HomePageWidget> createState() => _HomePageWidgetState();
}

class _HomePageWidgetState extends State<HomePageWidget> {
  late HomePageModel _model;

  final scaffoldKey = GlobalKey<ScaffoldState>();

  static const Color _primaryBlue = Color(0xFF392ACA);
  static const Color _dangerRed = Color(0xFFDF1519);

  @override
  void initState() {
    super.initState();
    _model = HomePageModel()..initState(context);

    _model.searchFieldTextController ??= TextEditingController();
    _model.searchFieldFocusNode ??= FocusNode();
  }

  @override
  void dispose() {
    _model.dispose();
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
        backgroundColor: const Color(0xFFF9F9F9),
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
              final double screenHeight = constraints.maxHeight;
              final double contentWidth = screenWidth
                  .clamp(320, 720)
                  .toDouble();
              final double topButtonSize = (contentWidth / 5.2)
                  .clamp(56, 75)
                  .toDouble();
              final double topButtonPadding = (contentWidth / 40)
                  .clamp(6, 10)
                  .toDouble();
              final double topBarHeight =
                  (topButtonSize + (topButtonPadding * 2))
                      .clamp(84, 110)
                      .toDouble();
              final double searchBarHeight = (topBarHeight * 0.64)
                  .clamp(54, 70)
                  .toDouble();
              final double searchFieldWidth = (contentWidth - 92)
                  .clamp(180, 560)
                  .toDouble();
              final double floatingButtonSize = (contentWidth / 10)
                  .clamp(38, 44)
                  .toDouble();
              final double listWidth = (contentWidth * 0.91)
                  .clamp(280, 680)
                  .toDouble();
              final double listHeight = (screenHeight * 0.62)
                  .clamp(280, 560)
                  .toDouble();

              return Semantics(
                container: true,
                explicitChildNodes: true,
                label: 'Màn hình trang chủ',
                child: Center(
                  child: SizedBox(
                    width: contentWidth,
                    child: Stack(
                      children: [
                        Stack(
                          children: [
                            Align(
                              alignment: const AlignmentDirectional(0, 0),
                              child: Stack(
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.max,
                                    children: [
                                      Container(
                                        width: contentWidth,
                                        height: topBarHeight,
                                        color: colorScheme.surface,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.max,
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Padding(
                                              padding: EdgeInsets.all(
                                                topButtonPadding,
                                              ),
                                              child: AccessibleActionButton(
                                                icon: Icons.house,
                                                onPressed: _noop,
                                                buttonSize: topButtonSize,
                                                semanticLabel: 'Trang chủ',
                                                borderWidth:
                                                    (topButtonSize / 15)
                                                        .clamp(2, 5)
                                                        .toDouble(),
                                              ),
                                            ),
                                            Padding(
                                              padding: EdgeInsets.all(
                                                topButtonPadding,
                                              ),
                                              child: AccessibleActionButton(
                                                icon: Icons
                                                    .favorite_border_outlined,
                                                onPressed: _noop,
                                                buttonSize: topButtonSize,
                                                semanticLabel: 'Yêu thích',
                                                borderWidth:
                                                    (topButtonSize / 15)
                                                        .clamp(2, 5)
                                                        .toDouble(),
                                              ),
                                            ),
                                            Padding(
                                              padding: EdgeInsets.all(
                                                topButtonPadding,
                                              ),
                                              child: AccessibleActionButton(
                                                icon: Icons.radio_outlined,
                                                onPressed: _noop,
                                                buttonSize: topButtonSize,
                                                semanticLabel: 'Kênh nội dung',
                                                borderWidth:
                                                    (topButtonSize / 15)
                                                        .clamp(2, 5)
                                                        .toDouble(),
                                              ),
                                            ),
                                            Padding(
                                              padding: EdgeInsets.all(
                                                topButtonPadding,
                                              ),
                                              child: AccessibleActionButton(
                                                icon: Icons.history_outlined,
                                                onPressed: _noop,
                                                buttonSize: topButtonSize,
                                                semanticLabel: 'Lịch sử',
                                                borderWidth:
                                                    (topButtonSize / 15)
                                                        .clamp(2, 5)
                                                        .toDouble(),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  Align(
                                    alignment: const AlignmentDirectional(
                                      0,
                                      -0.68,
                                    ),
                                    child: Container(
                                      width: contentWidth,
                                      height: searchBarHeight,
                                      color: colorScheme.surface,
                                      alignment: const AlignmentDirectional(
                                        -1,
                                        0,
                                      ),
                                      child: Stack(
                                        children: [
                                          Align(
                                            alignment:
                                                const AlignmentDirectional(
                                                  -0.5,
                                                  0,
                                                ),
                                            child: Semantics(
                                              textField: true,
                                              label: 'Ô tìm kiếm',
                                              hint: 'Nhập nội dung cần tìm',
                                              child: SizedBox(
                                                width: searchFieldWidth,
                                                child: TextFormField(
                                                  controller: _model
                                                      .searchFieldTextController,
                                                  focusNode: _model
                                                      .searchFieldFocusNode,
                                                  autofocus: false,
                                                  obscureText: false,
                                                  decoration: InputDecoration(
                                                    isDense: true,
                                                    hintText:
                                                        'Nhập nội dung cần tìm',
                                                    hintStyle: textTheme
                                                        .labelMedium
                                                        ?.copyWith(
                                                          fontFamily:
                                                              GoogleFonts.inter()
                                                                  .fontFamily,
                                                          fontSize: 20,
                                                        ),
                                                    enabledBorder:
                                                        OutlineInputBorder(
                                                          borderSide:
                                                              const BorderSide(
                                                                color:
                                                                    _primaryBlue,
                                                                width: 1,
                                                              ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                10,
                                                              ),
                                                        ),
                                                    focusedBorder:
                                                        OutlineInputBorder(
                                                          borderSide:
                                                              const BorderSide(
                                                                color: Colors
                                                                    .transparent,
                                                                width: 1,
                                                              ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                10,
                                                              ),
                                                        ),
                                                    errorBorder: OutlineInputBorder(
                                                      borderSide: BorderSide(
                                                        color:
                                                            colorScheme.error,
                                                        width: 1,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            10,
                                                          ),
                                                    ),
                                                    focusedErrorBorder:
                                                        OutlineInputBorder(
                                                          borderSide:
                                                              BorderSide(
                                                                color:
                                                                    colorScheme
                                                                        .error,
                                                                width: 1,
                                                              ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                10,
                                                              ),
                                                        ),
                                                    filled: true,
                                                    fillColor:
                                                        colorScheme.surface,
                                                  ),
                                                  style: textTheme.bodyMedium
                                                      ?.copyWith(
                                                        fontFamily:
                                                            GoogleFonts.roboto()
                                                                .fontFamily,
                                                      ),
                                                  textAlign: TextAlign.start,
                                                  cursorColor:
                                                      colorScheme.onSurface,
                                                  enableInteractiveSelection:
                                                      true,
                                                  validator: (value) => _model
                                                      .searchFieldTextControllerValidator
                                                      ?.call(context, value),
                                                ),
                                              ),
                                            ),
                                          ),
                                          Align(
                                            alignment:
                                                const AlignmentDirectional(
                                                  0.91,
                                                  0.07,
                                                ),
                                            child: AccessibleActionButton(
                                              icon: Icons.mic,
                                              onPressed: _noop,
                                              buttonSize: floatingButtonSize,
                                              semanticLabel:
                                                  'Tìm kiếm bằng giọng nói',
                                              borderRadius: 8,
                                              borderWidth: 0,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Align(
                                    alignment: const AlignmentDirectional(
                                      -0.07,
                                      0.58,
                                    ),
                                    child: Container(
                                      width: listWidth,
                                      height: listHeight,
                                      color:
                                          colorScheme.surfaceContainerHighest,
                                      child: Stack(
                                        children: [
                                          Align(
                                            alignment:
                                                const AlignmentDirectional(
                                                  0,
                                                  -1,
                                                ),
                                            child: ListView(
                                              padding: EdgeInsets.zero,
                                              shrinkWrap: true,
                                              children: [
                                                Padding(
                                                  padding: const EdgeInsets.all(
                                                    10,
                                                  ),
                                                  child: Material(
                                                    color: Colors.transparent,
                                                    child: Semantics(
                                                      container: true,
                                                      readOnly: true,
                                                      label:
                                                          'Mục nội dung Text',
                                                      hint: 'Mô tả Subtitle',
                                                      child: ListTile(
                                                        title: Text(
                                                          'Text',
                                                          style: textTheme
                                                              .titleLarge,
                                                        ),
                                                        subtitle: Text(
                                                          'Subtitle',
                                                          style: textTheme
                                                              .labelMedium,
                                                        ),
                                                        trailing: ExcludeSemantics(
                                                          child: Icon(
                                                            Icons
                                                                .arrow_forward_ios_rounded,
                                                            color: colorScheme
                                                                .onSurface
                                                                .withValues(
                                                                  alpha: 0.7,
                                                                ),
                                                            size: 24,
                                                          ),
                                                        ),
                                                        tileColor:
                                                            colorScheme.surface,
                                                        contentPadding:
                                                            const EdgeInsetsDirectional.fromSTEB(
                                                              12,
                                                              0,
                                                              12,
                                                              0,
                                                            ),
                                                        shape: RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                8,
                                                              ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Align(
                                    alignment: const AlignmentDirectional(
                                      0.91,
                                      0.99,
                                    ),
                                    child: AccessibleActionButton(
                                      icon: Icons.arrow_forward,
                                      onPressed: () {
                                        AppNavigator.goToNextPageNamed(
                                          context,
                                          AppRoutes.profile,
                                        );
                                      },
                                      buttonSize: floatingButtonSize,
                                      semanticLabel: 'Chuyển tiếp',
                                      borderRadius: 8,
                                      borderWidth: 0,
                                    ),
                                  ),
                                  Align(
                                    alignment: const AlignmentDirectional(
                                      -0.01,
                                      0.99,
                                    ),
                                    child: AccessibleActionButton(
                                      icon: Icons.exit_to_app,
                                      onPressed: () {
                                        AppNavigator.exitApp();
                                      },
                                      buttonSize: floatingButtonSize + 4,
                                      semanticLabel: 'Thoát',
                                      borderRadius: 8,
                                      borderWidth: 0,
                                      fillColor: _dangerRed,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Align(
                          alignment: const AlignmentDirectional(-0.89, 0.99),
                          child: AccessibleActionButton(
                            icon: Icons.person,
                            onPressed: () {
                              AppNavigator.goToNextPageNamed(
                                context,
                                AppRoutes.profile,
                              );
                            },
                            buttonSize: floatingButtonSize,
                            semanticLabel: 'Tài khoản',
                            borderRadius: 8,
                            borderWidth: 0,
                          ),
                        ),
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

  static void _noop() {}
}
