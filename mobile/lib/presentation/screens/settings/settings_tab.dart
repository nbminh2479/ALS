/* Hallmark · genre: utilitarian · theme: warm-amber */
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:als_mobile/accessibility/app_context_collector.dart';
import '../../../config/routes/app_routes.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/utils/app_navigator.dart';
import '../channel/channel_tab.dart';
import '../history/history_tab.dart';

import '../../../accessibility/system_settings_manager.dart';

class SettingsTab extends StatefulWidget {
  const SettingsTab({super.key});

  static void Function(String newName)? activeRenameHandler;

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  // Hallmark Design Tokens
  static const Color _amberAccent = Color(0xFFFACC15);
  static const Color _amberDark = Color(0xFFD97706);
  static const Color _surfaceBg = Color(0xFFF6F5FA);
  static const Color _cardBorder = Color(0xFFE5E3ED);
  static const Color _textDark = Color(0xFF111827);

  static const String _prefSpeechRateKey = 'pref_ai_speech_rate';
  static const String _prefAiVoiceEnabledKey = 'pref_ai_voice_enabled';

  static String? _cachedFullName;
  static String? _cachedEmail;
  static String? _cachedAvatarUrl;

  String _fullName = _cachedFullName ?? 'Người dùng';
  String _email = _cachedEmail ?? '';
  String? _avatarUrl = _cachedAvatarUrl;
  bool _isProfileLoading = _cachedFullName == null;

  bool _isAiVoiceEnabled = SystemSettingsManager.instance.isAiVoiceEnabled;
  bool _showFloatingMic = SystemSettingsManager.instance.showFloatingMic;
  bool _isNotificationsEnabled = SystemSettingsManager.instance.isNotificationsEnabled;
  double _speechRate = SystemSettingsManager.instance.speechRate; // 0.75, 1.0, 1.25, 1.5, 2.0

  final List<double> _speechRateOptions = [0.75, 1.0, 1.25, 1.5, 2.0];

  @override
  void initState() {
    super.initState();
    SettingsTab.activeRenameHandler = (newName) {
      _cachedFullName = newName;
      if (mounted) {
        setState(() {
          _fullName = newName;
        });
      }
    };
    SystemSettingsManager.instance.addListener(_onSettingsManagerChanged);
    final user = SupabaseService.currentUser;
    if (_cachedEmail == null && user?.email != null) {
      _email = user!.email!;
    }
    _loadSettings();
    _loadUserProfile();
  }

  @override
  void dispose() {
    SettingsTab.activeRenameHandler = null;
    SystemSettingsManager.instance.removeListener(_onSettingsManagerChanged);
    super.dispose();
  }

  void _onSettingsManagerChanged() {
    if (!mounted) return;
    setState(() {
      _speechRate = SystemSettingsManager.instance.speechRate;
      _isAiVoiceEnabled = SystemSettingsManager.instance.isAiVoiceEnabled;
      _showFloatingMic = SystemSettingsManager.instance.showFloatingMic;
      _isNotificationsEnabled = SystemSettingsManager.instance.isNotificationsEnabled;
    });
  }

  Future<void> _loadSettings() async {
    try {
      await SystemSettingsManager.instance.init();
      if (!mounted) return;
      setState(() {
        _isAiVoiceEnabled = SystemSettingsManager.instance.isAiVoiceEnabled;
        _showFloatingMic = SystemSettingsManager.instance.showFloatingMic;
        _isNotificationsEnabled = SystemSettingsManager.instance.isNotificationsEnabled;
        _speechRate = SystemSettingsManager.instance.speechRate;
      });
    } catch (e) {
      debugPrint('[SettingsTab] Load settings error: $e');
    }
  }

  Future<void> _saveAiVoiceEnabled(bool enabled) async {
    HapticFeedback.mediumImpact();
    await SystemSettingsManager.instance.setAiVoiceEnabled(enabled);

    final announcement = enabled
        ? 'Đã bật giọng AI phản hồi'
        : 'Đã tắt giọng AI phản hồi';
    SemanticsService.announce(announcement, TextDirection.ltr);
  }

  Future<void> _saveShowFloatingMic(bool enabled) async {
    HapticFeedback.mediumImpact();
    await SystemSettingsManager.instance.setShowFloatingMic(enabled);

    final announcement = enabled
        ? 'Đã bật Nút Mic AI giữa thanh điều hướng'
        : 'Đã tắt Nút Mic AI giữa thanh điều hướng';
    SemanticsService.announce(announcement, TextDirection.ltr);
  }

  Future<void> _saveSpeechRate(double rate) async {
    HapticFeedback.mediumImpact();
    await SystemSettingsManager.instance.setSpeechRate(rate);

    final rateStr = rate.toString().replaceAll(RegExp(r'\.?0+$'), '');

    // Kiểm tra xem phản hồi bằng giọng AI có đang được BẬT hay không
    if (SystemSettingsManager.instance.isAiVoiceEnabled) {
      await SystemSettingsManager.instance.speak('Xin chào! Đây là tốc độ đọc giọng AI $rateStr x.');
    } else {
      SemanticsService.announce(
        'Đã chọn tốc độ giọng AI $rateStr x',
        TextDirection.ltr,
      );
    }
  }

  Future<void> _loadUserProfile() async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) {
      if (mounted) {
        setState(() {
          _isProfileLoading = false;
        });
      }
      return;
    }

    try {
      final user = SupabaseService.currentUser;
      final profileRes = await SupabaseService.client
          .from('profiles')
          .select('full_name, avatar_url')
          .eq('id', userId)
          .maybeSingle();

      if (!mounted) return;
      setState(() {
        _email = user?.email ?? '';
        if (profileRes != null) {
          _fullName = (profileRes['full_name'] as String?)?.trim().isNotEmpty == true
              ? profileRes['full_name'] as String
              : 'Người dùng';
          _avatarUrl = profileRes['avatar_url'] as String?;
        } else {
          _fullName = user?.userMetadata?['full_name'] as String? ?? 'Người dùng';
        }
        _cachedFullName = _fullName;
        _cachedEmail = _email;
        _cachedAvatarUrl = _avatarUrl;
        _isProfileLoading = false;
        AppContextCollector.instance.setUserProfileName(_fullName);
      });
    } catch (e) {
      debugPrint('[SettingsTab] Load profile error: $e');
      if (mounted) {
        setState(() {
          _isProfileLoading = false;
        });
      }
    }
  }

  Future<void> _showRenameDialog() async {
    HapticFeedback.lightImpact();
    final nameController = TextEditingController(text: _fullName);

    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
          contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
          title: Text(
            'Đổi tên tài khoản',
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: _textDark,
            ),
          ),
          content: SizedBox(
            width: MediaQuery.of(dialogContext).size.width * 0.85,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Nhập tên hiển thị mới của bạn:',
                  style: GoogleFonts.inter(fontSize: 15, color: Colors.grey.shade700),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameController,
                  autofocus: true,
                  style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(
                    labelText: 'Tên hiển thị',
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _amberDark, width: 2),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(null),
              child: Text(
                'Hủy',
                style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.grey.shade700),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _amberAccent,
                foregroundColor: _textDark,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                final trimmed = nameController.text.trim();
                if (trimmed.isNotEmpty) {
                  Navigator.of(dialogContext).pop(trimmed);
                }
              },
              child: Text(
                'Lưu tên',
                style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );

    if (newName != null && newName != _fullName) {
      await _updateFullName(newName);
    }
  }

  Future<void> _updateFullName(String newName) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) return;

    try {
      await SupabaseService.client
          .from('profiles')
          .update({'full_name': newName})
          .eq('id', userId);

      _cachedFullName = newName;
      if (!mounted) return;
      setState(() {
        _fullName = newName;
      });

      HapticFeedback.mediumImpact();
      SemanticsService.announce('Đã cập nhật tên tài khoản thành $newName', TextDirection.ltr);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã đổi tên tài khoản thành "$newName" thành công.')),
      );
    } catch (e) {
      debugPrint('[SettingsTab] Update name error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể đổi tên tài khoản: $e')),
      );
    }
  }

  Future<void> _confirmLogout() async {
    HapticFeedback.vibrate();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            'Xác nhận Đăng xuất',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: _textDark,
            ),
          ),
          content: Text(
            'Bạn có chắc chắn muốn đăng xuất khỏi ứng dụng không?',
            style: GoogleFonts.inter(fontSize: 14, color: Colors.grey.shade700),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                'Hủy',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: Colors.grey.shade700),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                'Đăng xuất',
                style: GoogleFonts.inter(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await _performLogout();
    }
  }

  Future<void> _performLogout() async {
    try {
      await SupabaseService.signOut();
    } catch (e) {
      debugPrint('[SettingsTab] Logout network notice: $e');
    } finally {
      if (mounted) {
        SemanticsService.announce('Đã đăng xuất tài khoản thành công', TextDirection.ltr);
        AppNavigator.replaceWithNamed(context, AppRoutes.login);
      }
    }
  }

  void _openChannelScreen() {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ChannelScreen(),
      ),
    );
  }

  void _openHistoryScreen() {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const HistoryTabScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return Scaffold(
      backgroundColor: _surfaceBg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // CARD 1: Hồ sơ Người dùng
              _buildCardContainer(
                child: _isProfileLoading
                    ? const _SettingsProfileSkeletonWidget()
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          CircleAvatar(
                            radius: 30,
                            backgroundColor: _amberAccent,
                            backgroundImage: _avatarUrl != null && _avatarUrl!.isNotEmpty
                                ? NetworkImage(_avatarUrl!)
                                : null,
                            child: _avatarUrl == null || _avatarUrl!.isEmpty
                                ? Text(
                                    _fullName.isNotEmpty ? _fullName[0].toUpperCase() : 'U',
                                    style: GoogleFonts.inter(
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                      color: _textDark,
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Hàng 1: Tên người dùng + Nút Đổi tên nằm cùng 1 hàng!
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        _fullName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: _textDark,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Semantics(
                                      button: true,
                                      label: 'Đổi tên tài khoản',
                                      hint: 'Chạm đúp để chỉnh sửa tên hiển thị',
                                      child: OutlinedButton.icon(
                                        onPressed: _showRenameDialog,
                                        icon: const Icon(Icons.edit_rounded, size: 16, color: _textDark),
                                        label: Text(
                                          'Đổi tên',
                                          style: GoogleFonts.inter(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                            color: _textDark,
                                          ),
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          side: const BorderSide(color: _cardBorder),
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                          minimumSize: Size.zero,
                                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                // Hàng 2: Email nằm trọn vẹn ở hàng dưới không bị bó hẹp
                                if (_email.isNotEmpty)
                                  Text(
                                    _email,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 14.5,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 12),

              // CARD 2: Kênh nội dung (Nằm trên Lịch sử nghe)
              _buildCardContainer(
                child: Semantics(
                  button: true,
                  label: 'Kênh nội dung',
                  hint: 'Chạm hai lần để xem danh sách các kênh bạn đang theo dõi',
                  child: InkWell(
                    onTap: _openChannelScreen,
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE0F2FE),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.radio_rounded,
                              color: Color(0xFF0284C7),
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Kênh nội dung',
                                  style: GoogleFonts.inter(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.bold,
                                    color: _textDark,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Xem các kênh nội dung bạn đang theo dõi',
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, size: 24, color: Colors.grey.shade400),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // CARD 3: Lịch sử nghe
              _buildCardContainer(
                child: Semantics(
                  button: true,
                  label: 'Lịch sử nghe',
                  hint: 'Chạm hai lần để xem các bài giảng đã nghe gần đây',
                  child: InkWell(
                    onTap: _openHistoryScreen,
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.history_rounded,
                              color: _amberDark,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Lịch sử nghe',
                                  style: GoogleFonts.inter(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.bold,
                                    color: _textDark,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Xem lại các bài giảng đã nghe gần đây',
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, size: 24, color: Colors.grey.shade400),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // CARD 3: Cài đặt giọng nói phản hồi
              _buildCardContainer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.graphic_eq_rounded, color: _amberDark, size: 24),
                        const SizedBox(width: 10),
                        Text(
                          'Cài đặt giọng nói phản hồi',
                          style: GoogleFonts.inter(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: _textDark,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24, color: _cardBorder),

                    // Bật / Tắt Giọng AI phản hồi
                    Semantics(
                      label: 'Bật hoặc tắt giọng AI phản hồi',
                      selected: _isAiVoiceEnabled,
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Phản hồi bằng giọng AI',
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: _textDark,
                          ),
                        ),
                        subtitle: Text(
                          'Đọc thông báo và kết quả lệnh giọng nói',
                          style: GoogleFonts.inter(fontSize: 13.5, color: Colors.grey.shade600),
                        ),
                        value: _isAiVoiceEnabled,
                        activeTrackColor: _amberDark,
                        onChanged: _saveAiVoiceEnabled,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Bật / Tắt Nút Mic AI ở giữa thanh điều hướng đáy
                    Semantics(
                      label: 'Bật hoặc tắt nút Mic AI ở giữa thanh điều hướng',
                      selected: _showFloatingMic,
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Nút Mic AI ở giữa thanh điều hướng',
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: _textDark,
                          ),
                        ),
                        subtitle: Text(
                          'Hiển thị nút Mic tròn nổi ở đáy màn hình',
                          style: GoogleFonts.inter(fontSize: 13.5, color: Colors.grey.shade600),
                        ),
                        value: _showFloatingMic,
                        activeTrackColor: _amberDark,
                        onChanged: _saveShowFloatingMic,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Bật / Tắt Thông báo bài học & Lộ trình
                    Semantics(
                      label: 'Bật hoặc tắt thông báo bài học mới và nhắc nhở lộ trình',
                      selected: _isNotificationsEnabled,
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Thông báo bài học & Lộ trình',
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: _textDark,
                          ),
                        ),
                        subtitle: Text(
                          'Nhận thông báo bài học mới từ chủ kênh và nhắc nhở 24h khi lộ trình chưa hoàn thành',
                          style: GoogleFonts.inter(fontSize: 13.5, color: Colors.grey.shade600),
                        ),
                        value: _isNotificationsEnabled,
                        activeTrackColor: _amberDark,
                        onChanged: (val) async {
                          HapticFeedback.mediumImpact();
                          setState(() {
                            _isNotificationsEnabled = val;
                          });
                          await SystemSettingsManager.instance.setNotificationsEnabled(val);
                          final msg = val ? 'Đã bật thông báo bài học và lộ trình' : 'Đã tắt thông báo bài học và lộ trình';
                          SemanticsService.announce(msg, TextDirection.ltr);
                        },
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Tùy chỉnh Tốc độ đọc AI
                    Text(
                      'Tốc độ giọng đọc AI:',
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: _textDark,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: _speechRateOptions.map((rate) {
                        final isSelected = _speechRate == rate;
                        final rateLabel = rate.toString().replaceAll(RegExp(r'\.?0+$'), '');
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Semantics(
                              button: true,
                              selected: isSelected,
                              label: 'Tốc độ $rateLabel x',
                              hint: 'Chạm đúp để chọn tốc độ $rateLabel x',
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: isSelected ? _amberAccent : Colors.white,
                                  foregroundColor: _textDark,
                                  elevation: isSelected ? 2 : 0,
                                  padding: const EdgeInsets.symmetric(vertical: 11),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    side: BorderSide(
                                      color: isSelected ? _amberDark : _cardBorder,
                                      width: isSelected ? 2 : 1,
                                    ),
                                  ),
                                ),
                                onPressed: () => _saveSpeechRate(rate),
                                child: Text(
                                  '${rateLabel}x',
                                  style: GoogleFonts.inter(
                                    fontSize: 15,
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // CARD 4: Đăng xuất An toàn
              _buildCardContainer(
                child: Semantics(
                  button: true,
                  label: 'Đăng xuất tài khoản',
                  hint: 'Chạm đúp để đăng xuất khỏi ứng dụng',
                  child: InkWell(
                    onTap: _confirmLogout,
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEE2E2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.logout_rounded,
                              color: Color(0xFFDC2626),
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              'Đăng xuất tài khoản',
                              style: GoogleFonts.inter(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFFDC2626),
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 18,
                            color: Color(0xFFDC2626),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // Đệm dưới 110px để không bao giờ bị nút AI Voice che khuất
              const SizedBox(height: 110),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardContainer({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder, width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Màn hình Kênh nội dung — Mở từ tùy chọn trong Cài đặt.
/// Hỗ trợ nút Back trên Header và thao tác vuốt ngang từ trái sang phải để quay lại Cài đặt.
class ChannelScreen extends StatelessWidget {
  const ChannelScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (details) {
        if (details.primaryVelocity != null && details.primaryVelocity! > 200) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF6F5FA),
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Semantics(
            header: true,
            label: 'Màn hình Kênh nội dung',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              color: const Color(0xFFFACC15),
              child: SafeArea(
                bottom: false,
                child: Row(
                  children: [
                    Semantics(
                      button: true,
                      label: 'Trở về trang Cài đặt',
                      child: IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF111827)),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Kênh nội dung',
                      style: GoogleFonts.inter(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF111827),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        body: const ChannelTab(),
      ),
    );
  }
}

/// Skeleton Loading Animation Widget cho Thẻ Hồ sơ Cài đặt (Hallmark Redesign)
class _SettingsProfileSkeletonWidget extends StatefulWidget {
  const _SettingsProfileSkeletonWidget();

  @override
  State<_SettingsProfileSkeletonWidget> createState() => _SettingsProfileSkeletonWidgetState();
}

class _SettingsProfileSkeletonWidgetState extends State<_SettingsProfileSkeletonWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.35, end: 0.95).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _buildBox({required double width, required double height, double borderRadius = 8}) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: const Color(0xFFE2E8F0).withValues(alpha: _animation.value),
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _buildBox(width: 60, height: 60, borderRadius: 30),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildBox(width: 150, height: 18, borderRadius: 6),
              const SizedBox(height: 8),
              _buildBox(width: 190, height: 14, borderRadius: 4),
            ],
          ),
        ),
        const SizedBox(width: 10),
        _buildBox(width: 70, height: 32, borderRadius: 10),
      ],
    );
  }
}
