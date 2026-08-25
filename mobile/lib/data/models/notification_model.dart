import 'package:flutter/material.dart';

/// Data model cho Notification — map từ bảng notifications.
class NotificationModel {
  final String id;
  final String userId;
  final String type;
  final String title;
  final String? body;
  final Map<String, dynamic>? data;
  final bool isRead;
  final DateTime createdAt;

  NotificationModel({
    required this.id,
    required this.userId,
    required this.type,
    required this.title,
    this.body,
    this.data,
    this.isRead = false,
    required this.createdAt,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      type: json['type'] as String? ?? 'system',
      title: json['title'] as String? ?? 'Thông báo',
      body: json['body'] as String?,
      data: json['data'] as Map<String, dynamic>?,
      isRead: json['is_read'] as bool? ?? false,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'type': type,
      'title': title,
      'body': body,
      'data': data,
      'is_read': isRead,
      'created_at': createdAt.toIso8601String(),
    };
  }

  NotificationModel copyWith({
    String? id,
    String? userId,
    String? type,
    String? title,
    String? body,
    Map<String, dynamic>? data,
    bool? isRead,
    DateTime? createdAt,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      type: type ?? this.type,
      title: title ?? this.title,
      body: body ?? this.body,
      data: data ?? this.data,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  /// Nhãn hiển thị loại thông báo
  String get typeLabel {
    switch (type) {
      case 'comment_reply':
        return 'Bình luận';
      case 'new_lesson':
        return 'Bài học mới';
      case 'new_roadmap':
      case 'community_update':
        return 'Cộng đồng';
      case 'lesson_approved':
        return 'Duyệt bài';
      case 'lesson_rejected':
        return 'Từ chối bài';
      case 'new_follower':
        return 'Người theo dõi';
      case 'report_resolved':
      case 'report_result':
      case 'report_approved':
        return 'Báo cáo vi phạm';
      case 'report_rejected':
        return 'Bác bỏ báo cáo';
      case 'complaint_response':
        return 'Khiếu nại';
      case 'creator_warning':
      case 'creator_punishment':
        return 'Cảnh báo vi phạm';
      case 'community_frozen':
        return 'Khóa cộng đồng';
      case 'account_banned':
        return 'Khóa tài khoản';
      default:
        return 'Hệ thống';
    }
  }

  /// Icon đại diện theo từng phân loại thông báo
  IconData get iconData {
    switch (type) {
      case 'comment_reply':
        return Icons.chat_bubble_rounded;
      case 'new_lesson':
        return Icons.headphones_rounded;
      case 'new_roadmap':
      case 'community_update':
        return Icons.route_rounded;
      case 'lesson_approved':
      case 'report_approved':
        return Icons.check_circle_rounded;
      case 'lesson_rejected':
      case 'report_rejected':
        return Icons.cancel_rounded;
      case 'new_follower':
        return Icons.person_add_rounded;
      case 'report_resolved':
      case 'report_result':
        return Icons.flag_rounded;
      case 'complaint_response':
        return Icons.support_agent_rounded;
      case 'creator_warning':
      case 'creator_punishment':
        return Icons.warning_amber_rounded;
      case 'community_frozen':
        return Icons.lock_clock_rounded;
      case 'account_banned':
        return Icons.block_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }

  /// Màu sắc chủ đạo của icon
  Color get iconColor {
    switch (type) {
      case 'comment_reply':
        return const Color(0xFF2563EB); // Blue
      case 'new_lesson':
        return const Color(0xFFD97706); // Amber Dark
      case 'new_roadmap':
      case 'community_update':
        return const Color(0xFF059669); // Emerald Green
      case 'lesson_approved':
      case 'report_approved':
        return const Color(0xFF16A34A); // Green
      case 'lesson_rejected':
      case 'report_rejected':
      case 'account_banned':
      case 'creator_punishment':
        return const Color(0xFFDC2626); // Red
      case 'creator_warning':
      case 'community_frozen':
        return const Color(0xFFD97706); // Amber
      case 'report_resolved':
      case 'report_result':
        return const Color(0xFF0284C7); // Sky Blue
      case 'complaint_response':
        return const Color(0xFF4F46E5); // Indigo
      case 'new_follower':
        return const Color(0xFF7C3AED); // Purple
      default:
        return const Color(0xFF4B5563); // Gray
    }
  }

  /// Màu nền nhẹ nhàng của container icon
  Color get iconBgColor {
    switch (type) {
      case 'comment_reply':
        return const Color(0xFFEFF6FF);
      case 'new_lesson':
        return const Color(0xFFFEF3C7);
      case 'new_roadmap':
      case 'community_update':
        return const Color(0xFFD1FAE5);
      case 'lesson_approved':
      case 'report_approved':
        return const Color(0xFFDCFCE7);
      case 'lesson_rejected':
      case 'report_rejected':
      case 'account_banned':
      case 'creator_punishment':
        return const Color(0xFFFEE2E2);
      case 'creator_warning':
      case 'community_frozen':
        return const Color(0xFFFEF3C7);
      case 'report_resolved':
      case 'report_result':
        return const Color(0xFFE0F2FE);
      case 'complaint_response':
        return const Color(0xFFEEF2FF);
      case 'new_follower':
        return const Color(0xFFF3E8FF);
      default:
        return const Color(0xFFF3F4F6);
    }
  }

  /// Thời gian tương đối dễ đọc (VD: "5 phút trước", "2 giờ trước", "Hôm qua")
  String get formattedTimeAgo {
    final now = DateTime.now();
    final difference = now.difference(createdAt);

    if (difference.inSeconds < 60) {
      return 'Vừa xong';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes} phút trước';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} giờ trước';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} ngày trước';
    } else {
      return '${createdAt.day}/${createdAt.month}/${createdAt.year}';
    }
  }
}
