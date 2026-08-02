import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../accessibility/voice_command_controller.dart';

/// Overlay hiển thị trạng thái voice command (listening / processing) với phong cách
/// thiết kế Glassmorphism và hiệu ứng sóng âm sành điệu như Siri/Gemini Live.
class VoiceCommandOverlay extends StatelessWidget {
  const VoiceCommandOverlay({
    super.key,
    required this.controller,
  });

  final VoiceCommandController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (controller.isIdle) return const SizedBox.shrink();

        return _VoiceOverlayContent(
          state: controller.state,
          onCancel: controller.cancel,
        );
      },
    );
  }
}

class _VoiceOverlayContent extends StatefulWidget {
  const _VoiceOverlayContent({
    required this.state,
    required this.onCancel,
  });

  final VoiceCommandState state;
  final VoidCallback onCancel;

  @override
  State<_VoiceOverlayContent> createState() => _VoiceOverlayContentState();
}

class _VoiceOverlayContentState extends State<_VoiceOverlayContent>
    with TickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final AnimationController _waveController;
  late final AnimationController _slideController;
  late final AnimationController _progressController;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat();

    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();

    if (widget.state == VoiceCommandState.listening) {
      _slideController.forward();
    }
  }

  @override
  void didUpdateWidget(covariant _VoiceOverlayContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state == VoiceCommandState.listening) {
      _slideController.forward();
    } else {
      _slideController.reverse();
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _waveController.dispose();
    _slideController.dispose();
    _progressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isListening = widget.state == VoiceCommandState.listening;
    final isProcessing = widget.state == VoiceCommandState.processing;

    return ExcludeSemantics(
      excluding: isListening,
      child: Semantics(
        container: true,
        liveRegion: isProcessing,
        label: isProcessing ? 'Đang xử lý lệnh giọng nói' : '',
        child: Stack(
        children: [
          // 1. Phông nền mờ ảo (Chỉ hiện khi đang lắng nghe)
          AnimatedBuilder(
            animation: _slideController,
            builder: (context, child) {
              final value = _slideController.value;
              if (value == 0) return const SizedBox.shrink();
              return Positioned.fill(
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(
                      sigmaX: 10.0 * value,
                      sigmaY: 10.0 * value,
                    ),
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.35 * value),
                    ),
                  ),
                ),
              );
            },
          ),

          // 2. Bảng điều khiển Glassmorphism trượt lên từ đáy
          AnimatedBuilder(
            animation: _slideController,
            builder: (context, child) {
              final value = _slideController.value;
              final bottomPadding = MediaQuery.of(context).padding.bottom;
              final panelHeight = 280.0 + bottomPadding;
              final offset = (1.0 - value) * panelHeight;

              return Positioned(
                left: 0,
                right: 0,
                bottom: -offset,
                height: panelHeight,
                child: child!,
              );
            },
            child: _buildBottomPanel(),
          ),

          // 3. Thanh tiến trình chạy LED neon sang xịn mịn dưới đáy khi đang xử lý
          if (isProcessing)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 6,
              child: _buildProgressBar(),
            ),
        ],
      ),
    ),
  );
  }

  Widget _buildBottomPanel() {
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0C0A1C).withValues(alpha: 0.85), // Nền không gian tối cao cấp
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        border: Border(
          top: BorderSide(
            color: Colors.white.withValues(alpha: 0.12),
            width: 1.5,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Padding(
            padding: EdgeInsets.fromLTRB(24, 16, 24, 16 + bottomPadding),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Thanh kéo trang trí
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),

                // Biểu tượng Mic và vòng sóng âm tuyệt đẹp ở giữa
                Expanded(
                  child: Center(
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Hiệu ứng sóng âm chuyển động đa sắc
                        Positioned.fill(
                          child: AnimatedBuilder(
                            animation: _waveController,
                            builder: (context, _) {
                              return RepaintBoundary(
                                child: CustomPaint(
                                  painter: VoiceWavePainter(
                                    phase: _waveController.value * 2 * math.pi,
                                    color: const Color(0xFFFACC15),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),

                        // Nút Mic phát sáng ở trung tâm
                        _buildMicButton(),
                      ],
                    ),
                  ),
                ),

                // Trạng thái và gợi ý hành động (Ẩn hoàn toàn khỏi TalkBack để tránh đọc đè khi bật Mic AI)
                const ExcludeSemantics(
                  child: Text(
                    'Đang lắng nghe...',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                ExcludeSemantics(
                  child: Text(
                    'Hãy nói lệnh của bạn',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Nút Hủy phong cách tối giản có viền phát sáng nhẹ
                Semantics(
                  button: true,
                  label: 'Hủy lệnh giọng nói',
                  child: SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: TextButton.icon(
                      onPressed: widget.onCancel,
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: Color(0xFFFF4B4B),
                      ),
                      label: const Text(
                        'Hủy bỏ',
                        style: TextStyle(
                          color: Color(0xFFFF4B4B),
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        backgroundColor: const Color(0xFFFF4B4B).withValues(alpha: 0.12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMicButton() {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        final pulse = _pulseController.value;
        final scale = 1.0 + (pulse * 0.1);

        return Transform.scale(
          scale: scale,
          child: Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFFACC15),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFACC15).withValues(alpha: 0.3 * (1.0 - pulse)),
                  blurRadius: 12,
                  spreadRadius: 2.0 + (pulse * 4.0),
                ),
              ],
            ),
            child: const Icon(
              Icons.mic_rounded,
              size: 34,
              color: Color(0xFF111827),
            ),
          ),
        );
      },
    );
  }

  Widget _buildProgressBar() {
    return const RepaintBoundary(
      child: LinearProgressIndicator(
        color: Color(0xFFFACC15),
        backgroundColor: Color(0xFFECEFF1),
      ),
    );
  }
}

/// CustomPainter tạo hiệu ứng sóng âm tối giản (Ripple Effect) phong cách Spotify/YouTube
class VoiceWavePainter extends CustomPainter {
  VoiceWavePainter({
    required this.phase,
    required this.color,
  });

  final double phase;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final center = Offset(width / 2, height / 2);
    final maxRadius = math.min(width, height) / 2;

    final paint = Paint()
      ..style = PaintingStyle.fill;

    // Vẽ 3 vòng tròn đồng tâm khuếch tán ra ngoài (Ripple Effect)
    for (int i = 0; i < 3; i++) {
      final double t = (phase / (2 * math.pi) + i / 3.0) % 1.0;
      final double radius = maxRadius * t;
      final double opacity = (1.0 - t) * 0.25;

      paint.color = color.withValues(alpha: opacity);
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant VoiceWavePainter oldDelegate) {
    return oldDelegate.phase != phase || oldDelegate.color != color;
  }
}
