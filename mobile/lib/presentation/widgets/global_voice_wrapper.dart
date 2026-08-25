import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../accessibility/app_context_collector.dart';
import '../../accessibility/global_audio_controller.dart';
import '../../accessibility/global_search_controller.dart';
import '../../accessibility/system_settings_manager.dart';
import '../../accessibility/voice_action_executor.dart';
import '../../accessibility/voice_command_controller.dart';
import '../../config/routes/app_routes.dart';
import '../../core/services/supabase_service.dart';
import '../../core/services/voice_command_service.dart';
import '../../core/utils/app_navigator.dart';
import '../screens/onboarding/interactive_onboarding_screen.dart';
import '../screens/settings/settings_tab.dart';
import 'voice_command_overlay.dart';

/// GlobalVoiceWrapper bọc lấy toàn bộ ứng dụng (trong MaterialApp.builder).
/// Hiển thị Nút AI Voice tròn floating nổi trên TẤT CẢ các màn hình
/// (ngoại trừ trang Đăng nhập), ngay cả khi không có BottomAppBar.
class GlobalVoiceWrapper extends StatefulWidget {
  const GlobalVoiceWrapper({super.key, required this.child});

  final Widget child;

  static bool wasPlayingBeforeVoiceCommand = false;

  @override
  State<GlobalVoiceWrapper> createState() => _GlobalVoiceWrapperState();
}

class _GlobalVoiceWrapperState extends State<GlobalVoiceWrapper> implements VoiceActionDelegate {
  late final VoiceCommandController _voiceController;

  static const Map<String, int> _targetToTabIndex = <String, int>{
    'home_tab': 0,
    'home': 0,
    'community_tab': 1,
    'community': 1,
    'favorite_tab': 2,
    'favorite': 2,
    'favorites': 2,
    'playlist_tab': 2,
    'playlist': 2,
    'playlists': 2,
    'settings_tab': 3,
    'settings': 3,
  };

  StreamSubscription? _authSubscription;

  @override
  void initState() {
    super.initState();
    VoiceActionExecutor.instance.registerDelegate(this);
    _voiceController = VoiceCommandController(
      onStateChanged: (state) {
        if (!mounted) return;
        if (state == VoiceCommandState.listening) {
          GlobalVoiceWrapper.wasPlayingBeforeVoiceCommand = GlobalAudioController.instance.isPlaying;
          if (GlobalVoiceWrapper.wasPlayingBeforeVoiceCommand) {
            GlobalAudioController.instance.pause();
          }
        }
      },
      onNavigationResult: _handleGlobalVoiceNavigation,
      onError: (msg) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      },
    );
    _voiceController.startListeningForVolumeButton();

    _checkAndRequestMicPermissionOnFirstLaunch();

    AppNavigator.observer.currentRouteName.addListener(_onRouteOrAuthChanged);
    _authSubscription = SupabaseService.client.auth.onAuthStateChange.listen((data) async {
      _onRouteOrAuthChanged();
      if (data.event == AuthChangeEvent.signedOut) {
        await SupabaseService.clearAllUserCaches();
        final navState = AppNavigator.navigatorKey.currentState;
        if (navState != null) {
          navState.pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
          await HapticFeedback.vibrate();
          await SystemSettingsManager.instance.speak(
            'Phiên đăng nhập của bạn đã hết hạn. Vui lòng đăng nhập lại.',
          );
        }
      }
    });
  }

  Future<void> _checkAndRequestMicPermissionOnFirstLaunch() async {
    try {
      // 1. Xin quyền Micro cho Voice Command & Nút Mic AI rảnh tay
      final micStatus = await Permission.microphone.status;
      if (!micStatus.isGranted) {
        debugPrint('[Permission] Requesting microphone permission on app launch...');
        final result = await Permission.microphone.request();
        if (result.isGranted) {
          debugPrint('[Permission] Microphone permission granted!');
          SemanticsService.announce(
            'Đã cấp quyền Micro thành công. Bạn có thể sử dụng tính năng điều hướng bằng giọng nói và nút Mic AI rảnh tay!',
            TextDirection.ltr,
          );
        } else {
          debugPrint('[Permission] Microphone permission denied.');
          SemanticsService.announce(
            'Vui lòng cấp quyền Micro trong Cài đặt thiết bị để ứng dụng hỗ trợ bạn điều hướng rảnh tay bằng giọng nói.',
            TextDirection.ltr,
          );
        }
      }

      // 2. Xin quyền Thông báo cho Bài học mới & Lộ trình chưa hoàn thành
      final notifStatus = await Permission.notification.status;
      if (!notifStatus.isGranted) {
        debugPrint('[Permission] Requesting notification permission on app launch...');
        final result = await Permission.notification.request();
        if (result.isGranted) {
          debugPrint('[Permission] Notification permission granted!');
          await SystemSettingsManager.instance.setNotificationsEnabled(true);
          SemanticsService.announce(
            'Đã bật thông báo bài học mới và nhắc nhở lộ trình thành công.',
            TextDirection.ltr,
          );
        }
      }
    } catch (e) {
      debugPrint('[Permission] Error checking permissions: $e');
    }
  }

  void _onRouteOrAuthChanged() {
    if (!mounted) return;
    final currentRoute = AppNavigator.observer.currentRouteName.value;
    if (currentRoute != null && currentRoute.isNotEmpty) {
      if (currentRoute == AppRoutes.home || currentRoute == '/' || currentRoute == 'home' || currentRoute == 'HomePage') {
        // Nếu trở về HomePage, khôi phục tên màn hình về Tab đang hiển thị thực tế (favorite_tab, community_tab, home_tab, settings_tab)
        AppContextCollector.instance.resetToCurrentTabScreen();
      } else {
        AppContextCollector.instance.setCurrentScreen(currentRoute);
      }
    }
  }

  @override
  void dispose() {
    VoiceActionExecutor.instance.unregisterDelegate(this);
    AppNavigator.observer.currentRouteName.removeListener(_onRouteOrAuthChanged);
    _authSubscription?.cancel();
    _voiceController.dispose();
    super.dispose();
  }

  // ─── VoiceActionDelegate Implementations ───────────────────────────────────

  @override
  void onNavigateTo(String target) {
    _handleGlobalVoiceNavigation(VoiceNavigationResult(intent: 'navigate', target: target));
  }

  @override
  void onPlayIndex(int index) {
    debugPrint('[GlobalVoiceWrapper] Playing audio index: $index');
  }

  @override
  void onSearch(String query) {
    debugPrint('[GlobalVoiceWrapper] Executing search query: $query');
    AppNavigator.homeTabIndexNotifier.value = 0;
    GlobalSearchController.instance.performSearch(query);
  }

  @override
  void onControlPlayer(String action, dynamic value) {
    debugPrint('[GlobalVoiceWrapper] Control player: $action, value=$value');
  }

  @override
  void onSelectQuizOption(String option) {
    debugPrint('[GlobalVoiceWrapper] Quiz option selected: $option');
  }

  @override
  void onToggleFavorite() {
    debugPrint('[GlobalVoiceWrapper] Favorite toggled');
  }

  @override
  void onAdjustSetting(String setting, dynamic value) {
    debugPrint('[GlobalVoiceWrapper] Adjusting setting $setting -> $value');
  }

  bool _isLoginScreen() {
    if (InteractiveOnboardingScreen.isActive.value) return true;
    final currentRoute = AppNavigator.observer.currentRouteName.value;
    if (currentRoute == AppRoutes.login ||
        currentRoute == '/login' ||
        currentRoute == AppRoutes.onboarding ||
        currentRoute == '/onboarding') {
      return true;
    }
    return false;
  }

  void _handleGlobalVoiceNavigation(VoiceNavigationResult result) {
    if (!mounted) return;

    if (result.isNotExists) {
      SystemSettingsManager.instance.stop();
      SystemSettingsManager.instance.speak('Trang không tồn tại.');
      return;
    }

    if (result.isNavigate) {
      final target = result.target;
      final tabIndex = _targetToTabIndex[target];
      final targetName = _getTargetName(target);
      final navState = AppNavigator.navigatorKey.currentState;

      try {
        final announceText = 'Đã mở trang $targetName.';

        if (tabIndex != null) {
          // 1. Điều hướng về 4 Tab chính trên HomePage
          if (navState != null && navState.canPop()) {
            navState.popUntil((route) => route.settings.name == AppRoutes.home || route.isFirst);
          }

          AppNavigator.homeTabIndexNotifier.value = tabIndex;
          AppContextCollector.instance.setCurrentScreen(target);

          // Nếu về Trang chủ (tabIndex == 0), xóa từ khóa tìm kiếm
          if (tabIndex == 0) {
            GlobalSearchController.instance.clearSearch();
          }

          SystemSettingsManager.instance.speak(announceText);
        } else {
          // 2. Điều hướng sang Màn hình phụ (Channel, History, Notification, Profile, Playlist)
          final currentScreen = AppContextCollector.instance.currentScreen;
          final currentRoute = AppNavigator.observer.currentRouteName.value;

          // Nếu đang ở đúng màn hình đó rồi thì không push đè nữa để tiết kiệm RAM & CPU
          final isAlreadyOnScreen = currentScreen == target ||
              (target == 'history_tab' && (currentScreen == 'history_tab' || currentScreen == 'history' || currentRoute == AppRoutes.history)) ||
              (target == 'channel_tab' && (currentScreen == 'channel_tab' || currentScreen == 'channel')) ||
              (target == 'notification_tab' && (currentScreen == 'notification_tab' || currentRoute == AppRoutes.notification)) ||
              (target == 'profile_tab' && (currentScreen == 'profile_tab' || currentRoute == AppRoutes.profile)) ||
              ((target == 'playlist_tab' || target == 'playlist') && (currentScreen == 'playlist_tab' || currentScreen == 'favorite_tab' || currentRoute == AppRoutes.playlist || currentRoute == AppRoutes.favorites));

          if (isAlreadyOnScreen) {
            SystemSettingsManager.instance.speak('Bạn đang ở màn hình $targetName.');
            return;
          }

          // Dọn dẹp các màn hình con cũ trước đó về HomePage để stack luôn nông (Single-Top architecture)
          if (navState != null && navState.canPop()) {
            navState.popUntil((route) => route.settings.name == AppRoutes.home || route.isFirst);
          }

          if (target == 'channel_tab' || target == 'channel' || target == 'followed_channels') {
            if (navState != null) {
              navState.push(
                MaterialPageRoute(
                  settings: const RouteSettings(name: 'channel_tab'),
                  builder: (_) => const ChannelScreen(),
                ),
              );
              SystemSettingsManager.instance.speak(announceText);
            }
          } else {
            final routeMap = <String, String>{
              'profile_tab': AppRoutes.profile,
              'notification_tab': AppRoutes.notification,
              'settings_tab': AppRoutes.settings,
              'search_tab': AppRoutes.search,
              'playlist_tab': AppRoutes.playlist,
              'playlist': AppRoutes.playlist,
              'history_tab': AppRoutes.history,
              'history': AppRoutes.history,
              'onboarding': AppRoutes.onboarding,
              'guide': AppRoutes.onboarding,
              'huong_dan': AppRoutes.onboarding,
            };
            if (routeMap.containsKey(target) && navState != null) {
              navState.pushNamed(routeMap[target]!);
              SystemSettingsManager.instance.speak(announceText);
            } else {
              const notFoundMsg = 'Trang không tồn tại.';
              SystemSettingsManager.instance.speak(notFoundMsg);
            }
          }
        }
      } catch (e) {
        debugPrint('[GlobalVoiceWrapper] Safe Navigation Fallback due to: $e');
        AppNavigator.homeTabIndexNotifier.value = 0;
      }
    }
  }

  String _getTargetName(String target) {
    const map = {
      'home_tab': 'trang chủ',
      'home': 'trang chủ',
      'community_tab': 'cộng đồng',
      'community': 'cộng đồng',
      'favorite_tab': 'bài học yêu thích',
      'favorite': 'bài học yêu thích',
      'favorites': 'bài học yêu thích',
      'channel_tab': 'kênh nội dung theo dõi',
      'channel': 'kênh nội dung theo dõi',
      'followed_channels': 'kênh nội dung theo dõi',
      'history_tab': 'lịch sử nghe',
      'history': 'lịch sử nghe',
      'profile_tab': 'tài khoản cá nhân',
      'profile': 'tài khoản cá nhân',
      'notification_tab': 'thông báo',
      'notification': 'thông báo',
      'settings_tab': 'cài đặt hệ thống',
      'settings': 'cài đặt hệ thống',
      'search_tab': 'tìm kiếm bài học',
      'search': 'tìm kiếm bài học',
      'lesson_tab': 'chi tiết bài học',
      'playlist_tab': 'danh sách phát',
      'playlist': 'danh sách phát',
      'quiz_tab': 'trắc nghiệm kiểm tra',
      'onboarding': 'hướng dẫn sử dụng',
      'guide': 'hướng dẫn sử dụng',
      'huong_dan': 'hướng dẫn sử dụng',
    };
    return map[target] ?? target;
  }

  Widget _buildFloatingMicButton() {
    final isListening = _voiceController.isListening;
    return Semantics(
      container: true,
      button: true,
      enabled: true,
      label: isListening
          ? 'Dừng thu âm giọng nói AI'
          : 'Nút trợ lý AI bằng giọng nói',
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
  }

  @override
  Widget build(BuildContext context) {
    return VoiceCommandScope(
      controller: _voiceController,
      child: Stack(
        children: [
          // Content màn hình hiện tại (Isolate hoàn toàn khỏi mọi lần render của VoiceController)
          widget.child,

          // Nút AI Voice Nổi và Overlay (Chỉ re-render độc lập phần này)
          ListenableBuilder(
            listenable: Listenable.merge([
              _voiceController,
              SystemSettingsManager.instance,
              AppNavigator.observer.currentRouteName,
              InteractiveOnboardingScreen.isActive,
            ]),
            builder: (context, _) {
              final isLogin = _isLoginScreen();
              final isVoiceActive = !_voiceController.isIdle;
              final shouldShowMicButton = !isLogin && (SystemSettingsManager.instance.showFloatingMic || isVoiceActive);
              final shouldShowOverlay = !isLogin && isVoiceActive;

              if (!shouldShowMicButton && !shouldShowOverlay) {
                return const SizedBox.shrink();
              }

              return Stack(
                children: [
                  if (shouldShowMicButton)
                    Positioned(
                      bottom: 24,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: _buildFloatingMicButton(),
                      ),
                    ),
                  if (shouldShowOverlay)
                    Positioned.fill(
                      child: VoiceCommandOverlay(controller: _voiceController),
                    ),
                ],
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

