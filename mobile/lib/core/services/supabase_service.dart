import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../config/constants/app_constants.dart';

/// Service quản lý kết nối Supabase.
/// Singleton pattern — khởi tạo 1 lần trong main().
class SupabaseService {
  static SupabaseClient get client => Supabase.instance.client;

  static Future<void> initialize() async {
    await Supabase.initialize(
      url: AppConstants.supabaseUrl,
      anonKey: AppConstants.supabaseAnonKey,
    );
  }

  // Auth shortcuts
  static GoTrueClient get auth => client.auth;
  static User? get currentUser => client.auth.currentUser;
  static String? get currentUserId => client.auth.currentUser?.id;

  // Database shortcuts
  static SupabaseQueryBuilder from(String table) => client.from(table);

  // Storage shortcuts
  static SupabaseStorageClient get storage => client.storage;
}
