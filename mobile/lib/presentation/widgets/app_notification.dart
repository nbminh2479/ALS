import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Thành phần Giao diện Thông báo & Cảnh báo Tiếp cận (Accessibility-First Notification Toast)
/// Tuân thủ quy chuẩn Hallmark Design & Quy chuẩn Flutter Mobile Accessibility cho người khiếm thị.
class AppNotification {
  /// Hiển thị thông báo Thành công (Success)
  static void showSuccess(
    BuildContext context, {
    required String message,
    String? title,
    Duration duration = const Duration(seconds: 3),
  }) {
    _showCustomToast(
      context,
      message: message,
      title: title ?? 'Thành công',
      type: _NotificationType.success,
      duration: duration,
    );
  }

  /// Hiển thị thông báo Cảnh báo / Từ cấm / Vi phạm (Warning)
  static void showWarning(
    BuildContext context, {
    required String message,
    String? title,
    Duration duration = const Duration(seconds: 4),
  }) {
    _showCustomToast(
      context,
      message: message,
      title: title ?? 'Cảnh báo vi phạm',
      type: _NotificationType.warning,
      duration: duration,
    );
  }

  /// Hiển thị thông báo Thất bại / Lỗi (Error / Danger)
  static void showError(
    BuildContext context, {
    required String message,
    String? title,
    Duration duration = const Duration(seconds: 4),
  }) {
    _showCustomToast(
      context,
      message: message,
      title: title ?? 'Không thể thực hiện',
      type: _NotificationType.error,
      duration: duration,
    );
  }

  /// Hiển thị thông báo Thông tin (Info)
  static void showInfo(
    BuildContext context, {
    required String message,
    String? title,
    Duration duration = const Duration(seconds: 3),
  }) {
    _showCustomToast(
      context,
      message: message,
      title: title ?? 'Thông tin',
      type: _NotificationType.info,
      duration: duration,
    );
  }

  static void _showCustomToast(
    BuildContext context, {
    required String message,
    required String title,
    required _NotificationType type,
    required Duration duration,
  }) {
    // 1. Nếu bàn phím đang bật, tự động đóng bàn phím trước khi hiển thị thông báo
    FocusManager.instance.primaryFocus?.unfocus();
    FocusScope.of(context).unfocus();

    // 2. Kích hoạt Phản hồi Xúc giác (Haptic Feedback) theo loại thông báo
    switch (type) {
      case _NotificationType.success:
        HapticFeedback.mediumImpact();
        break;
      case _NotificationType.warning:
        HapticFeedback.lightImpact();
        break;
      case _NotificationType.error:
        HapticFeedback.vibrate();
        break;
      case _NotificationType.info:
        HapticFeedback.selectionClick();
        break;
    }

    // 3. Phát thông báo Trợ năng giọng đọc (TalkBack / VoiceOver) cho người khiếm thị
    final announcementText = '$title. $message';
    SemanticsService.announce(announcementText, TextDirection.ltr);

    // 4. Ẩn SnackBar cũ trước khi hiển thị SnackBar mới
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    // 5. Lấy màu sắc và icon tương ứng
    final style = _getNotificationStyle(type);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        elevation: 6,
        backgroundColor: Colors.transparent,
        duration: duration,
        // Vị trí hiển thị CỐ ĐỊNH: Nằm trên nút AI Voice một khoảng thoáng (135px)
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 135),
        padding: EdgeInsets.zero,
        content: Semantics(
          container: true,
          liveRegion: true,
          label: announcementText,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: style.backgroundColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: style.borderColor, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: style.shadowColor,
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Icon định danh dạng Badge hình tròn nổi bật
                ExcludeSemantics(
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: style.iconBgColor,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      style.icon,
                      color: style.iconColor,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                // Nội dung thông báo
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: style.titleColor,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        message,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: style.messageColor,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static _NotificationStyle _getNotificationStyle(_NotificationType type) {
    switch (type) {
      case _NotificationType.success:
        return _NotificationStyle(
          backgroundColor: const Color(0xFFF0FDF4), // Emerald siêu dịu
          borderColor: const Color(0xFF86EFAC),
          titleColor: const Color(0xFF14532D),
          messageColor: const Color(0xFF166534),
          iconBgColor: const Color(0xFFDCFCE7),
          iconColor: const Color(0xFF15803D),
          shadowColor: const Color(0x1A15803D),
          icon: Icons.check_circle_rounded,
        );

      case _NotificationType.warning:
        return _NotificationStyle(
          backgroundColor: const Color(0xFFFFFBEB), // Amber mượt vàng
          borderColor: const Color(0xFFFDE68A),
          titleColor: const Color(0xFF78350F),
          messageColor: const Color(0xFF92400E),
          iconBgColor: const Color(0xFFFEF3C7),
          iconColor: const Color(0xFFD97706),
          shadowColor: const Color(0x20D97706),
          icon: Icons.warning_amber_rounded,
        );

      case _NotificationType.error:
        return _NotificationStyle(
          backgroundColor: const Color(0xFFFFF1F2), // Rose đỏ ấm high-contrast
          borderColor: const Color(0xFFFECDD3),
          titleColor: const Color(0xFF881337),
          messageColor: const Color(0xFF9F1239),
          iconBgColor: const Color(0xFFFFE4E6),
          iconColor: const Color(0xFFE11D48),
          shadowColor: const Color(0x20E11D48),
          icon: Icons.error_outline_rounded,
        );

      case _NotificationType.info:
        return _NotificationStyle(
          backgroundColor: const Color(0xFFEFF6FF), // Blue indigo tinh tế
          borderColor: const Color(0xFFBFDBFE),
          titleColor: const Color(0xFF1E3A8A),
          messageColor: const Color(0xFF1E40AF),
          iconBgColor: const Color(0xFFDBEAFE),
          iconColor: const Color(0xFF2563EB),
          shadowColor: const Color(0x1A2563EB),
          icon: Icons.info_outline_rounded,
        );
    }
  }
}

enum _NotificationType { success, warning, error, info }

class _NotificationStyle {
  final Color backgroundColor;
  final Color borderColor;
  final Color titleColor;
  final Color messageColor;
  final Color iconBgColor;
  final Color iconColor;
  final Color shadowColor;
  final IconData icon;

  _NotificationStyle({
    required this.backgroundColor,
    required this.borderColor,
    required this.titleColor,
    required this.messageColor,
    required this.iconBgColor,
    required this.iconColor,
    required this.shadowColor,
    required this.icon,
  });
}
