import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../accessibility/app_context_collector.dart';
import '../../accessibility/system_settings_manager.dart';
import '../../data/models/quiz_question_model.dart';

class InteractiveQuizDialog extends StatefulWidget {
  const InteractiveQuizDialog({
    super.key,
    required this.question,
    required this.currentPositionSeconds,
    required this.onSubmitted,
    required this.onSkipped,
    this.allowSkip = false,
  });

  final QuizQuestionModel question;
  final int currentPositionSeconds;
  final Function(int selectedIndex, bool isCorrect) onSubmitted;
  final VoidCallback onSkipped;
  final bool allowSkip;

  static void Function(int optionIndex)? activeQuizOptionHandler;
  static VoidCallback? activeQuizReadHandler;
  static VoidCallback? activeQuizSkipHandler;

  @override
  State<InteractiveQuizDialog> createState() => _InteractiveQuizDialogState();
}

class _InteractiveQuizDialogState extends State<InteractiveQuizDialog> {
  int? _selectedIndex;
  bool _isAnswered = false;
  bool _isCorrect = false;

  Timer? _autoSkipTimer;
  int _autoSkipCountdown = 30;

  static const Color _yellowAccent = Color(0xFFFACC15);
  static const Color _amberDark = Color(0xFFD97706);
  static const Color _textDark = Color(0xFF111827);

  @override
  void initState() {
    super.initState();
    InteractiveQuizDialog.activeQuizOptionHandler = (int idx) {
      if (mounted && idx >= 0 && idx < widget.question.options.length) {
        _handleOptionTap(idx);
      }
    };
    InteractiveQuizDialog.activeQuizReadHandler = () {
      if (mounted) {
        _loadSettingsAndSpeak();
      }
    };
    InteractiveQuizDialog.activeQuizSkipHandler = () {
      if (mounted) {
        _handleSkip();
      }
    };
    _syncQuizContext();
    _loadSettingsAndSpeak();
  }

  void _syncQuizContext() {
    final prefixLabels = ['A', 'B', 'C', 'D', 'E', 'F'];
    final optionsList = <Map<String, String>>[];
    for (int i = 0; i < widget.question.options.length; i++) {
      final prefix = i < prefixLabels.length ? prefixLabels[i] : '${i + 1}';
      optionsList.add({
        'prefix': prefix,
        'text': widget.question.options[i],
      });
    }

    AppContextCollector.instance.setActiveQuiz({
      'questionText': widget.question.questionText,
      'options': optionsList,
      'allowSkip': widget.allowSkip,
      'autoSkipCountdown': _autoSkipCountdown,
      'isAnswered': _isAnswered,
      'isCorrect': _isCorrect,
    });
  }

  @override
  void dispose() {
    InteractiveQuizDialog.activeQuizOptionHandler = null;
    InteractiveQuizDialog.activeQuizReadHandler = null;
    InteractiveQuizDialog.activeQuizSkipHandler = null;
    AppContextCollector.instance.setActiveQuiz(null);
    _autoSkipTimer?.cancel();
    SystemSettingsManager.instance.stop();
    super.dispose();
  }

  Future<void> _loadSettingsAndSpeak() async {
    if (SystemSettingsManager.instance.isAiVoiceEnabled) {
      final StringBuffer sb = StringBuffer();
      sb.write('Câu hỏi: ${widget.question.questionText}. Các đáp án: ');
      final prefixLabels = ['A', 'B', 'C', 'D', 'E', 'F'];
      for (int i = 0; i < widget.question.options.length; i++) {
        final prefix = i < prefixLabels.length ? prefixLabels[i] : '${i + 1}';
        sb.write('Đáp án $prefix: ${widget.question.options[i]}. ');
      }

      if (widget.allowSkip) {
        sb.write('Bạn có thể chọn 1 đáp án hoặc nhấn bỏ qua.');
      } else {
        sb.write('Đây là câu hỏi bắt buộc, vui lòng chọn 1 đáp án để tiếp tục nghe bài học.');
      }

      await SystemSettingsManager.instance.speak(sb.toString());
    } else {
      // Nếu tắt giọng đọc AI riêng, sử dụng thông báo Semantics trợ năng mặc định
      final skipHint = widget.allowSkip
          ? 'Bạn có thể chọn 1 đáp án hoặc bấm bỏ qua.'
          : 'Đây là câu hỏi bắt buộc, vui lòng chọn 1 đáp án để tiếp tục nghe bài học.';

      SemanticsService.announce(
        'Có câu hỏi kiểm tra: ${widget.question.questionText}. $skipHint',
        TextDirection.ltr,
      );
    }

    // Bắt đầu đếm ngược tự động bỏ qua sau 30s nếu allowSkip = true
    if (widget.allowSkip) {
      _startAutoSkipTimer();
    }
  }

  void _startAutoSkipTimer() {
    _autoSkipTimer?.cancel();
    _autoSkipCountdown = 30;
    _autoSkipTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_isAnswered) {
        timer.cancel();
        return;
      }
      setState(() {
        _autoSkipCountdown--;
      });
      if (_autoSkipCountdown <= 0) {
        timer.cancel();
        _handleSkip();
      }
    });
  }

  void _handleOptionTap(int index) async {
    if (_isAnswered) return;

    _autoSkipTimer?.cancel();
    final correctIdx = widget.question.correctOptionIndex;
    final isCorrect = index == correctIdx;

    setState(() {
      _selectedIndex = index;
      _isAnswered = true;
      _isCorrect = isCorrect;
    });

    final correctText = widget.question.options.length > correctIdx
        ? widget.question.options[correctIdx]
        : '';

    final String resultSpeech = isCorrect
        ? 'Chính xác!'
        : 'Chưa chính xác. Đáp án đúng là $correctText.';

    if (SystemSettingsManager.instance.isAiVoiceEnabled) {
      await SystemSettingsManager.instance.speak(resultSpeech);
    } else {
      SemanticsService.announce(resultSpeech, TextDirection.ltr);
    }

    if (isCorrect) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.vibrate();
    }

    widget.onSubmitted(index, isCorrect);

    // Chờ 1.5 giây để học viên nghe xong phản hồi rồi chuyển tiếp
    Timer(const Duration(milliseconds: 1500), () {
      if (mounted) {
        Navigator.of(context).pop();
      }
    });
  }

  void _handleSkip() async {
    if (!widget.allowSkip) return;

    _autoSkipTimer?.cancel();
    HapticFeedback.mediumImpact();

    if (SystemSettingsManager.instance.isAiVoiceEnabled) {
      await SystemSettingsManager.instance.speak('Đã bỏ qua câu hỏi kiểm tra.');
    } else {
      SemanticsService.announce(
        'Đã bỏ qua câu hỏi kiểm tra.',
        TextDirection.ltr,
      );
    }

    widget.onSkipped();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final options = widget.question.options;
    final prefixLabels = ['A', 'B', 'C', 'D', 'E', 'F'];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && widget.allowSkip) {
          _handleSkip();
        }
      },
      child: Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: _yellowAccent, width: 3.5),
        ),
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header: Tiêu đề & Nút Bỏ qua (chỉ khi allowSkip = true)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Semantics(
                    header: true,
                    container: true,
                    label: 'Câu hỏi kiểm tra bài học: ${widget.question.questionText}',
                    hint: widget.allowSkip ? 'Có thể bỏ qua câu hỏi này' : 'Đây là câu hỏi bắt buộc',
                    child: Row(
                      children: [
                        const Icon(Icons.help_outline_rounded, color: _amberDark, size: 24),
                        const SizedBox(width: 8),
                        Text(
                          'Câu hỏi kiểm tra',
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: _amberDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.allowSkip)
                    Semantics(
                      button: true,
                      label: 'Bỏ qua câu hỏi ($_autoSkipCountdown giây)',
                      child: TextButton.icon(
                        onPressed: _handleSkip,
                        icon: const Icon(Icons.close_rounded, color: Colors.grey, size: 20),
                        label: Text(
                          'Bỏ qua ($_autoSkipCountdown s)',
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // Nội dung câu hỏi HIỂN THỊ ĐẦY ĐỦ NỘI DUNG (Không bị cắt bớt ...)
              Semantics(
                header: true,
                label: 'Nội dung câu hỏi: ${widget.question.questionText}',
                child: Text(
                  widget.question.questionText,
                  softWrap: true,
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: _textDark,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Danh sách các lựa chọn đáp án (Chạm trực tiếp vào để chọn)
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: options.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final optionText = options[index];
                  final prefix = index < prefixLabels.length ? prefixLabels[index] : '${index + 1}';
                  final isSelected = _selectedIndex == index;

                  Color bgColor = Colors.grey.shade100;
                  Color borderColor = Colors.grey.shade300;
                  Color textColor = _textDark;

                  if (_isAnswered) {
                    if (index == widget.question.correctOptionIndex) {
                      bgColor = const Color(0xFFDCFCE7);
                      borderColor = const Color(0xFF16A34A);
                      textColor = const Color(0xFF15803D);
                    } else if (isSelected && !_isCorrect) {
                      bgColor = const Color(0xFFFEE2E2);
                      borderColor = const Color(0xFFDC2626);
                      textColor = const Color(0xFFB91C1C);
                    }
                  }

                  return Semantics(
                    button: true,
                    selected: isSelected,
                    label: 'Đáp án $prefix: $optionText',
                    hint: 'Chạm 1 lần hoặc chạm đúp để chọn ngay đáp án $prefix',
                    child: InkWell(
                      onTap: () => _handleOptionTap(index),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 56),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: bgColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected ? borderColor : Colors.grey.shade300,
                            width: isSelected ? 2.5 : 1.5,
                          ),
                          boxShadow: [
                            if (isSelected)
                              BoxShadow(
                                color: borderColor.withOpacity(0.2),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                          ],
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isSelected ? borderColor : Colors.grey.shade300,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                prefix,
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.bold,
                                  color: isSelected ? Colors.white : _textDark,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  optionText,
                                  softWrap: true,
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                    color: textColor,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
