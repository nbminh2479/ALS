import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../accessibility/global_audio_controller.dart';
import '../../accessibility/system_settings_manager.dart';
import '../../core/services/supabase_service.dart';
import 'app_notification.dart';

/// Hộp thoại Báo cáo Audio Vi phạm chuẩn YouTube và Trợ năng cao cấp.
/// - Ngăn chặn báo cáo trùng lặp từ 1 tài khoản
/// - Tự động đếm số lượt báo cáo từ CSDL
/// - Tự động gỡ / ẩn bài học (is_hidden = true, is_approved = false) khi đạt ngưỡng 100 lượt báo cáo
class ReportAudioDialog extends StatefulWidget {
  const ReportAudioDialog({
    super.key,
    required this.lessonId,
    required this.lessonTitle,
  });

  final String lessonId;
  final String lessonTitle;

  /// Danh sách các lý do báo cáo chuẩn hóa
  static const List<String> defaultReasons = [
    'Xúc phạm người khiếm thị / kì thị người khuyết tật',
    'Nội dung phản cảm, đồi trụy hoặc thô tục',
    'Ngôn từ thù hằn, bạo lực hoặc đe dọa',
    'Spam, lừa đảo hoặc quảng cáo trái phép',
    'Vi phạm bản quyền âm thanh / nội dung bài giảng',
    'Thông tin sai lệch, gây hiểu lầm',
    'Lý do khác (Nhập chi tiết)',
  ];

  static List<String> Function()? activeGetReasonsHandler;
  static Future<Map<String, dynamic>> Function({int? reasonIndex, String? reasonText})? activeSubmitReportHandler;

  /// Hiển thị Modal Bottom Sheet Báo cáo Audio
  static Future<String> show(
    BuildContext context, {
    required String lessonId,
    required String lessonTitle,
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

    HapticFeedback.lightImpact();

    final result = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (modalContext) => ReportAudioDialog(
        lessonId: lessonId,
        lessonTitle: lessonTitle,
      ),
    );

    return result ?? 'cancelled';
  }

  @override
  State<ReportAudioDialog> createState() => _ReportAudioDialogState();
}

class _ReportAudioDialogState extends State<ReportAudioDialog> {
  static const Color _primaryInk = Color(0xFF111827);
  static const Color _amberDark = Color(0xFFD97706);
  static const Color _redDark = Color(0xFFDC2626);

  String _selectedReason = ReportAudioDialog.defaultReasons.first;
  final TextEditingController _customNoteController = TextEditingController();
  bool _isSubmitting = false;
  bool _wasPlayingWhenOpened = false;

  @override
  void initState() {
    super.initState();
    _wasPlayingWhenOpened = GlobalAudioController.instance.isPlaying;
    if (_wasPlayingWhenOpened) {
      GlobalAudioController.instance.pause();
    }

    ReportAudioDialog.activeGetReasonsHandler = () => ReportAudioDialog.defaultReasons;
    ReportAudioDialog.activeSubmitReportHandler = ({reasonIndex, reasonText}) async {
      if (!mounted) return {'status': 'error'};
      String? matchedReason;
      if (reasonIndex != null && reasonIndex >= 1 && reasonIndex <= ReportAudioDialog.defaultReasons.length) {
        matchedReason = ReportAudioDialog.defaultReasons[reasonIndex - 1];
      } else if (reasonText != null && reasonText.isNotEmpty) {
        final q = reasonText.toLowerCase().trim();
        for (final r in ReportAudioDialog.defaultReasons) {
          if (r.toLowerCase().contains(q) || q.contains(r.toLowerCase())) {
            matchedReason = r;
            break;
          }
        }
      }
      if (matchedReason != null) {
        setState(() {
          _selectedReason = matchedReason!;
        });
        await _submitReport();
        return {'status': 'success', 'reason': matchedReason};
      }
      return {'status': 'not_found'};
    };
  }

  @override
  void dispose() {
    ReportAudioDialog.activeGetReasonsHandler = null;
    ReportAudioDialog.activeSubmitReportHandler = null;
    _customNoteController.dispose();
    if (_wasPlayingWhenOpened) {
      _resumeAudioAfterTts();
    }
    super.dispose();
  }

  void _resumeAudioAfterTts() async {
    await Future.delayed(const Duration(milliseconds: 300));
    while (SystemSettingsManager.instance.isSpeaking) {
      await Future.delayed(const Duration(milliseconds: 200));
    }
    await Future.delayed(const Duration(milliseconds: 300));
    GlobalAudioController.instance.play();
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
      // 1. Kiểm tra xem người dùng đã báo cáo bài học này trước đó chưa
      final existing = await SupabaseService.client
          .from('reports')
          .select('id')
          .eq('reporter_id', userId)
          .eq('lesson_id', widget.lessonId)
          .maybeSingle();

      if (existing != null) {
        if (!mounted) return;
        Navigator.of(context).pop('already_reported');
        AppNotification.showWarning(
          context,
          title: 'Đã báo cáo trước đó',
          message: 'Bạn đã gửi báo cáo vi phạm cho bài học này rồi.',
        );
        SemanticsService.announce('Bạn đã gửi báo cáo cho bài học này trước đó rồi.', TextDirection.ltr);
        return;
      }

      // 2. Ghi nhận báo cáo mới vào bảng reports
      await SupabaseService.client.from('reports').insert({
        'reporter_id': userId,
        'lesson_id': widget.lessonId,
        'reason': finalReason,
        'status': 'pending',
      });

      // 3. Đếm tổng số lượng báo cáo cho bài học này
      final allReports = await SupabaseService.client
          .from('reports')
          .select('id')
          .eq('lesson_id', widget.lessonId);

      final totalReports = (allReports as List).length;
      debugPrint('[ReportAudio] Lesson ${widget.lessonId} now has $totalReports reports.');

      // 4. Gửi thông báo đến toàn bộ Ban Quản Trị & Kiểm duyệt viên (Admin & Content Reviewer)
      try {
        final reviewers = await SupabaseService.client
            .from('profiles')
            .select('id')
            .inFilter('role', ['admin', 'content_reviewer']);

        if (reviewers.isNotEmpty) {
          final notifPayloads = reviewers.map((r) => {
            'user_id': r['id'],
            'type': 'lesson_report',
            'title': '🚩 Báo cáo vi phạm bài học mới',
            'body': 'Bài học "${widget.lessonTitle}" vừa nhận báo cáo vi phạm mới: "$finalReason" (Hiện có: $totalReports lượt báo cáo).',
            'data': {
              'lesson_id': widget.lessonId,
              'total_reports': totalReports,
              'reason': finalReason,
            },
            'is_read': false,
          }).toList();

          await SupabaseService.client.from('notifications').insert(notifPayloads);
        }
      } catch (notifAdminErr) {
        debugPrint('[ReportAudio] Error sending report notif to admins: $notifAdminErr');
      }

      // 5. Nếu đạt ngưỡng 100 lượt báo cáo -> Tự động ẩn / gỡ bài học & Gửi thông báo cho chủ kênh + BQT
      if (totalReports >= 100) {
        final lessonData = await SupabaseService.client
            .from('lessons')
            .select('creator_id, title')
            .eq('id', widget.lessonId)
            .maybeSingle();

        final creatorId = lessonData?['creator_id'] as String?;
        final lessonTitle = lessonData?['title'] as String? ?? widget.lessonTitle;

        await SupabaseService.client
            .from('lessons')
            .update({
              'is_hidden': true,
              'is_approved': false,
              'rejection_reason': '[BỊ GỠ DO BÁO CÁO VI PHẠM]: Bài học đã bị gỡ khỏi nền tảng do nhận trên 100 lượt báo cáo vi phạm từ cộng đồng người nghe.',
            })
            .eq('id', widget.lessonId);

        // Gửi thông báo trực tiếp đến chủ kênh (Creator)
        if (creatorId != null && creatorId.isNotEmpty) {
          try {
            await SupabaseService.client.from('notifications').insert({
              'user_id': creatorId,
              'type': 'lesson_rejected',
              'title': '⚠️ Bài học của bạn đã bị gỡ do nhận nhiều báo cáo vi phạm',
              'body': 'Bài học "$lessonTitle" đã bị tạm thời gỡ xuống do nhận trên 100 lượt báo cáo từ cộng đồng. Bạn có thể gửi đơn khiếu nại (kháng cáo) trên hệ thống Creator Studio để Ban Quản Trị xem xét lại.',
              'data': {
                'lesson_id': widget.lessonId,
                'is_taken_down': true,
                'reason': 'exceeded_report_threshold',
              },
              'is_read': false,
            });
          } catch (notifErr) {
            debugPrint('[ReportAudio] Error sending notification to creator: $notifErr');
          }
        }

        // Gửi thông báo khẩn cấp cho Admin & Reviewer về việc bài học đã bị auto-takedown
        try {
          final reviewers = await SupabaseService.client
              .from('profiles')
              .select('id')
              .inFilter('role', ['admin', 'content_reviewer']);

          if (reviewers.isNotEmpty) {
            final takedownNotifs = reviewers.map((r) => {
              'user_id': r['id'],
              'type': 'lesson_auto_takedown',
              'title': '🚨 Bài học đã tự động bị gỡ (Đạt 100 báo cáo)',
              'body': 'Bài học "$lessonTitle" đã nhận đủ $totalReports lượt báo cáo vi phạm và hệ thống đã tự động gỡ khỏi nền tảng.',
              'data': {
                'lesson_id': widget.lessonId,
                'total_reports': totalReports,
              },
              'is_read': false,
            }).toList();

            await SupabaseService.client.from('notifications').insert(takedownNotifs);
          }
        } catch (adminTakedownErr) {
          debugPrint('[ReportAudio] Error sending takedown notif to admins: $adminTakedownErr');
        }

        debugPrint('[ReportAudio] Lesson ${widget.lessonId} auto-taken-down and all parties notified (reached $totalReports reports).');
      }

      if (!mounted) return;
      Navigator.of(context).pop('success');

      AppNotification.showSuccess(
        context,
        title: 'Đã gửi báo cáo vi phạm',
        message: 'Cảm ơn bạn đã phản hồi. Đội ngũ kiểm duyệt sẽ xử lý vi phạm sớm nhất.',
      );
      SemanticsService.announce('Đã gửi báo cáo vi phạm thành công. Cảm ơn bạn.', TextDirection.ltr);
    } catch (e) {
      debugPrint('[ReportAudio] Error submitting report: $e');
      final errStr = e.toString();
      if (errStr.contains('23505') || errStr.contains('unique constraint')) {
        if (!mounted) return;
        Navigator.of(context).pop('already_reported');
        AppNotification.showWarning(
          context,
          title: 'Đã báo cáo trước đó',
          message: 'Bạn đã gửi báo cáo vi phạm cho bài học này rồi.',
        );
      } else {
        if (!mounted) return;
        setState(() => _isSubmitting = false);
        AppNotification.showError(
          context,
          title: 'Lỗi gửi báo cáo',
          message: 'Không thể gửi báo cáo: $e',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle Bar
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Tiêu đề Modal
            Semantics(
              header: true,
              label: 'Cửa sổ báo cáo vi phạm bài học: ${widget.lessonTitle}',
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.flag_rounded,
                      color: _redDark,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Báo cáo vi phạm Audio',
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: _primaryInk,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.lessonTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: const Color(0xFF6B7280),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 10),

            Text(
              'Chọn lý do vi phạm:',
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: _primaryInk,
              ),
            ),
            const SizedBox(height: 8),

            // Danh sách các lựa chọn lý do
            ...ReportAudioDialog.defaultReasons.map((reason) {
              final isSelected = _selectedReason == reason;
              return Semantics(
                button: true,
                selected: isSelected,
                label: 'Lý do: $reason',
                hint: isSelected ? 'Đang chọn' : 'Chạm đúp để chọn',
                child: InkWell(
                  onTap: _isSubmitting
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _selectedReason = reason;
                          });
                        },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    margin: const EdgeInsets.symmetric(vertical: 2),
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFFFFFBEB) : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected ? const Color(0xFFFDE68A) : Colors.transparent,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                          color: isSelected ? _amberDark : Colors.grey.shade400,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            reason,
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                              color: isSelected ? _primaryInk : const Color(0xFF374151),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),

            // Nếu chọn Lý do khác -> Hiện ô nhập text chi tiết
            if (_selectedReason == 'Lý do khác (Nhập chi tiết)') ...[
              const SizedBox(height: 10),
              TextField(
                controller: _customNoteController,
                maxLines: 3,
                maxLength: 300,
                decoration: InputDecoration(
                  hintText: 'Nhập mô tả cụ thể về nội dung vi phạm...',
                  hintStyle: GoogleFonts.inter(fontSize: 13, color: Colors.grey.shade400),
                  filled: true,
                  fillColor: const Color(0xFFF9FAFB),
                  contentPadding: const EdgeInsets.all(12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: _amberDark, width: 1.5),
                  ),
                ),
              ),
            ],

            const SizedBox(height: 16),

            // Nút hành động Hủy & Gửi báo cáo
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isSubmitting ? null : () => Navigator.of(context).pop('cancelled'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: BorderSide(color: Colors.grey.shade300),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(
                      'Hủy',
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF4B5563),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _submitReport,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _redDark,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : Text(
                            'Gửi báo cáo',
                            style: GoogleFonts.inter(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
