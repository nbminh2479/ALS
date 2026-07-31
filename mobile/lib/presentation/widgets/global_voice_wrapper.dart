import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../../accessibility/voice_command_controller.dart';
import '../../config/routes/app_routes.dart';
import '../../core/services/supabase_service.dart';
import '../../core/services/voice_command_service.dart';
import '../../core/utils/app_navigator.dart';
import 'voice_command_overlay.dart';

/// GlobalVoiceWrapper bọc lấy toàn bộ ứng dụng (trong MaterialApp.builder).
/// Hiển thị Nút AI Voice tròn floating nổi trên TẤT CẢ các màn hình
/// (ngoại trừ trang Đăng nhập), ngay cả khi không có BottomAppBar.
class GlobalVoiceWrapper extends StatefulWidget {
  const GlobalVoiceWrapper({super.key, required this.child});

  final Widget child;

  @override
  State<GlobalVoiceWrapper> createState() => _GlobalVoiceWrapperState();
}

class _GlobalVoiceWrapperState extends State<GlobalVoiceWrapper> {
  late final VoiceCommandController _voiceController;
  final FlutterTts _tts = FlutterTts()..setLanguage('vi-VN')..setSpeechRate(0.5);

  static const Map<String, int> _targetToTabIndex = <String, int>{
    'home_tab': 0,
    'favorite_tab': 1,
    'channel_tab': 2,
    'history_tab': 3,
  };

  StreamSubscription? _authSubscription;

  @override
  void initState() {
    super.initState();
    _voiceController = VoiceCommandController(
      onStateChanged: (state) {
        if (state == VoiceCommandState.listening) {
          _tts.stop();
        }
      },
      onNavigationResult: _handleGlobalVoiceNavigation,
      onError: (msg) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      },
    );
    _voiceController.startListeningForVolumeButton();

    AppNavigator.observer.currentRouteName.addListener(_onRouteOrAuthChanged);
    _authSubscription = SupabaseService.client.auth.onAuthStateChange.listen((data) {
      _onRouteOrAuthChanged();
    });
  }

  void _onRouteOrAuthChanged() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {});
    });
  }

  @override
  void dispose() {
    AppNavigator.observer.currentRouteName.removeListener(_onRouteOrAuthChanged);
    _authSubscription?.cancel();
    _voiceController.dispose();
    super.dispose();
  }

  bool _isLoginScreen() {
    final currentRoute = AppNavigator.observer.currentRouteName.value;
    if (currentRoute == AppRoutes.login || currentRoute == '/login') {
      return true;
    }
    if (SupabaseService.currentUser == null) {
      return true;
    }
    return false;
  }

  void _handleGlobalVoiceNavigation(VoiceNavigationResult result) async {
    if (!mounted) return;

    if (result.isNotExists) {
      await _tts.stop();
      await _tts.speak('Trang bạn yêu cầu chuyển đến không tồn tại trong hệ thống.');
      SemanticsService.announce('Trang bạn yêu cầu chuyển đến không tồn tại trong hệ thống.', TextDirection.ltr);
      return;
    }

    if (result.isNavigate) {
      final target = result.target;
      final tabIndex = _targetToTabIndex[target];
      final targetName = _getTargetName(target);

      // Ngắt âm thanh "Đang xử lý..." trước đó
      await _tts.stop();

      final navState = AppNavigator.navigatorKey.currentState;

      if (tabIndex != null) {
        AppNavigator.homeTabIndexNotifier.value = tabIndex;

        // Pop các màn hình con (AudioScreen...) để trở về HomePage ngay lập tức
        if (navState != null && navState.canPop()) {
          navState.popUntil((route) => route.settings.name == AppRoutes.home || route.isFirst);
        }

        // Phát giọng nói thông báo thành công và thông báo TalkBack/VoiceOver
        await _tts.speak('Đã chuyển đến trang $targetName thành công.');
        SemanticsService.announce('Đã chuyển đến trang $targetName thành công.', TextDirection.ltr);
      } else {
        final routeMap = <String, String>{
          'profile_tab': AppRoutes.profile,
          'notification_tab': AppRoutes.notification,
          'settings_tab': AppRoutes.settings,
          'search_tab': AppRoutes.search,
          'playlist_tab': AppRoutes.playlist,
        };
        if (routeMap.containsKey(target)) {
          if (navState != null) {
            navState.pushNamed(routeMap[target]!);
          }
          await _tts.speak('Đã chuyển đến trang $targetName thành công.');
          SemanticsService.announce('Đã chuyển đến trang $targetName thành công.', TextDirection.ltr);
        } else {
          await _tts.speak('Trang bạn yêu cầu chuyển đến không tồn tại.');
          SemanticsService.announce('Trang bạn yêu cầu chuyển đến không tồn tại.', TextDirection.ltr);
        }
      }
    }
  }

  String _getTargetName(String target) {
    const map = {
      'home_tab': 'trang chủ',
      'favorite_tab': 'yêu thích',
      'channel_tab': 'kênh nội dung',
      'history_tab': 'lịch sử',
      'profile_tab': 'tài khoản',
      'notification_tab': 'thông báo',
      'settings_tab': 'cài đặt',
      'search_tab': 'tìm kiếm',
      'lesson_tab': 'bài học',
      'playlist_tab': 'danh sách phát',
    };
    return map[target] ?? target;
  }

  @override
  Widget build(BuildContext context) {
    final hideVoiceButton = _isLoginScreen();

    return VoiceCommandScope(
      controller: _voiceController,
      child: Stack(
        children: [
          // Content màn hình hiện tại
          widget.child,

          // Nút AI Voice Nổi Toàn Cầu (Ẩn hoàn toàn nếu ở trang Đăng nhập)
          if (!hideVoiceButton)
            Positioned(
              bottom: 24,
              left: 0,
              right: 0,
              child: Center(
                child: ListenableBuilder(
                  listenable: _voiceController,
                  builder: (context, _) {
                    final isListening = _voiceController.isListening;
                    return Semantics(
                      container: true,
                      button: true,
                      enabled: true,
                      label: isListening
                          ? 'Dừng thu âm giọng nói AI'
                          : 'Nút trợ lý AI bằng giọng nói',
                      hint: 'Chạm đúp để ${isListening ? "dừng thu âm và gửi câu hỏi" : "bật thu âm nhận diện giọng nói"}',
                      onTap: () {
                        HapticFeedback.heavyImpact();
                        _voiceController.toggleRecording();
                      },
                      child: ExcludeSemantics(
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isListening
                                ? const Color(0xFFFF4B4B)
                                : const Color(0xFFFACC15),
                            boxShadow: [
                              BoxShadow(
                                color: (isListening
                                        ? const Color(0xFFFF4B4B)
                                        : const Color(0xFFFACC15))
                                    .withValues(alpha: 0.45),
                                blurRadius: 16,
                                spreadRadius: 3,
                              ),
                            ],
                          ),
                          child: Material(
                            color: Colors.transparent,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () {
                                HapticFeedback.heavyImpact();
                                _voiceController.toggleRecording();
                              },
                              child: Center(
                                child: Icon(
                                  isListening
                                      ? Icons.mic_off_rounded
                                      : Icons.mic_rounded,
                                  color: isListening ? Colors.white : const Color(0xFF111827),
                                  size: 40,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

          // Overlay hiệu ứng khi Voice Controller đang nghe/xử lý
          if (!hideVoiceButton)
            ListenableBuilder(
              listenable: _voiceController,
              builder: (context, _) {
                if (_voiceController.isIdle) return const SizedBox.shrink();
                return Positioned.fill(
                  child: VoiceCommandOverlay(controller: _voiceController),
                );
              },
            ),
        ],
      ),
    );
  }
}

/// InheritedWidget chia sẻ VoiceCommandController toàn cục
class VoiceCommandScope extends InheritedWidget {
  const VoiceCommandScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final VoiceCommandController controller;

  static VoiceCommandController? of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<VoiceCommandScope>()?.controller;
  }

  @override
  bool updateShouldNotify(VoiceCommandScope oldWidget) => controller != oldWidget.controller;
}

