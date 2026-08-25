import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../accessibility/app_context_collector.dart';
import '../../config/constants/app_constants.dart';
import '../../presentation/screens/channel/channel_tab.dart';
import '../../presentation/screens/favorite/favorite_tab.dart';
import '../../presentation/screens/settings/settings_tab.dart';
import 'home_data_cache.dart';

/// Service quản lý kết nối Supabase.
/// Singleton pattern — khởi tạo 1 lần trong main().
class SupabaseService {
  static SupabaseClient get client => Supabase.instance.client;

  static Future<void> initialize() async {
    AppConstants.validateRequiredConfig();

    await Supabase.initialize(
      url: AppConstants.supabaseUrl,
      anonKey: AppConstants.supabaseAnonKey,
    );
  }

  // Auth shortcuts
  static GoTrueClient get auth => client.auth;
  static User? get currentUser => client.auth.currentUser;
  static String? get currentUserId => client.auth.currentUser?.id;

  /// Lắng nghe thay đổi trạng thái đăng nhập (login / logout / token refresh).
  static Stream<AuthState> get onAuthStateChange =>
      auth.onAuthStateChange;

  /// Xóa sạch tất cả bộ nhớ đệm và dữ liệu cá nhân của phiên đăng nhập
  static Future<void> clearAllUserCaches() async {
    try {
      FavoriteTab.clearCache();
      ChannelTab.clearCache();
      SettingsTab.clearProfileCache();
      AppContextCollector.instance.reset();
      await HomeDataCache.instance.clearUserCache();
    } catch (e) {
      debugPrint('[SupabaseService] Lỗi khi dọn dẹp bộ nhớ đệm phiên cũ: $e');
    }
  }

  /// Đăng nhập Google bằng native sign-in (không mở browser).
  /// Dùng google_sign_in để lấy idToken, sau đó gửi cho Supabase.
  static Future<AuthResponse> signInWithGoogle() async {
    debugPrint('[GoogleAuth] Bắt đầu đăng nhập Google...');
    debugPrint('[GoogleAuth] serverClientId: ${AppConstants.googleWebClientId}');

    final googleSignIn = GoogleSignIn(
      serverClientId: AppConstants.googleWebClientId,
    );

    // Luôn đăng xuất khỏi Google SDK trước khi gọi signIn để bắt buộc chọn tài khoản
    try {
      await googleSignIn.signOut();
    } catch (e) {
      debugPrint('[GoogleAuth] Pre-signin clear session notice: $e');
    }

    try {
      debugPrint('[GoogleAuth] Gọi googleSignIn.signIn()...');
      final googleUser = await googleSignIn.signIn();

      if (googleUser == null) {
        debugPrint('[GoogleAuth] Người dùng đã hủy đăng nhập.');
        throw 'Người dùng đã hủy đăng nhập Google.';
      }

      debugPrint('[GoogleAuth] Đã chọn tài khoản: ${googleUser.email}');
      debugPrint('[GoogleAuth] Lấy authentication tokens...');
      final googleAuth = await googleUser.authentication;
      final idToken = googleAuth.idToken;
      final accessToken = googleAuth.accessToken;

      debugPrint('[GoogleAuth] idToken: ${idToken != null ? "có (${idToken.length} chars)" : "NULL"}');
      debugPrint('[GoogleAuth] accessToken: ${accessToken != null ? "có" : "NULL"}');

      if (idToken == null) {
        throw 'Không lấy được ID Token từ Google.';
      }

      await _ensureSupabaseHostReachable();

      debugPrint('[GoogleAuth] Gửi idToken cho Supabase...');
      final response = await auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        accessToken: accessToken,
      );

      debugPrint('[GoogleAuth] Đăng nhập Supabase thành công! User: ${response.user?.email}');
      await clearAllUserCaches();
      return response;
    } on SocketException catch (error, stackTrace) {
      debugPrint('[GoogleAuth] LỖI Socket: $error');
      debugPrint('[GoogleAuth] StackTrace: $stackTrace');
      throw 'Không thể kết nối máy chủ. Vui lòng kiểm tra Internet hoặc cấu hình Supabase URL.';
    } on AuthException catch (error, stackTrace) {
      debugPrint('[GoogleAuth] LỖI Auth: ${error.message}');
      debugPrint('[GoogleAuth] StackTrace: $stackTrace');

      final message = error.message.toLowerCase();
      if (message.contains('failed host lookup') || message.contains('socketexception')) {
        throw 'Không thể kết nối Supabase. Hãy kiểm tra Supabase URL và kết nối Internet.';
      }
      throw 'Đăng nhập Google thất bại: ${error.message}';
    } catch (error, stackTrace) {
      debugPrint('[GoogleAuth] LỖI: $error');
      debugPrint('[GoogleAuth] StackTrace: $stackTrace');
      rethrow;
    }
  }

  static Future<void> _ensureSupabaseHostReachable() async {
    final uri = Uri.tryParse(AppConstants.supabaseUrl);
    final host = uri?.host;

    if (host == null || host.isEmpty) {
      throw 'Supabase URL không hợp lệ. Vui lòng kiểm tra cấu hình ứng dụng.';
    }

    try {
      final lookupResult = await InternetAddress.lookup(host);
      if (lookupResult.isEmpty) {
        throw const SocketException('DNS lookup returned empty result');
      }
    } on SocketException {
      throw 'Không phân giải được tên miền Supabase ($host). Có thể Supabase URL đang sai.';
    }
  }

  static Future<void> signOut() async {
    await clearAllUserCaches();
    // Đăng xuất và ngắt kết nối hoàn toàn khỏi Google SDK
    try {
      final googleSignIn = GoogleSignIn(
        serverClientId: AppConstants.googleWebClientId,
      );
      await googleSignIn.signOut();
      await googleSignIn.disconnect();
    } catch (e) {
      debugPrint('[GoogleAuth] Lỗi khi Google signOut/disconnect: $e');
    }
    // Đăng xuất khỏi Supabase
    await auth.signOut();
  }

  // Database shortcuts
  static SupabaseQueryBuilder from(String table) => client.from(table);

  // Storage shortcuts
  static SupabaseStorageClient get storage => client.storage;
}
