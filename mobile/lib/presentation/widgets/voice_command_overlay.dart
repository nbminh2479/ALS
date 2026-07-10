import 'package:flutter/material.dart';

import '../../accessibility/voice_command_controller.dart';

/// Overlay hiển thị trạng thái voice command (listening / processing).
///
/// Widget này được đặt trong Stack trên cùng của màn hình chính,
/// hiển thị khi [VoiceCommandController] chuyển sang trạng thái
/// listening hoặc processing.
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
        if (controller.isIdle || controller.isProcessing) return const SizedBox.shrink();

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
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isListening = widget.state == VoiceCommandState.listening;
    final isProcessing = widget.state == VoiceCommandState.processing;

    return Semantics(
      container: true,
      liveRegion: true,
      label: isListening
          ? 'Đang lắng nghe lệnh giọng nói'
          : 'Đang xử lý lệnh giọng nói',
      child: Material(
        color: Colors.black54,
        child: SafeArea(
          child: Center(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 32),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Mic icon with pulse animation
                  AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, child) {
                      final scale =
                          1.0 + (isListening ? _pulseController.value * 0.15 : 0);
                      return Transform.scale(
                        scale: scale,
                        child: Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isListening
                                ? const Color(0xFF392ACA).withValues(alpha: 0.15)
                                : Colors.grey.withValues(alpha: 0.15),
                          ),
                          child: Icon(
                            isListening ? Icons.mic : Icons.hourglass_top,
                            size: 40,
                            color: isListening
                                ? const Color(0xFF392ACA)
                                : Colors.grey,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),

                  // Status text
                  Text(
                    isListening
                        ? 'Đang lắng nghe...'
                        : isProcessing
                            ? 'Đang xử lý...'
                            : 'Hoàn tất',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),

                  Text(
                    isListening
                        ? 'Hãy nói lệnh của bạn'
                        : 'Vui lòng chờ trong giây lát',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),


                  const SizedBox(height: 16),

                  // Cancel button
                  Semantics(
                    button: true,
                    label: 'Hủy lệnh giọng nói',
                    child: TextButton.icon(
                      onPressed: widget.onCancel,
                      icon: const Icon(Icons.close, size: 18),
                      label: const Text('Hủy'),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.red[700],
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
