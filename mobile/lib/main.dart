import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/services/supabase_service.dart';

const String _kRunCommand =
    'flutter run --dart-define-from-file=config/env/app_config.dev.json';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Object? startupError;

  try {
    await SupabaseService.initialize();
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
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ALS Learning',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: startupError == null
          ? const LoginDemoPage()
          : StartupConfigErrorPage(error: startupError.toString()),
    );
  }
}

class StartupConfigErrorPage extends StatelessWidget {
  final String error;

  const StartupConfigErrorPage({super.key, required this.error});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lỗi cấu hình ứng dụng'),
      ),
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
              child: SingleChildScrollView(
                child: SelectableText(error),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LoginDemoPage extends StatefulWidget {
  const LoginDemoPage({super.key});

  @override
  State<LoginDemoPage> createState() => _LoginDemoPageState();
}

class _LoginDemoPageState extends State<LoginDemoPage> {
  bool _loading = false;
  late final Stream<AuthState> _authStream;

  @override
  void initState() {
    super.initState();
    _authStream = SupabaseService.onAuthStateChange;
    _authStream.listen((authState) {
      if (mounted) {
        setState(() {}); // Rebuild UI khi auth state thay đổi
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = SupabaseService.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Login Google cho người khiếm thị'),
      ),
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
        Semantics(
          label: 'Nút đăng xuất',
          button: true,
          enabled: !_loading,
          child: OutlinedButton(
            onPressed: _loading ? null : _handleSignOut,
            child: const Text('Đăng xuất'),
          ),
        ),
      ],
    );
  }

  Future<void> _handleGoogleLogin() async {
    setState(() => _loading = true);
    try {
      await SupabaseService.signInWithGoogle();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đăng nhập thất bại: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _handleSignOut() async {
    setState(() => _loading = true);
    try {
      await SupabaseService.signOut();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đăng xuất thất bại: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }
}