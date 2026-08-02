import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../accessibility/system_settings_manager.dart';
import 'supabase_service.dart';

/// Notification service - quản lý nhận và hiển thị thông báo thời gian thực.
/// Lắng nghe Supabase Realtime cho bảng `notifications` và tự động đọc thông báo TTS cho người khiếm thị.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  RealtimeChannel? _notificationChannel;

  /// Kích hoạt lắng nghe thông báo thời gian thực cho người dùng hiện tại
  void initializeRealtimeListener() {
    final userId = SupabaseService.currentUserId;
    if (userId == null || userId.isEmpty) return;

    _notificationChannel?.unsubscribe();

    _notificationChannel = SupabaseService.client
        .channel('public:notifications:user_$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (payload) {
            final record = payload.newRecord;
            final title = record['title'] as String? ?? 'Thông báo mới';
            final body = record['body'] as String? ?? '';
            final type = record['type'] as String? ?? '';

            debugPrint('[NotificationService] New realtime notification [$type]: $title - $body');

            // Đọc thông báo giọng nói TTS tự động cho người dùng khiếm thị nếu cài đặt Thông báo đang BẬT
            if (SystemSettingsManager.instance.isNotificationsEnabled) {
              SystemSettingsManager.instance.speak('$title. $body');
            }
          },
        )
        .subscribe();
  }

  /// Hủy đăng ký kênh khi đăng xuất
  void dispose() {
    _notificationChannel?.unsubscribe();
    _notificationChannel = null;
  }
}
