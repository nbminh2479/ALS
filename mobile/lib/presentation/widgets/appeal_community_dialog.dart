import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/services/supabase_service.dart';
import 'app_notification.dart';

/// Hộp thoại Khiếu nại Mở khóa Cộng đồng dành cho Chủ Cộng đồng / Tác giả
/// Khi cộng đồng bị tự động đóng băng do nhận nhiều báo cáo hoặc vi phạm quy chế.
class AppealCommunityDialog extends StatefulWidget {
  const AppealCommunityDialog({
    super.key,
    required this.communityId,
    required this.communityName,
    this.freezeReason,
  });

  final String communityId;
  final String communityName;
  final String? freezeReason;

  /// Danh sách các lý do khiếu nại mở khóa chuẩn hóa
  static const List<String> defaultReasons = [
    'Cộng đồng bị báo cáo sai sự thật / công kích ác ý',
    'Đã rà soát và loại bỏ toàn bộ nội dung / hội viên vi phạm',
    'Nội dung sinh hoạt của cộng đồng bị hiểu lầm',
    'Cam kết tuân thủ nghiêm ngặt Quy chuẩn Cộng đồng ALS',
    'Lý do khác (Nhập chi tiết)',
  ];

  /// Hiển thị Modal Bottom Sheet Khiếu nại Mở khóa Cộng đồng
  static Future<String> show(
    BuildContext context, {
    required String communityId,
    required String communityName,
    String? freezeReason,
  }) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) {
      AppNotification.showInfo(
        context,
        title: 'Yêu cầu đăng nhập',
        message: 'Vui lòng đăng nhập để gửi đơn khiếu nại.',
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
      builder: (modalContext) => AppealCommunityDialog(
        communityId: communityId,
        communityName: communityName,
        freezeReason: freezeReason,
      ),
    );

    return result ?? 'cancelled';
  }

  @override
  State<AppealCommunityDialog> createState() => _AppealCommunityDialogState();
}

class _AppealCommunityDialogState extends State<AppealCommunityDialog> {
  static const Color _primaryInk = Color(0xFF111827);
  static const Color _bluePrimary = Color(0xFF2563EB);
  static const Color _amberDark = Color(0xFFD97706);

  String _selectedReason = AppealCommunityDialog.defaultReasons.first;
  final TextEditingController _explanationController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _explanationController.dispose();
    super.dispose();
  }

  Future<void> _submitAppeal() async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) return;

    final explanationText = _explanationController.text.trim();
    if (explanationText.isEmpty && _selectedReason == 'Lý do khác (Nhập chi tiết)') {
      AppNotification.showWarning(
        context,
        title: 'Thiếu thông tin giải trình',
        message: 'Vui lòng nhập nội dung giải trình chi tiết để Ban Quản Trị xem xét.',
      );
      return;
    }

    setState(() => _isSubmitting = true);
    HapticFeedback.mediumImpact();

    try {
      final subjectStr = 'Khiếu nại mở khóa cộng đồng: ${widget.communityName}';

      // 1. Kiểm tra xem đã có đơn khiếu nại đang chờ duyệt chưa
      final existingAppeal = await SupabaseService.client
          .from('complaints')
          .select('id, status')
          .eq('complainant_id', userId)
          .eq('subject', subjectStr)
          .eq('status', 'pending')
          .maybeSingle();

      if (existingAppeal != null) {
        if (!mounted) return;
        Navigator.of(context).pop('already_appealing');
        AppNotification.showInfo(
          context,
          title: 'Đơn đang được xử lý',
          message: 'Bạn đã gửi một đơn khiếu nại mở khóa cho cộng đồng này đang chờ Ban Quản Trị xét duyệt.',
        );
        SemanticsService.announce('Đơn khiếu nại của bạn đang được Ban Quản Trị xử lý.', TextDirection.ltr);
        return;
      }

      // 2. Chuẩn bị nội dung khiếu nại
      final fullDescription = '''[ĐƠN KHIẾU NẠI MỞ KHÓA CỘNG ĐỒNG]
- Cộng đồng: ${widget.communityName} (ID: ${widget.communityId})
- Lý do bị khóa hiện tại: ${widget.freezeReason ?? "Nhận nhiều báo cáo vi phạm"}
- Lý do khiếu nại: $_selectedReason
${explanationText.isNotEmpty ? '- Nội dung giải trình & Cam kết: $explanationText' : ''}''';

      // Lấy 1 lesson_id để đảm bảo tương thích database constraint
      String? targetLessonId;
      try {
        final sampleLesson = await SupabaseService.client
            .from('lessons')
            .select('id')
            .eq('creator_id', userId)
            .limit(1)
            .maybeSingle();
        if (sampleLesson != null) {
          targetLessonId = sampleLesson['id']?.toString();
        }
      } catch (e) {
        debugPrint('[AppealCommunity] Error fetching sample lesson: $e');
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
          debugPrint('[AppealCommunity] Error fetching fallback lesson: $e');
        }
      }

      final complaintData = <String, dynamic>{
        'complainant_id': userId,
        'subject': subjectStr,
        'description': fullDescription,
        'status': 'pending',
      };
      if (targetLessonId != null) {
        complaintData['lesson_id'] = targetLessonId;
      }

      // Ghi đơn khiếu nại vào bảng complaints
      await SupabaseService.client.from('complaints').insert(complaintData);

      // 3. Gửi thông báo đến Ban Quản Trị & Content Reviewer
      try {
        final reviewers = await SupabaseService.client
            .from('profiles')
            .select('id')
            .inFilter('role', ['admin', 'content_reviewer']);

        if (reviewers.isNotEmpty) {
          final notifPayloads = reviewers.map((r) => {
            'user_id': r['id'],
            'type': 'community_appeal',
            'title': '📩 Đơn khiếu nại mở khóa cộng đồng mới',
            'body': 'Chủ cộng đồng "${widget.communityName}" vừa gửi đơn giải trình: "$_selectedReason". Vui lòng kiểm tra và xét duyệt.',
            'data': {
              'community_id': widget.communityId,
              'community_name': widget.communityName,
              'reason': _selectedReason,
            },
            'is_read': false,
          }).toList();

          await SupabaseService.client.from('notifications').insert(notifPayloads);
        }
      } catch (notifErr) {
        debugPrint('[AppealCommunity] Error sending appeal notif to admins: $notifErr');
      }

      if (!mounted) return;
      Navigator.of(context).pop('appealed');

      AppNotification.showSuccess(
        context,
        title: 'Đã gửi đơn khiếu nại',
        message: 'Đơn khiếu nại mở khóa cộng đồng đã được chuyển tới Ban Quản Trị để xem xét.',
      );
      SemanticsService.announce(
        'Đã gửi đơn khiếu nại mở khóa cộng đồng thành công. Ban Quản Trị sẽ xem xét.',
        TextDirection.ltr,
      );
    } catch (e) {
      debugPrint('[AppealCommunity] Error submitting appeal: $e');
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      AppNotification.showError(
        context,
        title: 'Không thể gửi khiếu nại',
        message: 'Đã xảy ra lỗi khi gửi đơn khiếu nại: $e',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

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
              // Drag Handle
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

              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _bluePrimary.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.assignment_turned_in_outlined, color: _bluePrimary, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Khiếu nại Mở khóa Cộng đồng',
                            style: GoogleFonts.lexend(
                              fontSize: 16.5,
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

              // Content Body
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Alert box lý do khóa hiện tại
                      if (widget.freezeReason != null && widget.freezeReason!.isNotEmpty)
                        Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFFCA5A5)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.info_outline_rounded, color: Color(0xFFDC2626), size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Lý do tạm khóa: ${widget.freezeReason}',
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    color: const Color(0xFF991B1B),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      Text(
                        'Chọn lý do giải trình & khiếu nại:',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _primaryInk,
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Danh sách lý do khiếu nại
                      ...AppealCommunityDialog.defaultReasons.map((reason) {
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
                                  ? const Color(0xFFEFF6FF)
                                  : Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected
                                    ? _bluePrimary.withValues(alpha: 0.6)
                                    : Colors.grey.shade200,
                                width: isSelected ? 1.5 : 1.0,
                              ),
                            ),
                            child: Row(
                              children: [
                                Radio<String>(
                                  value: reason,
                                  groupValue: _selectedReason,
                                  activeColor: _bluePrimary,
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
                                      color: isSelected ? _bluePrimary : _primaryInk,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),

                      const SizedBox(height: 10),
                      Text(
                        'Nội dung giải trình chi tiết & kế hoạch quản lý:',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _primaryInk,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _explanationController,
                        maxLength: 500,
                        maxLines: 3,
                        enabled: !_isSubmitting,
                        style: GoogleFonts.inter(fontSize: 13.5, color: _primaryInk),
                        decoration: InputDecoration(
                          hintText: 'Nhập nội dung giải trình, các biện pháp đã khắc phục để Ban Quản Trị xem xét mở khóa...',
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
                            borderSide: const BorderSide(color: _bluePrimary, width: 1.5),
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Action Buttons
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
                              onPressed: _isSubmitting ? null : _submitAppeal,
                              icon: _isSubmitting
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.send_rounded, size: 18, color: Colors.white),
                              label: Text(
                                _isSubmitting ? 'Đang gửi...' : 'Gửi Khiếu Nại',
                                style: GoogleFonts.lexend(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _bluePrimary,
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
