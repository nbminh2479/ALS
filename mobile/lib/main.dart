import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'accessibility/system_settings_manager.dart';
import 'config/routes/app_routes.dart';
import 'core/services/home_data_cache.dart';
import 'core/services/onboarding_service.dart';
import 'core/services/supabase_service.dart';
import 'core/utils/app_navigator.dart';
import 'presentation/screens/auth/login_screen.dart';
import 'presentation/screens/favorite/favorite_items.dart';
import 'presentation/screens/history/history_tab.dart';
import 'presentation/screens/home/home_page.dart';
import 'presentation/screens/onboarding/interactive_onboarding_screen.dart';
import 'presentation/screens/profile/profile_page.dart';
import 'presentation/widgets/global_voice_wrapper.dart';

const String _kRunCommand =
    'flutter run --dart-define-from-file=config/env/app_config.dev.json';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Object? startupError;
  bool hasCompletedOnboarding = false;

  try {
    await SupabaseService.initialize();
    await SystemSettingsManager.instance.init();
    await HomeDataCache.instance.init();
    hasCompletedOnboarding = await OnboardingService.hasCompletedOnboarding();
  } catch (error, stackTrace) {
    debugPrint('Supabase initialize error: $error\n$stackTrace');
    startupError = error;
  }

  runApp(MyApp(
    startupError: startupError,
    hasCompletedOnboarding: hasCompletedOnboarding,
  ));
}

class MyApp extends StatelessWidget {
  final Object? startupError;
  final bool hasCompletedOnboarding;

  const MyApp({
    super.key,
    this.startupError,
    this.hasCompletedOnboarding = false,
  });

  @override
  Widget build(BuildContext context) {
    final Widget? startupHome = startupError != null
        ? StartupConfigErrorPage(error: startupError.toString())
        : null;

    final hasActiveSession = SupabaseService.currentUser != null;

    String getInitialRoute() {
      if (!hasCompletedOnboarding) {
        return AppRoutes.onboarding;
      }
      return hasActiveSession ? AppRoutes.home : AppRoutes.login;
    }

    return MaterialApp(
      navigatorKey: AppNavigator.navigatorKey,
      navigatorObservers: [AppNavigator.observer],
      debugShowCheckedModeBanner: false,
      title: 'ALS Learning',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      builder: (context, child) {
        return GlobalVoiceWrapper(
          child: child ?? const SizedBox.shrink(),
        );
      },
      // Định nghĩa routes dùng để chuyển đổi giữa các màn hình trong ứng dụng
      routes: {
        AppRoutes.onboarding: (_) => const InteractiveOnboardingScreen(),
        AppRoutes.login: (_) => const LoginScreen(),
        AppRoutes.home: (_) => const HomePageWidget(),
        AppRoutes.favorites: (_) => const FavorieItemsWidget(),
        AppRoutes.profile: (_) => const ProfilePageWidget(),
        AppRoutes.settings: (_) => const HomePageWidget(),
        AppRoutes.search: (_) => const HomePageWidget(),
        AppRoutes.playlist: (_) => const HomePageWidget(),
        AppRoutes.notification: (_) => const HomePageWidget(),
        AppRoutes.history: (_) => const HistoryTabScreen(),
      },
      home: startupHome,
      initialRoute: startupHome == null ? getInitialRoute() : null,
    );
  }
}

class StartupConfigErrorPage extends StatelessWidget {
  final String error;

  const StartupConfigErrorPage({super.key, required this.error});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lỗi cấu hình ứng dụng')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Ứng dụng chưa có đủ biến môi trường để khởi tạo.',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            const Text('Hãy chạy lại app với lệnh:'),
            const SizedBox(height: 8),
            SelectableText(
              _kRunCommand,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            const Text('Chi tiết lỗi:'),
            const SizedBox(height: 8),
            Expanded(
              child: SingleChildScrollView(child: SelectableText(error)),
            ),
          ],
        ),
      ),
    );
  }
}
