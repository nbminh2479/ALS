import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/services/supabase_service.dart';
import 'app_notification.dart';

/// Hộp thoại Báo cáo Kênh Tác giả Vi phạm chuẩn YouTube Studio & Trợ năng cao cấp.
/// - Ngăn chặn tự báo cáo kênh của chính mình
/// - Ngăn chặn báo cáo trùng lặp từ 1 tài khoản
/// - Tự động ghi nhận vào CSDL (bảng complaints/reports)
/// - Gửi thông báo tức thì đến Ban Quản Trị và Kiểm duyệt viên (Admin & Content Reviewer)
class ReportChannelDialog extends StatefulWidget {
  const ReportChannelDialog({
    super.key,
    required this.creatorId,
    required this.creatorName,
    this.creatorAvatarUrl,
  });

  final String creatorId;
  final String creatorName;
  final String? creatorAvatarUrl;

  /// Danh sách các lý do báo cáo kênh tác giả chuẩn hóa
  static const List<String> defaultReasons = [
    'Mạo danh người khác hoặc tổ chức chính thống',
    'Kỳ thị, xúc phạm người khiếm thị hoặc khuyết tật',
    'Đăng tải nội dung quấy rối, đe dọa hoặc thù hận',
    'Spam, lừa đảo, phát tán cờ bạc hoặc mã độc',
    'Vi phạm bản quyền quy mô lớn trên toàn kênh',
    'Nội dung đồi trụy, phản cảm, trái thuần phong mỹ tục',
    'Lý do khác (Nhập chi tiết)',
  ];

  /// Hiển thị Modal Bottom Sheet Báo cáo Kênh Tác giả
  static Future<String> show(
    BuildContext context, {
    required String creatorId,
    required String creatorName,
    String? creatorAvatarUrl,
  }) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) {
      AppNotification.showInfo(
        context,
        title: 'Yêu cầu đăng nhập',
        message: 'Vui lòng đăng nhập để gửi báo cáo vi phạm.',
      );
      return 'unauthenticated';
    }

    if (userId == creatorId) {
      AppNotification.showWarning(
        context,
        title: 'Không hợp lệ',
        message: 'Bạn không thể tự báo cáo kênh của chính mình.',
      );
      return 'self_report';
    }

    HapticFeedback.lightImpact();

    final result = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (modalContext) => ReportChannelDialog(
        creatorId: creatorId,
        creatorName: creatorName,
        creatorAvatarUrl: creatorAvatarUrl,
      ),
    );

    return result ?? 'cancelled';
  }

  @override
  State<ReportChannelDialog> createState() => _ReportChannelDialogState();
}

class _ReportChannelDialogState extends State<ReportChannelDialog> {
  static const Color _primaryInk = Color(0xFF111827);
  static const Color _redDark = Color(0xFFDC2626);

  String _selectedReason = ReportChannelDialog.defaultReasons.first;
  final TextEditingController _customNoteController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _customNoteController.dispose();
    super.dispose();
  }

  Future<void> _submitReport() async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) return;

    final isOther = _selectedReason == 'Lý do khác (Nhập chi tiết)';
    final finalReason = isOther
        ? (_customNoteController.text.trim().isNotEmpty
            ? 'Lý do khác: ${_customNoteController.text.trim()}'
            : 'Lý do khác (Người dùng không ghi chú)')
        : _selectedReason;

    setState(() => _isSubmitting = true);
    HapticFeedback.mediumImpact();

    try {
      // 1. Kiểm tra xem người dùng đã báo cáo kênh này trước đó chưa (trong bảng complaints)
      final existingComplaint = await SupabaseService.client
          .from('complaints')
          .select('id')
          .eq('complainant_id', userId)
          .eq('subject', 'Báo cáo kênh vi phạm: ${widget.creatorName}')
          .maybeSingle();

      if (existingComplaint != null) {
        if (!mounted) return;
        Navigator.of(context).pop('already_reported');
        AppNotification.showWarning(
          context,
          title: 'Đã báo cáo trước đó',
          message: 'Bạn đã gửi báo cáo vi phạm cho kênh này rồi.',
        );
        SemanticsService.announce('Bạn đã gửi báo cáo cho kênh này trước đó rồi.', TextDirection.ltr);
        return;
      }

      // 2. Ghi nhận đơn báo cáo vào bảng complaints
      final descriptionText = '''[BÁO CÁO KÊNH TÁC GIẢ]
- Kênh: ${widget.creatorName} (ID: ${widget.creatorId})
- Lý do vi phạm: $finalReason
${_customNoteController.text.trim().isNotEmpty ? '- Ghi chú chi tiết: ${_customNoteController.text.trim()}' : ''}''';

      // Lấy 1 bài học của creator (nếu có) để thỏa mãn ràng buộc FK/NOT NULL của bảng complaints
      String? targetLessonId;
      try {
        final sampleLesson = await SupabaseService.client
            .from('lessons')
            .select('id')
            .eq('creator_id', widget.creatorId)
            .limit(1)
            .maybeSingle();
        if (sampleLesson != null) {
          targetLessonId = sampleLesson['id']?.toString();
        }
      } catch (e) {
        debugPrint('[ReportChannel] Error fetching sample lesson: $e');
      }

      if (targetLessonId == null) {
        try {
          final anyLesson = await SupabaseService.client
              .from('lessons')
              .select('id')
              .limit(1)
              .maybeSingle();
          if (anyLesson != null) {
            targetLessonId = anyLesson['id']?.toString();
          }
        } catch (e) {
          debugPrint('[ReportChannel] Error fetching any lesson fallback: $e');
        }
      }

      final complaintData = <String, dynamic>{
        'complainant_id': userId,
        'subject': 'Báo cáo kênh vi phạm: ${widget.creatorName}',
        'description': descriptionText,
        'status': 'pending',
      };
      if (targetLessonId != null) {
        complaintData['lesson_id'] = targetLessonId;
      }

      await SupabaseService.client.from('complaints').insert(complaintData);

      // 3. Đếm tổng số lượng báo cáo cho kênh này
      final allReports = await SupabaseService.client
          .from('complaints')
          .select('id')
          .eq('subject', 'Báo cáo kênh vi phạm: ${widget.creatorName}');

      final totalReports = (allReports as List).length;
      debugPrint('[ReportChannel] Channel ${widget.creatorId} (${widget.creatorName}) now has $totalReports reports.');

      // 4. Gửi thông báo tức thì đến Ban Quản Trị & Kiểm duyệt viên (Admin & Content Reviewer)
      try {
        final reviewers = await SupabaseService.client
            .from('profiles')
            .select('id')
            .inFilter('role', ['admin', 'content_reviewer']);

        if (reviewers.isNotEmpty) {
          final notifPayloads = reviewers.map((r) => {
            'user_id': r['id'],
            'type': 'channel_report',
            'title': '🚩 Báo cáo vi phạm kênh tác giả mới',
            'body': 'Kênh "${widget.creatorName}" vừa nhận báo cáo vi phạm: "$finalReason" (Tổng cộng: $totalReports lượt báo cáo).',
            'data': {
              'creator_id': widget.creatorId,
              'creator_name': widget.creatorName,
              'total_reports': totalReports,
              'reason': finalReason,
            },
            'is_read': false,
          }).toList();

          await SupabaseService.client.from('notifications').insert(notifPayloads);
        }
      } catch (notifAdminErr) {
        debugPrint('[ReportChannel] Error sending report notif to admins: $notifAdminErr');
      }

      // 5. Nếu đạt ngưỡng 100 lượt báo cáo -> Gửi cảnh báo khẩn cấp cho Admin
      if (totalReports >= 100) {
        try {
          final reviewers = await SupabaseService.client
              .from('profiles')
              .select('id')
              .inFilter('role', ['admin', 'content_reviewer']);

          if (reviewers.isNotEmpty) {
            final takedownNotifs = reviewers.map((r) => {
              'user_id': r['id'],
              'type': 'channel_auto_flagged',
              'title': '🚨 Kênh tác giả bị báo cáo vi phạm nghiêm trọng (100 lượt)',
              'body': 'Kênh "${widget.creatorName}" đã nhận đủ $totalReports lượt báo cáo vi phạm từ cộng đồng. Vui lòng vào trang Quản lý Người dùng / Báo cáo để xử lý.',
              'data': {
                'creator_id': widget.creatorId,
                'creator_name': widget.creatorName,
                'total_reports': totalReports,
              },
              'is_read': false,
            }).toList();

            await SupabaseService.client.from('notifications').insert(takedownNotifs);
          }
        } catch (adminTakedownErr) {
          debugPrint('[ReportChannel] Error sending urgent notif to admins: $adminTakedownErr');
        }
      }

      if (!mounted) return;
      Navigator.of(context).pop('success');

      AppNotification.showSuccess(
        context,
        title: 'Đã gửi báo cáo kênh',
        message: 'Cảm ơn bạn đã phản hồi. Đội ngũ kiểm duyệt sẽ kiểm tra kênh tác giả sớm nhất.',
      );
      SemanticsService.announce('Đã gửi báo cáo kênh tác giả thành công. Cảm ơn bạn.', TextDirection.ltr);
    } catch (e) {
      debugPrint('[ReportChannel] Error submitting report: $e');
      if (!mounted) return;
      Navigator.of(context).pop('error');
      AppNotification.showError(
        context,
        title: 'Không thể gửi báo cáo',
        message: 'Đã xảy ra lỗi khi gửi báo cáo: $e',
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Thanh kéo Drag Handle
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 6),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Header Tiêu đề
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _redDark.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.flag_rounded, color: _redDark, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Báo cáo kênh tác giả',
                            style: GoogleFonts.lexend(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: _primaryInk,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.creatorName,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.grey),
                      onPressed: () => Navigator.of(context).pop('cancelled'),
                      tooltip: 'Đóng',
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              // Danh sách các lý do vi phạm
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  children: [
                    Text(
                      'Chọn lý do bạn muốn báo cáo kênh này:',
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade800,
                      ),
                    ),
                    const SizedBox(height: 8),

                    ...ReportChannelDialog.defaultReasons.map((reason) {
                      final isSelected = _selectedReason == reason;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedReason = reason);
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: isSelected ? const Color(0xFFFEF2F2) : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected ? _redDark : Colors.grey.shade200,
                                width: isSelected ? 1.5 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Radio<String>(
                                  value: reason,
                                  groupValue: _selectedReason,
                                  activeColor: _redDark,
                                  onChanged: (val) {
                                    if (val != null) {
                                      setState(() => _selectedReason = val);
                                    }
                                  },
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    reason,
                                    style: GoogleFonts.inter(
                                      fontSize: 13.5,
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                      color: isSelected ? _redDark : _primaryInk,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),

                    // Ô nhập ghi chú chi tiết nếu chọn "Lý do khác" hoặc bổ sung
                    if (_selectedReason == 'Lý do khác (Nhập chi tiết)') ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: _customNoteController,
                        maxLines: 3,
                        maxLength: 300,
                        style: GoogleFonts.inter(fontSize: 13),
                        decoration: InputDecoration(
                          hintText: 'Mô tả cụ thể hành vi vi phạm của kênh tác giả này...',
                          hintStyle: GoogleFonts.inter(fontSize: 12.5, color: Colors.grey.shade400),
                          filled: true,
                          fillColor: Colors.grey.shade50,
                          contentPadding: const EdgeInsets.all(12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: _redDark, width: 1.5),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const Divider(height: 1),

              // Nút hành động Gửi & Hủy
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isSubmitting ? null : () => Navigator.of(context).pop('cancelled'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          side: BorderSide(color: Colors.grey.shade300),
                        ),
                        child: Text(
                          'Hủy',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: _isSubmitting ? null : _submitReport,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _redDark,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          elevation: 0,
                        ),
                        icon: _isSubmitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            : const Icon(Icons.send_rounded, size: 18),
                        label: Text(
                          _isSubmitting ? 'Đang gửi...' : 'Gửi báo cáo',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
