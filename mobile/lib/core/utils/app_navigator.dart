import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppNavigator {
  const AppNavigator._();

  /// Global navigator key để truy cập NavigatorState ở bất kỳ đâu
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  /// Observer theo dõi tuyến đường (route) hiện tại của ứng dụng
  static final AppNavigatorObserver observer = AppNavigatorObserver();

  /// Dùng để yêu cầu HomePage chuyển tab khi navigate từ một màn hình khác về HomePage
  static final ValueNotifier<int?> homeTabIndexNotifier = ValueNotifier<int?>(null);

  /// Chuyển tab trên HomePage theo index 0..3
  static void switchTab(int index) {
    homeTabIndexNotifier.value = index;
  }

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

class AppNavigatorObserver extends NavigatorObserver {
  final ValueNotifier<String?> currentRouteName = ValueNotifier<String?>(null);

  void _updateRoute(Route<dynamic>? route) {
    if (route != null && route.settings.name != null) {
      currentRouteName.value = route.settings.name;
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _updateRoute(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _updateRoute(previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    _updateRoute(newRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    _updateRoute(previousRoute);
  }
}
