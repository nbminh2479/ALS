import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/services/supabase_service.dart';
import 'app_notification.dart';

/// Hộp thoại Báo cáo Cộng đồng Thi đua Vi phạm (Chuẩn Facebook Group Reporting & Trợ năng cao cấp).
/// - Ngăn chặn tự báo cáo cộng đồng của chính mình
/// - Ngăn chặn báo cáo trùng lặp từ 1 tài khoản
/// - Tự động ghi nhận vào CSDL (bảng complaints/reports)
/// - Gửi thông báo tức thì đến Ban Quản Trị và Kiểm duyệt viên (Admin & Content Reviewer)
/// - Hỗ trợ TalkBack/VoiceOver chuẩn accessibility
class ReportCommunityDialog extends StatefulWidget {
  const ReportCommunityDialog({
    super.key,
    required this.communityId,
    required this.communityName,
    this.creatorId,
  });

  final String communityId;
  final String communityName;
  final String? creatorId;

  /// Danh sách các lý do báo cáo cộng đồng chuẩn hóa theo mô hình nhóm Facebook
  static const List<String> defaultReasons = [
    'Spam hoặc quảng cáo không phù hợp',
    'Gian lận điểm thi đua, lạm dụng hệ thống',
    'Nội dung thù ghét, xúc phạm hoặc kích động',
    'Đăng tải thông tin sai lệch, lừa đảo',
    'Quấy rối hoặc xâm phạm quyền riêng tư của thành viên',
    'Vi phạm bản quyền hoặc sở hữu trí tuệ',
    'Tên hoặc ảnh đại diện cộng đồng phản cảm, không phù hợp',
    'Lý do khác (Nhập chi tiết)',
  ];

  static List<String> Function()? activeGetReasonsHandler;
  static Future<Map<String, dynamic>> Function({int? reasonIndex, String? reasonText})? activeSubmitReportHandler;

  /// Hiển thị Modal Bottom Sheet Báo cáo Cộng đồng
  static Future<String> show(
    BuildContext context, {
    required String communityId,
    required String communityName,
    String? creatorId,
  }) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) {
      AppNotification.showInfo(
        context,
        title: 'Yêu cầu đăng nhập',
        message: 'Vui lòng đăng nhập để gửi báo cáo vi phạm cộng đồng.',
      );
      return 'unauthenticated';
    }

    if (creatorId != null && userId == creatorId) {
      AppNotification.showWarning(
        context,
        title: 'Không hợp lệ',
        message: 'Bạn không thể tự báo cáo cộng đồng do chính mình tạo ra.',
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
      builder: (modalContext) => ReportCommunityDialog(
        communityId: communityId,
        communityName: communityName,
        creatorId: creatorId,
      ),
    );

    return result ?? 'cancelled';
  }

  @override
  State<ReportCommunityDialog> createState() => _ReportCommunityDialogState();
}

class _ReportCommunityDialogState extends State<ReportCommunityDialog> {
  static const Color _primaryInk = Color(0xFF111827);
  static const Color _redDark = Color(0xFFDC2626);

  String _selectedReason = ReportCommunityDialog.defaultReasons.first;
  final TextEditingController _customNoteController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    ReportCommunityDialog.activeGetReasonsHandler = () => ReportCommunityDialog.defaultReasons;
    ReportCommunityDialog.activeSubmitReportHandler = ({reasonIndex, reasonText}) async {
      if (!mounted) return {'status': 'error'};
      String? matchedReason;
      if (reasonIndex != null && reasonIndex >= 1 && reasonIndex <= ReportCommunityDialog.defaultReasons.length) {
        matchedReason = ReportCommunityDialog.defaultReasons[reasonIndex - 1];
      } else if (reasonText != null && reasonText.isNotEmpty) {
        final q = reasonText.toLowerCase().trim();
        for (final r in ReportCommunityDialog.defaultReasons) {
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
    ReportCommunityDialog.activeGetReasonsHandler = null;
    ReportCommunityDialog.activeSubmitReportHandler = null;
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
      // 1. Kiểm tra xem người dùng đã báo cáo cộng đồng này trước đó chưa (trong bảng complaints)
      final subjectStr = 'Báo cáo cộng đồng vi phạm: ${widget.communityName}';
      final existingComplaint = await SupabaseService.client
          .from('complaints')
          .select('id')
          .eq('complainant_id', userId)
          .eq('subject', subjectStr)
          .maybeSingle();

      if (existingComplaint != null) {
        if (!mounted) return;
        Navigator.of(context).pop('already_reported');
        AppNotification.showWarning(
          context,
          title: 'Đã báo cáo trước đó',
          message: 'Bạn đã gửi báo cáo vi phạm cho cộng đồng này rồi.',
        );
        SemanticsService.announce('Bạn đã gửi báo cáo cho cộng đồng này trước đó rồi.', TextDirection.ltr);
        return;
      }

      // 2. Ghi nhận đơn báo cáo vào bảng complaints
      final descriptionText = '''[BÁO CÁO CỘNG ĐỒNG THI ĐUA]
- Cộng đồng: ${widget.communityName} (ID: ${widget.communityId})
- Chủ sở hữu/Người tạo ID: ${widget.creatorId ?? 'N/A'}
- Lý do vi phạm: $finalReason
${_customNoteController.text.trim().isNotEmpty ? '- Ghi chú chi tiết: ${_customNoteController.text.trim()}' : ''}''';

      // Lấy 1 bài học của creator hoặc cộng đồng (nếu có) để thỏa mãn ràng buộc NOT NULL của bảng complaints
      String? targetLessonId;
      if (widget.creatorId != null && widget.creatorId!.isNotEmpty) {
        try {
          final sampleLesson = await SupabaseService.client
              .from('lessons')
              .select('id')
              .eq('creator_id', widget.creatorId!)
              .limit(1)
              .maybeSingle();
          if (sampleLesson != null) {
            targetLessonId = sampleLesson['id']?.toString();
          }
        } catch (e) {
          debugPrint('[ReportCommunity] Error fetching sample lesson: $e');
        }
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
          debugPrint('[ReportCommunity] Error fetching any lesson fallback: $e');
        }
      }

      final complaintData = <String, dynamic>{
        'complainant_id': userId,
        'subject': subjectStr,
        'description': descriptionText,
        'status': 'pending',
      };
      if (targetLessonId != null) {
        complaintData['lesson_id'] = targetLessonId;
      }

      await SupabaseService.client.from('complaints').insert(complaintData);

      // 3. Đếm tổng số lượng báo cáo cho cộng đồng này
      final allReports = await SupabaseService.client
          .from('complaints')
          .select('id')
          .eq('subject', subjectStr);

      final totalReports = (allReports as List).length;
      debugPrint('[ReportCommunity] Community ${widget.communityId} (${widget.communityName}) now has $totalReports reports.');

      // 4. Gửi thông báo tức thì đến Ban Quản Trị & Kiểm duyệt viên (Admin & Content Reviewer)
      try {
        final reviewers = await SupabaseService.client
            .from('profiles')
            .select('id')
            .inFilter('role', ['admin', 'content_reviewer']);

        if (reviewers.isNotEmpty) {
          final notifPayloads = reviewers.map((r) => {
            'user_id': r['id'],
            'type': 'community_report',
            'title': '🚩 Báo cáo vi phạm cộng đồng mới',
            'body': 'Cộng đồng "${widget.communityName}" vừa nhận báo cáo: "$finalReason" (Tổng cộng: $totalReports lượt báo cáo).',
            'data': {
              'community_id': widget.communityId,
              'community_name': widget.communityName,
              'creator_id': widget.creatorId,
              'total_reports': totalReports,
              'reason': finalReason,
            },
            'is_read': false,
          }).toList();

          await SupabaseService.client.from('notifications').insert(notifPayloads);
        }
      } catch (notifAdminErr) {
        debugPrint('[ReportCommunity] Error sending report notif to admins: $notifAdminErr');
      }

      // 5. Nếu đạt ngưỡng 100 lượt báo cáo -> Tự động đóng băng/tạm khóa cộng đồng và gửi cảnh báo
      if (totalReports >= 100) {
        try {
          // a. Tự động tạm khóa cộng đồng trên CSDL
          await SupabaseService.client.from('communities').update({
            'is_frozen': true,
            'freeze_reason': 'Tự động tạm khóa do nhận đủ $totalReports lượt báo cáo vi phạm từ các thành viên.',
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          }).eq('id', widget.communityId);

          // b. Gửi thông báo đến Chủ sở hữu cộng đồng để hướng dẫn khiếu nại mở khóa
          if (widget.creatorId != null && widget.creatorId!.isNotEmpty) {
            await SupabaseService.client.from('notifications').insert({
              'user_id': widget.creatorId,
              'type': 'community_frozen',
              'title': '🔒 Cộng đồng của bạn đã bị tạm khóa',
              'body': 'Cộng đồng "${widget.communityName}" đã nhận đủ $totalReports lượt báo cáo vi phạm và tự động bị tạm khóa. Bạn có thể gửi Đơn khiếu nại để Ban Quản Trị xem xét mở khóa lại.',
              'data': {
                'community_id': widget.communityId,
                'community_name': widget.communityName,
                'total_reports': totalReports,
                'reason': 'exceeded_report_threshold',
              },
              'is_read': false,
            });
          }

          // c. Gửi thông báo khẩn cấp cho Ban Quản Trị & Reviewer
          final reviewers = await SupabaseService.client
              .from('profiles')
              .select('id')
              .inFilter('role', ['admin', 'content_reviewer']);

          if (reviewers.isNotEmpty) {
            final takedownNotifs = reviewers.map((r) => {
              'user_id': r['id'],
              'type': 'community_auto_flagged',
              'title': '🚨 Cộng đồng đã tự động bị khóa do đủ $totalReports lượt báo cáo',
              'body': 'Cộng đồng "${widget.communityName}" đã nhận đủ $totalReports lượt báo cáo vi phạm từ thành viên và đã được hệ thống tự động tạm khóa.',
              'data': {
                'community_id': widget.communityId,
                'community_name': widget.communityName,
                'creator_id': widget.creatorId,
                'total_reports': totalReports,
                'reason': 'exceeded_report_threshold',
              },
              'is_read': false,
            }).toList();

            await SupabaseService.client.from('notifications').insert(takedownNotifs);
          }
        } catch (autoFreezeErr) {
          debugPrint('[ReportCommunity] Error auto-freezing community: $autoFreezeErr');
        }
      }

      if (!mounted) return;
      Navigator.of(context).pop('reported');

      AppNotification.showSuccess(
        context,
        title: 'Đã gửi báo cáo',
        message: 'Cảm ơn bạn đã phản hồi. Ban Quản Trị sẽ kiểm tra và xử lý cộng đồng này.',
      );
      SemanticsService.announce(
        'Đã gửi báo cáo vi phạm cộng đồng thành công. Ban Quản Trị sẽ tiến hành kiểm duyệt.',
        TextDirection.ltr,
      );
    } catch (e) {
      debugPrint('[ReportCommunity] Error submitting report: $e');
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      AppNotification.showError(
        context,
        title: 'Không thể gửi báo cáo',
        message: 'Đã xảy ra lỗi khi gửi báo cáo: $e',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isOtherSelected = _selectedReason == 'Lý do khác (Nhập chi tiết)';

    return AnimatedPadding(
      padding: EdgeInsets.only(bottom: bottomInset),
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutQuad,
      child: SafeArea(
        top: false,
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.88,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Thanh kéo Drag Handle
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 6),
                  width: 40,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),

              // Tiêu đề Modal
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _redDark.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.shield_outlined, color: _redDark, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Báo cáo Cộng đồng',
                            style: GoogleFonts.lexend(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: _primaryInk,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.communityName,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey.shade600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.grey, size: 22),
                      tooltip: 'Đóng',
                      onPressed: () => Navigator.of(context).pop('cancelled'),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, thickness: 1, color: Color(0xFFE5E7EB)),

              // Nội dung cuộn: Danh sách lý do báo cáo Facebook-style
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tại sao bạn muốn báo cáo cộng đồng này?',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _primaryInk,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Báo cáo của bạn sẽ được giữ kín danh tính. Nếu phát hiện vi phạm quy chuẩn cộng đồng, nhóm này có thể bị tạm khóa hoặc gỡ bỏ.',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          color: Colors.grey.shade600,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Danh sách lựa chọn lý do vi phạm
                      ...ReportCommunityDialog.defaultReasons.map((reason) {
                        final isSelected = _selectedReason == reason;
                        return InkWell(
                          onTap: _isSubmitting
                              ? null
                              : () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _selectedReason = reason);
                                  SemanticsService.announce('Đã chọn: $reason', TextDirection.ltr);
                                },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFFFEF2F2)
                                  : Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected
                                    ? _redDark.withValues(alpha: 0.6)
                                    : Colors.grey.shade200,
                                width: isSelected ? 1.5 : 1.0,
                              ),
                            ),
                            child: Row(
                              children: [
                                Radio<String>(
                                  value: reason,
                                  groupValue: _selectedReason,
                                  activeColor: _redDark,
                                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  onChanged: _isSubmitting
                                      ? null
                                      : (val) {
                                          if (val != null) {
                                            HapticFeedback.selectionClick();
                                            setState(() => _selectedReason = val);
                                          }
                                        },
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    reason,
                                    style: GoogleFonts.inter(
                                      fontSize: 13.5,
                                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                      color: isSelected ? _redDark : _primaryInk,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),

                      // Ô nhập chi tiết nếu chọn "Lý do khác"
                      if (isOtherSelected) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Mô tả chi tiết vi phạm (tùy chọn):',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _primaryInk,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _customNoteController,
                          maxLength: 300,
                          maxLines: 3,
                          enabled: !_isSubmitting,
                          style: GoogleFonts.inter(fontSize: 13.5, color: _primaryInk),
                          decoration: InputDecoration(
                            hintText: 'Nhập thông tin chi tiết giúp Ban Quản Trị dễ dàng kiểm tra...',
                            hintStyle: GoogleFonts.inter(fontSize: 12.5, color: Colors.grey.shade400),
                            contentPadding: const EdgeInsets.all(12),
                            filled: true,
                            fillColor: Colors.grey.shade50,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: Colors.grey.shade300),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: _redDark, width: 1.5),
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: 16),

                      // Nút hành động (Hủy & Gửi báo cáo)
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _isSubmitting ? null : () => Navigator.of(context).pop('cancelled'),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 13),
                                side: BorderSide(color: Colors.grey.shade300),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              child: Text(
                                'Hủy bỏ',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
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
                              icon: _isSubmitting
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.send_rounded, size: 18, color: Colors.white),
                              label: Text(
                                _isSubmitting ? 'Đang gửi...' : 'Gửi Báo Cáo',
                                style: GoogleFonts.lexend(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _redDark,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(vertical: 13),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
