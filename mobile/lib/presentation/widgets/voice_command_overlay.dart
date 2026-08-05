import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../accessibility/voice_command_controller.dart';

/// Overlay hiển thị trạng thái voice command (listening / processing)
/// Cập nhật giao diện: Làm mờ nền bên ngoài (BackdropFilter), tăng kích thước chữ,
/// sóng âm hiển thị dạng các dấu chấm tròn khi yên tĩnh và kéo dài thành thanh nhấp nhô khi nói.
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
          soundLevel: controller.soundLevel,
          onCancel: controller.cancel,
        );
      },
    );
  }
}

class _VoiceOverlayContent extends StatefulWidget {
  const _VoiceOverlayContent({
    required this.state,
    required this.soundLevel,
    required this.onCancel,
  });

  final VoiceCommandState state;
  final double soundLevel;
  final VoidCallback onCancel;

  @override
  State<_VoiceOverlayContent> createState() => _VoiceOverlayContentState();
}

class _VoiceOverlayContentState extends State<_VoiceOverlayContent>
    with TickerProviderStateMixin {
  late final AnimationController _slideController;

  @override
  void initState() {
    super.initState();

    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );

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
    _slideController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isListening = widget.state == VoiceCommandState.listening;
    final isProcessing = widget.state == VoiceCommandState.processing;

    return Material(
      color: Colors.transparent,
      child: ExcludeSemantics(
        excluding: isListening,
        child: Semantics(
          container: true,
          liveRegion: isProcessing,
          label: isProcessing ? 'Đang xử lý lệnh giọng nói' : '',
          child: Stack(
            children: [
              // 1. Phông nền tối mờ kính mờ (BackdropFilter) cho toàn bộ màn hình bên ngoài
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
                          color: Colors.black.withValues(alpha: 0.5 * value),
                        ),
                      ),
                    ),
                  );
                },
              ),

              // 2. Bảng điều khiển trượt lên từ đáy
              AnimatedBuilder(
                animation: _slideController,
                builder: (context, child) {
                  final value = _slideController.value;
                  final bottomPadding = MediaQuery.of(context).padding.bottom;
                  final panelHeight = 290.0 + bottomPadding;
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

              // 3. Thanh tiến trình chạy dưới đáy khi đang xử lý
              if (isProcessing)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 5,
                  child: const LinearProgressIndicator(
                    color: Color(0xFFFACC15),
                    backgroundColor: Color(0xFF1E1B3A),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomPanel() {
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF11101D),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(
            color: Colors.white.withValues(alpha: 0.15),
            width: 1.2,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.6),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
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
                    color: Colors.white.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),

                // Dãy Sóng Âm (Audio Waveform) với chiều dài bằng nút Hủy bỏ
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Center(
                      child: AudioWaveformVisualizer(
                        soundLevel: widget.soundLevel,
                      ),
                    ),
                  ),
                ),

                // Trạng thái và gợi ý hành động với chữ lớn rõ ràng
                const ExcludeSemantics(
                  child: Text(
                    'Đang lắng nghe...',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      decoration: TextDecoration.none,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                const ExcludeSemantics(
                  child: Text(
                    'Hãy nói lệnh của bạn',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xCCFFFFFF),
                      fontSize: 16,
                      fontWeight: FontWeight.w400,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // Nút Hủy bỏ với kích thước chữ lớn và không có icon ✕
                Semantics(
                  button: true,
                  label: 'Hủy lệnh giọng nói',
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: TextButton(
                      onPressed: widget.onCancel,
                      style: TextButton.styleFrom(
                        backgroundColor: const Color(0xFFFF4B4B).withValues(alpha: 0.18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        'Hủy bỏ',
                        style: TextStyle(
                          color: Color(0xFFFF4B4B),
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          decoration: TextDecoration.none,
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
}

/// Dynamic Audio Waveform Visualizer Widget
/// Khi không nói (soundLevel == 0) -> Hiện chuỗi các dấu chấm tròn vàng xếp ngang.
/// Khi có giọng nói -> Các chấm tròn tự động dãn dài thành các thanh sóng âm nhấp nhô.
class AudioWaveformVisualizer extends StatefulWidget {
  const AudioWaveformVisualizer({
    super.key,
    required this.soundLevel,
  });

  final double soundLevel;

  @override
  State<AudioWaveformVisualizer> createState() => _AudioWaveformVisualizerState();
}

class _AudioWaveformVisualizerState extends State<AudioWaveformVisualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    )..repeat();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animController,
      builder: (context, _) {
        return CustomPaint(
          size: const Size(double.infinity, 60),
          painter: WaveformPainter(
            soundLevel: widget.soundLevel,
            animValue: _animController.value,
          ),
        );
      },
    );
  }
}

class WaveformPainter extends CustomPainter {
  WaveformPainter({
    required this.soundLevel,
    required this.animValue,
  });

  final double soundLevel;
  final double animValue;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final centerY = size.height / 2;
    const barCount = 25; // Số lượng chấm tròn / thanh sóng âm cân đối với chiều rộng
    final spacing = width / (barCount + 1);

    final barPaint = Paint()
      ..color = const Color(0xFFFACC15)
      ..strokeWidth = 5.5 // Tăng độ dày cho các thanh / chấm sóng âm
      ..strokeCap = StrokeCap.round;

    // Khi yên tĩnh / không nói -> Vẽ 25 dấu chấm tròn vàng xếp ngang chuẩn mẫu
    if (soundLevel < 0.02) {
      for (int i = 0; i < barCount; i++) {
        final x = spacing * (i + 1);
        canvas.drawLine(
          Offset(x, centerY),
          Offset(x, centerY),
          barPaint,
        );
      }
      return;
    }

    // Khi có âm thanh giọng nói -> Các chấm tròn dãn dài thành các thanh sóng âm rung nhấp nhô
    for (int i = 0; i < barCount; i++) {
      final x = spacing * (i + 1);
      final normalizedIndex = i / barCount;

      // Đường cong hình chuông tập trung biên độ sóng vào giữa
      final bellFactor = math.sin(normalizedIndex * math.pi);

      final waveOffset = math.sin((animValue * 2 * math.pi) + (i * 0.45));
      final barHeight = (soundLevel * 50.0 * bellFactor * (0.65 + 0.35 * waveOffset)).clamp(0.0, 50.0);

      canvas.drawLine(
        Offset(x, centerY - barHeight / 2),
        Offset(x, centerY + barHeight / 2),
        barPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant WaveformPainter oldDelegate) {
    return oldDelegate.soundLevel != soundLevel || oldDelegate.animValue != animValue;
  }
}
