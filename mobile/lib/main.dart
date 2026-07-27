import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/routes/app_routes.dart';
import 'core/services/home_data_cache.dart';
import 'core/services/supabase_service.dart';
import 'core/utils/app_navigator.dart';
import 'presentation/screens/favorite/favorite_items.dart';
import 'presentation/screens/home/home_page.dart';
import 'presentation/screens/profile/profile_page.dart';
import 'presentation/widgets/global_voice_wrapper.dart';

const String _kRunCommand =
    'flutter run --dart-define-from-file=config/env/app_config.dev.json';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Object? startupError;

  try {
    await SupabaseService.initialize();
    await HomeDataCache.instance.init();
  } catch (error, stackTrace) {
    debugPrint('[AppInit] LỖI khởi tạo: $error');
    debugPrint('[AppInit] StackTrace: $stackTrace');
    startupError = error;
  }

  runApp(MainApp(startupError: startupError));
}

class MainApp extends StatelessWidget {
  final Object? startupError;

  const MainApp({super.key, this.startupError});

  @override
  Widget build(BuildContext context) {
    final hasActiveSession = SupabaseService.currentUser != null;
    final startupHome = startupError != null
        ? StartupConfigErrorPage(error: startupError.toString())
        : null;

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
        AppRoutes.login: (_) => const LoginPage(),
        AppRoutes.home: (_) => const HomePageWidget(),
        AppRoutes.favorites: (_) => const FavorieItemsWidget(),
        AppRoutes.profile: (_) => const ProfilePageWidget(),
      },
      home: startupHome,
      initialRoute: startupHome == null
          ? (hasActiveSession ? AppRoutes.home : AppRoutes.login)
          : null,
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

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool _loading = false;
  late final Stream<AuthState> _authStream;
  StreamSubscription<AuthState>? _authSubscription;
  bool _navigatedToHome = false;

  @override
  void initState() {
    super.initState();
    _authStream = SupabaseService.onAuthStateChange;
    _authSubscription = _authStream.listen((authState) {
      if (mounted) {
        setState(() {}); // Rebuild UI khi auth state thay đổi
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

  @override
  Widget build(BuildContext context) {
    final user = SupabaseService.currentUser;

    return Scaffold(
      appBar: AppBar(title: const Text('Đăng nhập vào ALS')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: user == null ? _buildSignedOut() : _buildSignedIn(user.email),
        ),
      ),
    );
  }

  Widget _buildSignedOut() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Bạn chưa đăng nhập',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        const Text(
          'Bấm nút bên dưới để đăng nhập bằng Google.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        Semantics(
          label: 'Nút đăng nhập bằng Google',
          button: true,
          enabled: !_loading,
          child: ElevatedButton(
            onPressed: _loading ? null : _handleGoogleLogin,
            child: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Đăng nhập bằng Google'),
          ),
        ),
      ],
    );
  }

  Widget _buildSignedIn(String? email) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.verified_user, size: 56),
        const SizedBox(height: 12),
        const Text(
          'Đăng nhập thành công',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(email ?? 'Không có email'),
        const SizedBox(height: 20),
      ],
    );
  }

  Future<void> _handleGoogleLogin() async {
    setState(() => _loading = true);
    try {
      await SupabaseService.signInWithGoogle();
      _navigateToHomeIfSignedIn();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Đăng nhập thất bại: $error')));
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _navigateToHomeIfSignedIn() {
    if (!mounted || _navigatedToHome) return;

    final user = SupabaseService.currentUser;
    if (user == null) return;

    _navigatedToHome = true;
    AppNavigator.replaceWithNamed<void>(context, AppRoutes.home);
  }
}
