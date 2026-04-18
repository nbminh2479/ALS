/// Hằng số toàn cục của ứng dụng.
class AppConstants {
  // Supabase
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');
  static const String googleAuthRedirectUrl =
      String.fromEnvironment('GOOGLE_AUTH_REDIRECT_URL');

  // Google OAuth — Web Client ID (dùng cho serverClientId trong google_sign_in)
  static const String googleWebClientId =
      String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

  static void validateRequiredConfig() {
    final missing = <String>[];

    if (supabaseUrl.isEmpty) missing.add('SUPABASE_URL');
    if (supabaseAnonKey.isEmpty) missing.add('SUPABASE_ANON_KEY');
    if (googleAuthRedirectUrl.isEmpty) {
      missing.add('GOOGLE_AUTH_REDIRECT_URL');
    }
    if (googleWebClientId.isEmpty) missing.add('GOOGLE_WEB_CLIENT_ID');

    if (missing.isNotEmpty) {
      throw StateError(
        'Thiếu cấu hình môi trường: ${missing.join(', ')}. '
        'Hãy chạy app với --dart-define hoặc --dart-define-from-file.',
      );
    }
  }

  // Lưu trữ
  static const String audioBucket = 'audio-lessons';

  // Pagination
  static const int defaultPageSize = 20;

  // Audio
  static const int maxAudioFileSizeMB = 50;
  // Thông tin của app
  static const String appName = 'ALS Learning';
  static const String appVersion = '1.0.0';
}
