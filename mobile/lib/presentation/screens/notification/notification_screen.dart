import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../accessibility/app_context_collector.dart';
import '../../../core/services/notification_service.dart';
import '../../../data/models/notification_model.dart';
import '../../widgets/app_notification.dart';
import '../audio/audio_screen.dart';
import '../channel/channel_detail_screen.dart';
import '../community/community_detail_screen.dart';

/// Màn hình Trung tâm Thông báo chuẩn Hallmark Accessible Design
/// - Đồng bộ thời gian thực với Supabase
/// - Đánh dấu đã đọc / Đánh dấu tất cả đã đọc
/// - Xóa từng thông báo / Xóa tất cả
/// - Điều hướng thông minh đến Audio bài học, Phản hồi bình luận, hoặc Lộ trình cộng đồng
class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  static VoidCallback? activeMarkAllReadHandler;
  static Future<void> Function()? activeClearAllHandler;
  static List<NotificationModel> Function()? activeGetNotificationsHandler;

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  static const Color _primaryInk = Color(0xFF111827);
  static const Color _amberDark = Color(0xFFD97706);
  static const Color _surfaceBg = Color(0xFFF9FAFB);

  List<NotificationModel> _notifications = [];
  bool _isLoading = true;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    AppContextCollector.instance.setCurrentScreen('notification_screen');
    AppContextCollector.instance.registerScrollController(_scrollController, screenKey: 'notification_screen');

    NotificationScreen.activeMarkAllReadHandler = () {
      if (mounted) _markAllAsRead();
    };
    NotificationScreen.activeClearAllHandler = () async {
      if (mounted) await _clearAllNotificationsDirectly();
    };
    NotificationScreen.activeGetNotificationsHandler = () => _notifications;

    _loadNotifications();
  }

  @override
  void dispose() {
    NotificationScreen.activeMarkAllReadHandler = null;
    NotificationScreen.activeClearAllHandler = null;
    NotificationScreen.activeGetNotificationsHandler = null;
    AppContextCollector.instance.resetToCurrentTabScreen();
    AppContextCollector.instance.unregisterScrollController(_scrollController, screenKey: 'notification_screen');
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadNotifications() async {
    setState(() => _isLoading = true);
    try {
      final list = await NotificationService.instance.fetchNotifications();
      if (!mounted) return;
      setState(() {
        _notifications = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _markAsRead(NotificationModel item) async {
    if (item.isRead) return;
    HapticFeedback.lightImpact();

    setState(() {
      final index = _notifications.indexWhere((n) => n.id == item.id);
      if (index != -1) {
        _notifications[index] = item.copyWith(isRead: true);
      }
    });

    await NotificationService.instance.markAsRead(item.id);
  }

  Future<void> _markAllAsRead() async {
    HapticFeedback.mediumImpact();
    setState(() {
      _notifications = _notifications.map((n) => n.copyWith(isRead: true)).toList();
    });

    final success = await NotificationService.instance.markAllAsRead();
    if (success && mounted) {
      AppNotification.showSuccess(
        context,
        title: 'Đã cập nhật',
        message: 'Đã đánh dấu tất cả thông báo là đã đọc.',
      );
      SemanticsService.announce('Đã đánh dấu tất cả thông báo là đã đọc.', TextDirection.ltr);
    }
  }

  Future<void> _deleteNotification(String id) async {
    HapticFeedback.lightImpact();
    setState(() {
      _notifications.removeWhere((n) => n.id == id);
    });

    await NotificationService.instance.deleteNotification(id);
  }

  Future<void> _clearAllNotifications() async {
    if (_notifications.isEmpty) return;

    HapticFeedback.mediumImpact();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Xóa tất cả thông báo',
          style: GoogleFonts.inter(fontWeight: FontWeight.w800, color: _primaryInk),
        ),
        content: Text(
          'Bạn có chắc chắn muốn xóa toàn bộ lịch sử thông báo không?',
          style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF4B5563)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Hủy', style: GoogleFonts.inter(color: Colors.grey.shade600)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Xóa tất cả'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      setState(() {
        _notifications.clear();
      });
      await NotificationService.instance.clearAllNotifications();
      if (!mounted) return;
      AppNotification.showSuccess(
        context,
        title: 'Đã xóa',
        message: 'Đã dọn dẹp sạch toàn bộ thông báo.',
      );
    }
  }

  Future<void> _clearAllNotificationsDirectly() async {
    if (_notifications.isEmpty) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _notifications.clear();
    });
    await NotificationService.instance.clearAllNotifications();
    if (!mounted) return;
    AppNotification.showSuccess(
      context,
      title: 'Đã xóa',
      message: 'Đã dọn dẹp sạch toàn bộ thông báo.',
    );
  }

  void _onNotificationTap(NotificationModel item) {
    _markAsRead(item);

    final data = item.data;
    final typeLower = item.type.toLowerCase();

    // 1. Kiểm tra các loại thông báo kết quả báo cáo / khiếu nại / xử phạt / hệ thống
    // Yêu cầu: CHỈ ĐƯỢC XEM THÔI, KHÔNG ĐƯỢC BẤM VÀO NHẢY SANG AUDIO HOẶC MÀN HÌNH KHÁC
    final bool isReadOnlyReportOrWarning =
        data?['is_report_result'] == true ||
        data?['non_clickable'] == true ||
        data?['is_clickable'] == false ||
        typeLower.contains('report') ||
        typeLower.contains('complaint') ||
        typeLower.contains('warning') ||
        typeLower.contains('punishment') ||
        typeLower.contains('frozen') ||
        typeLower.contains('banned');

    if (isReadOnlyReportOrWarning) {
      _showNotificationDetailDialog(item);
      return;
    }

    if (data == null) return;

    final lessonId = data['lesson_id']?.toString();
    final communityId = data['community_id']?.toString();
    final creatorId = data['creator_id']?.toString();

    if (lessonId != null && lessonId.isNotEmpty) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AudioScreenWidget(lessonId: lessonId),
        ),
      );
    } else if (communityId != null && communityId.isNotEmpty) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CommunityDetailScreen(communityId: communityId),
        ),
      );
    } else if (creatorId != null && creatorId.isNotEmpty) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CreatorChannelDetailScreen(creatorId: creatorId),
        ),
      );
    }
  }

  /// Hiển thị Hộp thoại Xem Chi Tiết Thông Báo (Chỉ đọc, không chuyển màn hình)
  void _showNotificationDetailDialog(NotificationModel item) {
    HapticFeedback.lightImpact();
    SemanticsService.announce(
      'Chi tiết thông báo ${item.typeLabel}: ${item.title}. ${item.body ?? ""}',
      TextDirection.ltr,
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        actionsPadding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: item.iconBgColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(item.iconData, color: item.iconColor, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: item.iconBgColor,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      item.typeLabel,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: item.iconColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.title,
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: _primaryInk,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Divider(height: 16),
              if (item.body != null && item.body!.isNotEmpty) ...[
                Text(
                  item.body!,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: const Color(0xFF374151),
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Row(
                children: [
                  const Icon(Icons.access_time_rounded, size: 14, color: Color(0xFF9CA3AF)),
                  const SizedBox(width: 6),
                  Text(
                    item.formattedTimeAgo,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: const Color(0xFF9CA3AF),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F172A),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              child: Text(
                'Đã hiểu',
                style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = _notifications.where((n) => !n.isRead).length;

    return Scaffold(
      backgroundColor: _surfaceBg,
      appBar: AppBar(
        backgroundColor: const Color(0xFFFACC15),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: _primaryInk),
          tooltip: 'Quay lại',
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Semantics(
          header: true,
          label: 'Màn hình Thông báo. $unreadCount thông báo chưa đọc.',
          child: Text(
            'Thông báo',
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: _primaryInk,
            ),
          ),
        ),
        actions: [
          if (_notifications.isNotEmpty) ...[
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded, color: _primaryInk),
              tooltip: 'Tùy chọn thông báo',
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              onSelected: (val) {
                if (val == 'read_all') {
                  _markAllAsRead();
                } else if (val == 'clear_all') {
                  _clearAllNotifications();
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'read_all',
                  child: Row(
                    children: [
                      Icon(Icons.done_all_rounded, size: 20, color: Color(0xFF2563EB)),
                      SizedBox(width: 10),
                      Text('Đọc tất cả'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'clear_all',
                  child: Row(
                    children: [
                      Icon(Icons.delete_sweep_rounded, size: 20, color: Color(0xFFDC2626)),
                      SizedBox(width: 10),
                      Text('Xóa tất cả'),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      body: RefreshIndicator(
        color: _amberDark,
        onRefresh: _loadNotifications,
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(_amberDark),
                ),
              )
            : _notifications.isEmpty
                ? _buildEmptyState()
                : ListView.separated(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    itemCount: _notifications.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      return _buildNotificationCard(_notifications[index]);
                    },
                  ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                color: Color(0xFFFEF3C7),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.notifications_none_rounded,
                size: 40,
                color: _amberDark,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Chưa có thông báo nào',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: _primaryInk,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Bạn sẽ nhận được thông báo khi có người trả lời bình luận, kênh bạn theo dõi có bài mới hoặc có lộ trình cộng đồng mới.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: const Color(0xFF6B7280),
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationCard(NotificationModel item) {
    final isUnread = !item.isRead;
    final spokenSemantic = 'Thông báo ${item.typeLabel}: ${item.title}. ${item.body ?? ''}. ${item.formattedTimeAgo}. Trạng thái ${isUnread ? 'chưa đọc' : 'đã đọc'}. Chạm đúp để mở nội dung.';

    return Semantics(
      container: true,
      button: true,
      label: spokenSemantic,
      child: Dismissible(
        key: Key(item.id),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          decoration: BoxDecoration(
            color: const Color(0xFFFEE2E2),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFDC2626), size: 28),
        ),
        onDismissed: (_) => _deleteNotification(item.id),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _onNotificationTap(item),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isUnread ? const Color(0xFFFFFDF5) : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isUnread ? const Color(0xFFFDE68A) : const Color(0xFFE5E7EB),
                  width: isUnread ? 1.5 : 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: isUnread ? const Color(0x10D97706) : const Color(0x06000000),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Icon đại diện loại thông báo
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: item.iconBgColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      item.iconData,
                      color: item.iconColor,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Nội dung thông báo
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: item.iconBgColor,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                item.typeLabel,
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: item.iconColor,
                                ),
                              ),
                            ),
                            Text(
                              item.formattedTimeAgo,
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: const Color(0xFF9CA3AF),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.title,
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: isUnread ? FontWeight.w800 : FontWeight.w600,
                            color: _primaryInk,
                          ),
                        ),
                        if (item.body != null && item.body!.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            item.body!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: const Color(0xFF4B5563),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // Dấu chấm tròn cam nếu chưa đọc
                  if (isUnread) ...[
                    const SizedBox(width: 8),
                    Container(
                      width: 10,
                      height: 10,
                      margin: const EdgeInsets.only(top: 6),
                      decoration: const BoxDecoration(
                        color: _amberDark,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
