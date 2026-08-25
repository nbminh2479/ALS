import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../accessibility/system_settings_manager.dart';
import '../../data/models/notification_model.dart';
import 'supabase_service.dart';

/// Notification service - Quản lý nhận, gửi và đồng bộ hóa thông báo thời gian thực.
/// Hỗ trợ:
/// - Realtime listener qua Supabase
/// - Đếm số lượng thông báo chưa đọc (unreadCountNotifier)
/// - Tự động đọc TTS cho người khiếm thị
/// - Đánh dấu đã đọc / Xóa thông báo
/// - Gửi thông báo tự động (Phản hồi bình luận, Lộ trình cộng đồng mới, Tác giả đăng bài)
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  RealtimeChannel? _notificationChannel;
  final ValueNotifier<int> unreadCountNotifier = ValueNotifier<int>(0);

  /// Khởi tạo và đồng bộ số lượng thông báo ban đầu
  Future<void> init() async {
    await fetchUnreadCount();
    initializeRealtimeListener();
  }

  /// Lấy số lượng thông báo chưa đọc từ Supabase
  Future<int> fetchUnreadCount() async {
    final userId = SupabaseService.currentUserId;
    if (userId == null || userId.isEmpty) {
      unreadCountNotifier.value = 0;
      return 0;
    }

    try {
      final res = await SupabaseService.client
          .from('notifications')
          .select('id')
          .eq('user_id', userId)
          .eq('is_read', false);

      final count = (res as List).length;
      unreadCountNotifier.value = count;
      return count;
    } catch (e) {
      debugPrint('[NotificationService] Error fetching unread count: $e');
      return unreadCountNotifier.value;
    }
  }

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

            // Cập nhật tăng số lượng thông báo chưa đọc
            unreadCountNotifier.value++;

            // Đọc thông báo giọng nói TTS tự động cho người dùng khiếm thị nếu cài đặt Thông báo đang BẬT
            if (SystemSettingsManager.instance.isNotificationsEnabled) {
              final spokenText = body.isNotEmpty ? '$title. $body' : title;
              SystemSettingsManager.instance.speak(spokenText);
            }
          },
        )
        .subscribe();
  }

  /// Tải danh sách thông báo của người dùng hiện tại
  Future<List<NotificationModel>> fetchNotifications({int limit = 50}) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null || userId.isEmpty) return [];

    try {
      final response = await SupabaseService.client
          .from('notifications')
          .select('*')
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(limit);

      final list = (response as List)
          .map((json) => NotificationModel.fromJson(Map<String, dynamic>.from(json)))
          .toList();

      // Cập nhật lại số lượng chưa đọc dựa trên danh sách tải về
      final unread = list.where((n) => !n.isRead).length;
      unreadCountNotifier.value = unread;

      return list;
    } catch (e) {
      debugPrint('[NotificationService] Error fetching notifications: $e');
      return [];
    }
  }

  /// Gửi thông báo đến một người dùng cụ thể
  Future<bool> sendNotification({
    required String userId,
    required String type,
    required String title,
    String? body,
    Map<String, dynamic>? data,
  }) async {
    if (userId.isEmpty) return false;

    // Không gửi thông báo cho chính mình (VD: tự trả lời bình luận của mình)
    final currentUserId = SupabaseService.currentUserId;
    if (currentUserId != null && currentUserId == userId) {
      return false;
    }

    try {
      // 1. Ưu tiên gọi RPC bảo mật Security Definer
      try {
        final res = await SupabaseService.client.rpc('send_system_notification', params: {
          'p_user_id': userId,
          'p_type': type,
          'p_title': title,
          'p_body': body,
          'p_data': data ?? {},
        });
        if (res is Map && res['success'] == true) {
          return true;
        }
      } catch (rpcErr) {
        debugPrint('[NotificationService] RPC send_system_notification fallback: $rpcErr');
      }

      // 2. Dự phòng Direct Insert
      await SupabaseService.client.from('notifications').insert({
        'user_id': userId,
        'type': type,
        'title': title,
        'body': body,
        if (data != null) 'data': data,
        'is_read': false,
      });
      debugPrint('[NotificationService] Notification sent to $userId: $title');
      return true;
    } catch (e) {
      debugPrint('[NotificationService] Error sending notification to $userId: $e');
      return false;
    }
  }

  /// Đánh dấu một thông báo là đã đọc
  Future<bool> markAsRead(String notificationId) async {
    try {
      await SupabaseService.client
          .from('notifications')
          .update({'is_read': true})
          .eq('id', notificationId);

      if (unreadCountNotifier.value > 0) {
        unreadCountNotifier.value--;
      }
      return true;
    } catch (e) {
      debugPrint('[NotificationService] Error marking notification as read: $e');
      return false;
    }
  }

  /// Đánh dấu tất cả thông báo của người dùng hiện tại là đã đọc
  Future<bool> markAllAsRead() async {
    final userId = SupabaseService.currentUserId;
    if (userId == null || userId.isEmpty) return false;

    try {
      await SupabaseService.client
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', userId)
          .eq('is_read', false);

      unreadCountNotifier.value = 0;
      return true;
    } catch (e) {
      debugPrint('[NotificationService] Error marking all notifications as read: $e');
      return false;
    }
  }

  /// Xóa một thông báo
  Future<bool> deleteNotification(String notificationId) async {
    try {
      // 1. Thử gọi RPC xóa bảo mật
      try {
        final res = await SupabaseService.client.rpc(
          'delete_user_notification',
          params: {'p_notification_id': notificationId},
        );
        if (res is Map && res['success'] == true) {
          unawaited(fetchUnreadCount());
          return true;
        }
      } catch (rpcErr) {
        debugPrint('[NotificationService] RPC delete_user_notification fallback: $rpcErr');
      }

      // 2. Dự phòng Direct Delete
      await SupabaseService.client
          .from('notifications')
          .delete()
          .eq('id', notificationId);

      unawaited(fetchUnreadCount());
      return true;
    } catch (e) {
      debugPrint('[NotificationService] Error deleting notification: $e');
      return false;
    }
  }

  /// Xóa tất cả thông báo của người dùng (Đồng bộ vĩnh viễn trên Supabase)
  Future<bool> clearAllNotifications() async {
    final userId = SupabaseService.currentUserId;
    if (userId == null || userId.isEmpty) return false;

    try {
      // 1. Thử gọi RPC xóa toàn bộ bảo mật
      try {
        final res = await SupabaseService.client.rpc(
          'clear_user_notifications',
          params: {'p_user_id': userId},
        );
        if (res is Map && res['success'] == true) {
          unreadCountNotifier.value = 0;
          return true;
        }
      } catch (rpcErr) {
        debugPrint('[NotificationService] RPC clear_user_notifications fallback: $rpcErr');
      }

      // 2. Dự phòng Direct Delete
      await SupabaseService.client
          .from('notifications')
          .delete()
          .eq('user_id', userId);

      unreadCountNotifier.value = 0;
      return true;
    } catch (e) {
      debugPrint('[NotificationService] Error clearing all notifications: $e');
      return false;
    }
  }

  /// Hủy đăng ký kênh khi đăng xuất
  void dispose() {
    _notificationChannel?.unsubscribe();
    _notificationChannel = null;
  }
}
