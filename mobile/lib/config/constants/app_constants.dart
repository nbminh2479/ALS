/// Hằng số toàn cục của ứng dụng.
class AppConstants {
  // Supabase
  static const String supabaseUrl = 'YOUR_SUPABASE_URL';
  static const String supabaseAnonKey = 'YOUR_SUPABASE_ANON_KEY';

  // Storage
  static const String audioBucket = 'audio-lessons';

  // Pagination
  static const int defaultPageSize = 20;

  // Audio
  static const int maxAudioFileSizeMB = 50;

  // App info
  static const String appName = 'ALS Learning';
  static const String appVersion = '1.0.0';
}
