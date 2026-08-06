import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../accessibility/voice_command_controller.dart';

/// Overlay hiển thị trạng thái voice command (listening / processing) với phong cách
/// thiết kế Glassmorphism mờ phông nền và dãy chấm/sóng âm nhấp nhô biến đổi realtime.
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
          soundLevelNotifier: controller.soundLevelNotifier,
        );
      },
    );
  }
}

class _VoiceOverlayContent extends StatefulWidget {
  const _VoiceOverlayContent({
    required this.state,
    required this.onCancel,
    required this.soundLevelNotifier,
  });

  final VoiceCommandState state;
  final VoidCallback onCancel;
  final ValueNotifier<double> soundLevelNotifier;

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
      duration: const Duration(milliseconds: 300),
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

    return ExcludeSemantics(
      excluding: isListening,
      child: Semantics(
        container: true,
        liveRegion: isProcessing,
        label: isProcessing ? 'Đang xử lý lệnh giọng nói' : '',
        child: Stack(
          children: [
            // 1. Phông nền mờ ảo đậm đà
            AnimatedBuilder(
              animation: _slideController,
              builder: (context, child) {
                final value = _slideController.value;
                if (value == 0) return const SizedBox.shrink();
                return Positioned.fill(
                  child: ClipRect(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(
                        sigmaX: 16.0 * value,
                        sigmaY: 16.0 * value,
                      ),
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.65 * value),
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
                final panelHeight = 295.0 + bottomPadding;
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

            // 3. Thanh tiến trình chạy LED neon dưới đáy khi đang xử lý
            if (isProcessing)
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 6,
                child: _ProgressBar(),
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
        color: const Color(0xFF121024),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        border: Border(
          top: BorderSide(
            color: const Color(0xFF2A2840),
            width: 1.2,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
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
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 10),

              // Dãy dấu chấm / sóng âm nhỏ gọn (240px width), 30 cột mảnh dẻ, biến đổi sóng dài cao vút
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: SizedBox(
                  width: 240,
                  height: 56,
                  child: WaveformVisualizer(
                    soundLevelListenable: widget.soundLevelNotifier,
                    barCount: 30,
                  ),
                ),
              ),

              // Trạng thái và gợi ý hành động (Chữ to rõ nét, không gạch chân vàng)
              const ExcludeSemantics(
                child: Text(
                  'Đang lắng nghe...',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              const ExcludeSemantics(
                child: Text(
                  'Hãy nói lệnh của bạn',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xCCFFFFFF),
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Nút Hủy phong cách tối giản chữ to rõ nét
              Semantics(
                button: true,
                label: 'Hủy lệnh giọng nói',
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: TextButton(
                    onPressed: widget.onCancel,
                    style: TextButton.styleFrom(
                      backgroundColor: const Color(0xFFFF4B4B).withValues(alpha: 0.15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      'Hủy bỏ',
                      style: TextStyle(
                        color: Color(0xFFFF4B4B),
                        fontSize: 17,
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
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar();

  @override
  Widget build(BuildContext context) {
    return const RepaintBoundary(
      child: LinearProgressIndicator(
        color: Color(0xFFFACC15),
        backgroundColor: Color(0xFFECEFF1),
      ),
    );
  }
}

/// Dynamic Audio Waveform Visualizer với dấu chấm nhỏ gọn & sóng âm dài biến đổi linh hoạt
class WaveformVisualizer extends StatelessWidget {
  const WaveformVisualizer({
    super.key,
    required this.soundLevelListenable,
    this.barCount = 30,
  });

  final ValueNotifier<double> soundLevelListenable;
  final int barCount;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: soundLevelListenable,
      builder: (context, soundLevel, _) {
        return CustomPaint(
          size: const Size(240, 56),
          painter: WaveformPainter(
            soundLevel: soundLevel,
            barCount: barCount,
          ),
        );
      },
    );
  }
}

/// CustomPainter vẽ 30 cột sóng âm mảnh dẻ (width 4px), độ rộng gọn gàng 240px & chiều cao sóng biến đổi dài cao vút up to 54px
class WaveformPainter extends CustomPainter {
  WaveformPainter({
    required this.soundLevel,
    required this.barCount,
  });

  final double soundLevel;
  final int barCount;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final centerY = height / 2;

    final isQuiet = soundLevel < 0.05;

    const barGap = 4.0;
    final totalGap = (barCount - 1) * barGap;
    final barWidth = ((width - totalGap) / barCount).clamp(3.5, 5.0);

    final paint = Paint()..style = PaintingStyle.fill;
    final random = math.Random(42);

    for (int i = 0; i < barCount; i++) {
      final x = i * (barWidth + barGap) + barWidth / 2;

      double barHeight;
      if (isQuiet) {
        // Khi không có âm thanh: Mỗi cột là 1 chấm tròn nhỏ gọn (4px x 4px)
        barHeight = barWidth;
      } else {
        // Khi người dùng nói: Cột sóng vút dài biến đổi linh hoạt (up to 54px)
        final normalizedX = (i / barCount) * 2 * math.pi;
        final waveFactor =
            math.sin(normalizedX * 2) * 0.45 + math.cos(normalizedX * 5) * 0.35 + 0.65;
        final randomFactor = 0.7 + (random.nextDouble() * 0.6);
        barHeight = (barWidth + ((height - barWidth) * 0.95 * soundLevel * waveFactor * randomFactor))
            .clamp(barWidth, height);
      }

      final halfH = barHeight / 2;
      final top = centerY - halfH;
      final bottom = centerY + halfH;

      final barAlpha = isQuiet ? 0.85 : (0.85 + soundLevel * 0.15).clamp(0.85, 1.0);
      paint.color = const Color(0xFFFACC15).withValues(alpha: barAlpha);

      final rect = RRect.fromLTRBR(
        x - barWidth / 2,
        top,
        x + barWidth / 2,
        bottom,
        Radius.circular(barWidth / 2),
      );
      canvas.drawRRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant WaveformPainter oldDelegate) {
    return oldDelegate.soundLevel != soundLevel;
  }
}
