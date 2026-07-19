import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../../../core/services/supabase_service.dart';
import '../../../accessibility/voice_command_controller.dart';
import '../../../core/services/voice_command_service.dart';
import '../../widgets/voice_command_overlay.dart';

class QuizScreenWidget extends StatefulWidget {
  const QuizScreenWidget({super.key, required this.lessonId});

  final String lessonId;

  @override
  State<QuizScreenWidget> createState() => _QuizScreenWidgetState();
}

class _QuizScreenWidgetState extends State<QuizScreenWidget> {
  final FlutterTts _tts = FlutterTts()..setLanguage('vi-VN')..setSpeechRate(0.5);
  late final VoiceCommandController _voiceController;

  List<dynamic> _questions = [];
  bool _loading = true;
  int _currentIndex = 0;
  int? _selectedIdx;
  int _score = 0;
  bool _finished = false;
  bool _isSavingAttempt = false;

  @override
  void initState() {
    super.initState();
    _loadQuestions();
    
    // Khởi tạo voice controller
    _voiceController = VoiceCommandController(
      context: 'quiz',
      onNavigationResult: _handleVoiceCommand,
      onError: (msg) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      },
    );
    _voiceController.startListeningForVolumeButton();
  }

  @override
  void dispose() {
    _tts.stop();
    _voiceController.dispose();
    super.dispose();
  }

  Future<void> _loadQuestions() async {
    try {
      final response = await SupabaseService.client
          .from('quiz_questions')
          .select('*')
          .eq('lesson_id', widget.lessonId)
          .order('order_index');
      
      if (!mounted) return;
      setState(() {
        _questions = response as List<dynamic>;
        _loading = false;
      });

      if (_questions.isNotEmpty) {
        _speakQuestion();
      } else {
        _tts.speak('Bài học này không có câu hỏi trắc nghiệm.');
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) Navigator.of(context).pop();
        });
      }
    } catch (e) {
      debugPrint('Error loading questions: $e');
      if (mounted) {
        setState(() {
          _loading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể tải bài trắc nghiệm: $e')),
        );
      }
    }
  }

  void _speakQuestion() {
    if (_questions.isEmpty || _currentIndex >= _questions.length) return;
    
    _tts.stop();
    final q = _questions[_currentIndex];
    final questionText = q['question_text'] as String;
    final options = List<String>.from(q['options']);
    
    String speech = 'Câu hỏi ${_currentIndex + 1}: $questionText. ';
    for (int i = 0; i < options.length; i++) {
      speech += 'Đáp án ${String.fromCharCode(65 + i)}: ${options[i]}. ';
    }
    speech += 'Chạm một lần để chọn đáp án, hoặc giữ nút âm lượng để ra lệnh giọng nói.';
    _tts.speak(speech);
  }

  void _handleVoiceCommand(VoiceNavigationResult result) {
    if (!mounted || _loading || _finished) return;

    if (result.intent == 'select_option') {
      final targetIdxStr = result.target;
      final idx = int.tryParse(targetIdxStr);
      if (idx != null && idx >= 0 && idx < 4) {
        _selectOption(idx);
      } else {
        _tts.speak('Đáp án lựa chọn không hợp lệ.');
      }
    } else if (result.intent == 'skip_question') {
      _tts.speak('Đã bỏ qua câu hỏi.');
      _nextQuestion();
    } else if (result.intent == 'repeat_question') {
      _speakQuestion();
    } else {
      _tts.speak('Không nhận dạng được câu trả lời. Vui lòng nói Chọn đáp án A, B, C hoặc D.');
    }
  }

  Future<void> _selectOption(int index) async {
    if (_selectedIdx != null || _isSavingAttempt) return;
    _tts.stop();
    
    setState(() {
      _selectedIdx = index;
      _isSavingAttempt = true;
    });

    final q = _questions[_currentIndex];
    final correctOptionIndex = (q['correct_option_index'] as num).toInt();
    final isCorrect = correctOptionIndex == index;
    final charCode = String.fromCharCode(65 + index);
    
    if (isCorrect) {
      _score++;
      _tts.speak('Đáp án $charCode là chính xác!');
    } else {
      final correctChar = String.fromCharCode(65 + correctOptionIndex);
      _tts.speak('Đáp án $charCode chưa chính xác. Đáp án đúng là $correctChar.');
    }

    // Ghi nhận nỗ lực vào database
    try {
      final userId = SupabaseService.currentUserId;
      if (userId != null) {
        await SupabaseService.client.from('quiz_attempts').insert({
          'user_id': userId,
          'question_id': q['id'],
          'lesson_id': widget.lessonId,
          'selected_option_index': index,
          'is_correct': isCorrect,
        });
      }
    } catch (e) {
      debugPrint('Error saving quiz attempt: $e');
    }

    setState(() {
      _isSavingAttempt = false;
    });

    // Chuyển sang câu hỏi mới sau 3 giây để người dùng nghe phản hồi
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        _nextQuestion();
      }
    });
  }

  void _nextQuestion() {
    setState(() {
      _selectedIdx = null;
      if (_currentIndex < _questions.length - 1) {
        _currentIndex++;
        _speakQuestion();
      } else {
        _finished = true;
        _speakResult();
      }
    });
  }

  void _speakResult() {
    _tts.stop();
    final resultText = 'Chúc mừng bạn đã hoàn thành bài kiểm tra! Bạn trả lời đúng $_score trên ${_questions.length} câu hỏi. Chạm một lần vào màn hình để quay lại bài học.';
    _tts.speak(resultText);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    Widget mainContent;
    
    if (_loading) {
      mainContent = const Scaffold(
        backgroundColor: Color(0xFF0F172A),
        body: Center(
          child: CircularProgressIndicator(color: Colors.teal),
        ),
      );
    } else if (_finished) {
      mainContent = Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        body: Semantics(
          label: 'Màn hình kết quả bài kiểm tra. Bạn trả lời đúng $_score trên ${_questions.length} câu hỏi. Nhấn một lần để quay lại.',
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              Navigator.of(context).pop();
            },
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.stars_rounded, size: 100, color: Colors.amber),
                    const SizedBox(height: 24),
                    Text(
                      'HOÀN THÀNH BÀI KIỂM TRA!',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.openSans(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Kết quả: $_score / ${_questions.length}',
                      style: GoogleFonts.openSans(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: Colors.tealAccent,
                      ),
                    ),
                    const SizedBox(height: 32),
                    Text(
                      'Chạm một lần để quay lại',
                      style: GoogleFonts.openSans(
                        fontSize: 16,
                        color: Colors.white60,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    } else {
      final q = _questions[_currentIndex];
      final questionText = q['question_text'] as String;
      final options = List<String>.from(q['options']);

      mainContent = Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        appBar: AppBar(
          title: Text('Câu hỏi ${_currentIndex + 1} / ${_questions.length}'),
          backgroundColor: const Color(0xFF1E293B),
          foregroundColor: Colors.white,
          automaticallyImplyLeading: false, // không hiển thị nút back tránh ấn nhầm
          actions: [
            IconButton(
              icon: const Icon(Icons.volume_up),
              onPressed: _speakQuestion,
              tooltip: 'Đọc lại câu hỏi',
            ),
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                _tts.stop();
                Navigator.of(context).pop();
              },
              tooltip: 'Thoát kiểm tra',
            ),
          ],
        ),
        body: Column(
          children: [
            // Nửa trên: Câu hỏi chiếm đúng 50% chiều cao
            Expanded(
              flex: 1,
              child: Container(
                padding: const EdgeInsets.all(24.0),
                color: const Color(0xFF1E293B),
                width: double.infinity,
                child: Center(
                  child: SingleChildScrollView(
                    child: Semantics(
                      label: 'Câu hỏi: $questionText',
                      child: Text(
                        questionText,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.openSans(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            
            // Nửa dưới: 4 đáp án trắc nghiệm chiếm đúng 50% chiều cao
            Expanded(
              flex: 1,
              child: Container(
                color: const Color(0xFF0F172A),
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  children: [
                    // Hàng 1
                    Expanded(
                      child: Row(
                        children: [
                          _buildOptionButton(0, options[0], Colors.indigo),
                          const SizedBox(width: 12),
                          _buildOptionButton(1, options[1], Colors.teal),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Hàng 2
                    Expanded(
                      child: Row(
                        children: [
                          _buildOptionButton(2, options[2], Colors.blueGrey),
                          const SizedBox(width: 12),
                          _buildOptionButton(3, options[3], Colors.brown),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Stack(
      children: [
        mainContent,
        ListenableBuilder(
          listenable: _voiceController,
          builder: (context, _) {
            if (_voiceController.isIdle) return const SizedBox.shrink();
            return Positioned.fill(
              child: VoiceCommandOverlay(
                controller: _voiceController,
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildOptionButton(int index, String optionText, Color baseColor) {
    final isSelected = _selectedIdx == index;
    final q = _questions[_currentIndex];
    final isCorrect = (q['correct_option_index'] as num).toInt() == index;
    
    Color btnColor = baseColor;
    if (_selectedIdx != null) {
      if (index == _selectedIdx) {
        btnColor = isCorrect ? Colors.green : Colors.red;
      } else if (isCorrect) {
        btnColor = Colors.green; // highlight đáp án đúng nếu chọn sai
      } else {
        btnColor = Colors.grey.shade800;
      }
    }

    final charCode = String.fromCharCode(65 + index);

    return Expanded(
      child: Semantics(
        label: 'Đáp án $charCode: $optionText. Chạm một lần để chọn.',
        button: true,
        selected: isSelected,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _selectOption(index),
          child: Container(
            decoration: BoxDecoration(
              color: btnColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected ? Colors.white : Colors.white10,
                width: isSelected ? 3 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                )
              ]
            ),
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.white24,
                    radius: 20,
                    child: Text(
                      charCode,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: Center(
                      child: Text(
                        optionText,
                        textAlign: TextAlign.center,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.openSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
