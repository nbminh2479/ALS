import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppNavigator {
  const AppNavigator._();

  /// Global navigator key để truy cập NavigatorState ở bất kỳ đâu
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  /// Dùng để yêu cầu HomePage chuyển tab khi navigate từ một màn hình khác về HomePage
  static final ValueNotifier<int?> homeTabIndexNotifier = ValueNotifier<int?>(null);

  /// Dùng để yêu cầu HomeTab tải lại dữ liệu (ví dụ sau khi nghe xong 1 audio và trở về)
  static final ValueNotifier<int> refreshHomeNotifier = ValueNotifier<int>(0);

  static Future<T?> goToNextPageNamed<T>(
    BuildContext context,
    String routeName, {
    Object? arguments,
  }) {
    return Navigator.of(context).pushNamed<T>(routeName, arguments: arguments);
  }

  static Future<T?> replaceWithNamed<T>(
    BuildContext context,
    String routeName, {
    Object? arguments,
  }) {
    return Navigator.of(
      context,
    ).pushReplacementNamed<T, Object?>(routeName, arguments: arguments);
  }

  static void goBack<T extends Object?>(BuildContext context, [T? result]) {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop<T>(result);
    }
  }

  static Future<void> exitApp() async {
    await SystemNavigator.pop();
  }

  static Future<T?> resetToNamed<T>(
    BuildContext context,
    String routeName, {
    Object? arguments,
  }) {
    return Navigator.of(context).pushNamedAndRemoveUntil<T>(
      routeName,
      (route) => false,
      arguments: arguments,
    );
  }
}
