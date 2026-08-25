/* Hallmark · redesign: ChannelTab · accessibility: high contrast, 56dp touch targets, unified AppTheme colors */

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../accessibility/app_context_collector.dart';
import '../../../core/services/supabase_service.dart';
import '../../widgets/skeleton_loading.dart';
import 'channel_detail_screen.dart';

/// Class thông tin tổng quan của Kênh đã theo dõi.
class _FollowedChannelItem {
  const _FollowedChannelItem({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.bio,
    required this.followerCount,
    required this.lessonCount,
  });

  final String id;
  final String name;
  final String? avatarUrl;
  final String? bio;
  final int followerCount;
  final int lessonCount;
}

/// Tab Kênh nội dung — Hiển thị danh sách các kênh mà người dùng đã follow.
/// Thiết kế tối ưu trợ năng cho người khiếm thị & đồng nhất với màu sắc AppTheme.
class ChannelTab extends StatefulWidget {
  const ChannelTab({super.key});

  static bool isDirty = false;
  static final ValueNotifier<int> refreshNotifier = ValueNotifier<int>(0);
  static List<_FollowedChannelItem>? _cachedChannels;
  static String? _cachedUserId;

  static Function(String channelIdOrName)? activeUnfollowHandler;
  static Function(int index, String? channelName)? activeOpenChannelHandler;

  static void markDirty() {
    isDirty = true;
    _cachedChannels = null;
    _cachedUserId = null;
    refreshNotifier.value++;
  }

  static void clearCache() {
    isDirty = true;
    _cachedChannels = null;
    _cachedUserId = null;
  }

  @override
  State<ChannelTab> createState() => _ChannelTabState();
}

class _ChannelTabState extends State<ChannelTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  // Unified AppTheme Design Tokens (Golden Yellow #FACC15 & Teal #00897B)
  static const Color _yellowPrimary = Color(0xFFFACC15);
  static const Color _amberDark = Color(0xFFD97706);
  static const Color _yellowLight = Color(0xFFFEF9C3);
  static const Color _tealAccent = Color(0xFF00897B);
  static const Color _tealLight = Color(0xFFE0F2F1);
  static const Color _textDark = Color(0xFF111827);
  static const Color _dangerRed = Color(0xFFDC2626);

  bool _isLoading = ChannelTab._cachedChannels == null || ChannelTab._cachedUserId != SupabaseService.currentUserId;
  String? _error;
  List<_FollowedChannelItem> _channels = (ChannelTab._cachedUserId == SupabaseService.currentUserId ? ChannelTab._cachedChannels : null) ?? <_FollowedChannelItem>[];

  void _syncChannelContext(List<_FollowedChannelItem> channels) {
    AppContextCollector.instance.setCurrentScreen('channel_tab');
    final mapped = channels.map((c) => {
      'id': c.id,
      'name': c.name,
      'bio': c.bio,
      'followerCount': c.followerCount,
      'lessonCount': c.lessonCount,
    }).toList();
    AppContextCollector.instance.setFollowedChannels(mapped);
    AppContextCollector.instance.setVisibleAudioItems([]);
    AppContextCollector.instance.setVisiblePlaylists([]);
  }

  @override
  void initState() {
    super.initState();
    _syncChannelContext(_channels);
    ChannelTab.activeUnfollowHandler = (channelIdOrName) {
      if (!mounted || _channels.isEmpty) return;
      _FollowedChannelItem? target;
      final normSearch = channelIdOrName.toLowerCase().trim();
      for (final ch in _channels) {
        if (ch.id == channelIdOrName || ch.name.toLowerCase().contains(normSearch)) {
          target = ch;
          break;
        }
      }
      if (target != null) {
        _unfollowChannelDirect(target);
      }
    };

    ChannelTab.activeOpenChannelHandler = (index, channelName) {
      if (!mounted) return;
      _FollowedChannelItem? target;
      if (index >= 0 && index < _channels.length) {
        target = _channels[index];
      } else if (channelName != null && channelName.isNotEmpty) {
        final normSearch = channelName.toLowerCase().trim();
        for (final ch in _channels) {
          if (ch.name.toLowerCase().contains(normSearch)) {
            target = ch;
            break;
          }
        }
      }
      if (target != null) {
        _openChannelDetail(target);
      }
    };

    ChannelTab.refreshNotifier.addListener(_onRefreshSignal);
    _loadFollowedChannels();
  }

  void _onRefreshSignal() {
    if (mounted) {
      _loadFollowedChannels();
    }
  }

  @override
  void dispose() {
    ChannelTab.activeUnfollowHandler = null;
    ChannelTab.activeOpenChannelHandler = null;
    ChannelTab.refreshNotifier.removeListener(_onRefreshSignal);
    AppContextCollector.instance.resetToCurrentTabScreen();
    super.dispose();
  }

  Future<void> _unfollowChannelDirect(_FollowedChannelItem channel) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) return;

    try {
      await SupabaseService.client
          .from('follows')
          .delete()
          .eq('follower_id', userId)
          .eq('following_id', channel.id);

      HapticFeedback.mediumImpact();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã bỏ theo dõi kênh ${channel.name}'),
          backgroundColor: _dangerRed,
        ),
      );

      SemanticsService.announce(
        'Đã bỏ theo dõi kênh ${channel.name} thành công.',
        TextDirection.ltr,
      );

      _loadFollowedChannels();
    } catch (e) {
      debugPrint('[ChannelTab] Lỗi unfollow direct: $e');
    }
  }

  Future<void> _loadFollowedChannels({bool forceFetch = false}) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) {
      ChannelTab.clearCache();
      if (mounted) {
        setState(() {
          _channels = [];
          _isLoading = false;
          _error = 'Vui lòng đăng nhập để xem các kênh đã theo dõi.';
        });
      }
      return;
    }

    // Nếu người dùng hiện tại khác với người dùng trong cache -> Xóa sạch cache cũ
    if (ChannelTab._cachedUserId != userId) {
      ChannelTab._cachedChannels = null;
      ChannelTab._cachedUserId = null;
      ChannelTab.isDirty = true;
      if (mounted && _channels.isNotEmpty) {
        setState(() {
          _channels = [];
          _isLoading = true;
        });
      }
    }

    // Nếu không ép buộc fetch mới (forceFetch == false) và cache chưa dirty và đúng user -> Dùng cache
    if (!forceFetch &&
        ChannelTab._cachedChannels != null &&
        ChannelTab._cachedUserId == userId &&
        !ChannelTab.isDirty) {
      if (mounted) {
        setState(() {
          _channels = List.from(ChannelTab._cachedChannels!);
          _isLoading = false;
        });
        _syncChannelContext(_channels);
      }
      return;
    }

    if (_channels.isEmpty) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      // 1. Lấy danh sách following_id từ bảng follows
      final followsResponse = await SupabaseService.client
          .from('follows')
          .select('following_id')
          .eq('follower_id', userId);

      final followsList = List<Map<String, dynamic>>.from(followsResponse as List);

      if (followsList.isEmpty) {
        if (!mounted) return;
        setState(() {
          _channels = [];
          _isLoading = false;
        });
        _syncChannelContext([]);
        SemanticsService.announce(
          'Bạn chưa theo dõi kênh nội dung nào.',
          TextDirection.ltr,
        );
        return;
      }

      final followingIds = followsList
          .map((e) => e['following_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();

      if (followingIds.isEmpty) {
        if (!mounted) return;
        setState(() {
          _channels = [];
          _isLoading = false;
        });
        _syncChannelContext([]);
        return;
      }

      // 2. Lấy thông tin profiles của các creator
      final profilesResponse = await SupabaseService.client
          .from('profiles')
          .select('id, full_name, avatar_url, bio')
          .inFilter('id', followingIds);

      final rawProfiles = List<Map<String, dynamic>>.from(profilesResponse as List);

      // 3. Batch query đếm số follower và bài học của tất cả creator trong 2 câu SQL thay vì N+1 queries
      final followerCountsMap = <String, int>{};
      final lessonCountsMap = <String, int>{};

      final allFollowersRes = await SupabaseService.client
          .from('follows')
          .select('following_id')
          .inFilter('following_id', followingIds);

      for (final row in List<Map<String, dynamic>>.from(allFollowersRes as List)) {
        final fId = row['following_id']?.toString() ?? '';
        if (fId.isNotEmpty) {
          followerCountsMap[fId] = (followerCountsMap[fId] ?? 0) + 1;
        }
      }

      final allLessonsRes = await SupabaseService.client
          .from('lessons')
          .select('creator_id')
          .inFilter('creator_id', followingIds)
          .eq('is_approved', true)
          .eq('is_hidden', false);

      for (final row in List<Map<String, dynamic>>.from(allLessonsRes as List)) {
        final cId = row['creator_id']?.toString() ?? '';
        if (cId.isNotEmpty) {
          lessonCountsMap[cId] = (lessonCountsMap[cId] ?? 0) + 1;
        }
      }

      final items = <_FollowedChannelItem>[];

      for (final profile in rawProfiles) {
        final profileId = profile['id']?.toString() ?? '';
        if (profileId.isEmpty) continue;

        final fullName = (profile['full_name'] as String?)?.trim();
        final name = (fullName != null && fullName.isNotEmpty)
            ? fullName
            : 'Kênh giảng viên';

        final followerCount = followerCountsMap[profileId] ?? 0;
        final lessonCount = lessonCountsMap[profileId] ?? 0;

        items.add(
          _FollowedChannelItem(
            id: profileId,
            name: name,
            avatarUrl: profile['avatar_url'] as String?,
            bio: profile['bio'] as String?,
            followerCount: followerCount,
            lessonCount: lessonCount,
          ),
        );
      }

      if (!mounted) return;
      ChannelTab._cachedChannels = items;
      ChannelTab.isDirty = false;
      setState(() {
        _channels = items;
        _isLoading = false;
      });

      _syncChannelContext(_channels);

      SemanticsService.announce(
        'Đã tải danh sách ${_channels.length} kênh bạn đang theo dõi.',
        TextDirection.ltr,
      );
    } catch (e) {
      debugPrint('[ChannelTab] Lỗi tải dữ liệu: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Có lỗi xảy ra khi tải danh sách kênh theo dõi.';
      });
      HapticFeedback.vibrate();
    }
  }

  Future<void> _unfollowChannel(_FollowedChannelItem channel) async {
    HapticFeedback.mediumImpact();
    SemanticsService.announce('Hộp thoại xác nhận bỏ theo dõi kênh ${channel.name}', TextDirection.ltr);

    final userId = SupabaseService.currentUserId;
    if (userId == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.person_remove_rounded, color: _dangerRed, size: 28),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Bỏ theo dõi kênh',
                style: GoogleFonts.lexend(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: _textDark,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'Bạn có chắc chắn muốn bỏ theo dõi kênh "${channel.name}"? Bạn sẽ không nhận được thông báo bài giảng mới từ kênh này.',
          style: GoogleFonts.lexend(fontSize: 15, color: _textDark),
        ),
        actions: [
          TextButton(
            onPressed: () {
              HapticFeedback.lightImpact();
              Navigator.of(dialogContext).pop(false);
            },
            child: Text(
              'Hủy',
              style: GoogleFonts.lexend(
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
                fontSize: 16,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _dangerRed,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 2,
            ),
            onPressed: () {
              HapticFeedback.mediumImpact();
              Navigator.of(dialogContext).pop(true);
            },
            child: Text(
              'Bỏ theo dõi',
              style: GoogleFonts.lexend(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await SupabaseService.client
          .from('follows')
          .delete()
          .eq('follower_id', userId)
          .eq('following_id', channel.id);

      HapticFeedback.mediumImpact();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã bỏ theo dõi kênh ${channel.name}'),
          backgroundColor: _dangerRed,
        ),
      );

      SemanticsService.announce(
        'Đã bỏ theo dõi kênh ${channel.name} thành công.',
        TextDirection.ltr,
      );

      _loadFollowedChannels();
    } catch (e) {
      debugPrint('[ChannelTab] Lỗi unfollow: $e');
      HapticFeedback.vibrate();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bỏ theo dõi thất bại, vui lòng thử lại.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  void _openChannelDetail(_FollowedChannelItem channel) async {
    HapticFeedback.lightImpact();
    SemanticsService.announce(
      'Mở màn hình chi tiết kênh ${channel.name}',
      TextDirection.ltr,
    );

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CreatorChannelDetailScreen(
          creatorId: channel.id,
          creatorName: channel.name,
          creatorAvatarUrl: channel.avatarUrl,
        ),
      ),
    );

    ChannelTab.markDirty();
    _loadFollowedChannels(forceFetch: true);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    _syncChannelContext(_channels);
    final textTheme = Theme.of(context).textTheme;

    return RefreshIndicator(
      onRefresh: () => _loadFollowedChannels(forceFetch: true),
      color: _amberDark,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: 'Trang danh sách các kênh nội dung bạn đang theo dõi',
        child: _buildBody(textTheme),
      ),
    );
  }

  Widget _buildBody(TextTheme textTheme) {
    if (_isLoading) {
      return const ChannelTabSkeleton();
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 56),
              const SizedBox(height: 16),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: GoogleFonts.lexend(
                  fontSize: 16,
                  color: Colors.red.shade700,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 20),
              Semantics(
                button: true,
                label: 'Thử lại tải danh sách kênh',
                hint: 'Chạm đúp để thử lại',
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _yellowPrimary,
                    foregroundColor: _textDark,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    _loadFollowedChannels();
                  },
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text('Thử lại', style: GoogleFonts.lexend(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      children: [
        // Section Title (Đồng nhất với AppTheme)
        Semantics(
          header: true,
          label: 'Các kênh bạn đang theo dõi (${_channels.length} kênh)',
          child: ExcludeSemantics(
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 22,
                  decoration: BoxDecoration(
                    color: _amberDark,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Kênh đã theo dõi (${_channels.length})',
                  style: GoogleFonts.lexend(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: _textDark,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Channels List / Empty State
        if (_channels.isEmpty)
          _buildEmptyState()
        else
          ..._channels.map((channel) => _buildChannelCard(channel)),
      ],
    );
  }

  /// Visual Card cho từng Kênh giảng viên với màu chuẩn AppTheme
  Widget _buildChannelCard(_FollowedChannelItem channel) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Main Card Clickable Area
              Expanded(
                child: MergeSemantics(
                  child: Semantics(
                    container: true,
                    button: true,
                    label:
                        'Kênh ${channel.name}. ${channel.followerCount} người theo dõi. ${channel.lessonCount} bài học audio. ${channel.bio ?? ""}. Chạm hai lần để vào nghe kênh.',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _openChannelDetail(channel),
                      child: Row(
                        children: [
                          // Avatar Kênh với vòng viền vàng nhạt / icon micro
                          ExcludeSemantics(
                            child: Container(
                              width: 58,
                              height: 58,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: _amberDark, width: 2),
                                image: (channel.avatarUrl != null && channel.avatarUrl!.isNotEmpty)
                                    ? DecorationImage(
                                        image: NetworkImage(channel.avatarUrl!),
                                        fit: BoxFit.cover,
                                      )
                                    : null,
                                color: _yellowLight,
                              ),
                              child: (channel.avatarUrl == null || channel.avatarUrl!.isEmpty)
                                  ? const Icon(
                                      Icons.record_voice_over_rounded,
                                      color: _amberDark,
                                      size: 30,
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 14),

                          // Thông tin kênh
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  channel.name,
                                  style: GoogleFonts.lexend(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: _textDark,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: _yellowLight,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '${channel.followerCount} người theo dõi',
                                        style: GoogleFonts.lexend(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: _amberDark,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: _tealLight,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '${channel.lessonCount} bài audio',
                                        style: GoogleFonts.lexend(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: _tealAccent,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (channel.bio != null && channel.bio!.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    channel.bio!,
                                    style: GoogleFonts.lexend(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 8),

              // Nút Bỏ theo dõi riêng biệt (Không bị gộp Semantics vào Card)
              Semantics(
                button: true,
                label: 'Bỏ theo dõi kênh ${channel.name}',
                hint: 'Chạm đúp để hủy theo dõi kênh này',
                child: Material(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _unfollowChannel(channel),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Icon(
                        Icons.notifications_active_rounded,
                        color: _dangerRed,
                        size: 24,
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

  /// Empty state sinh động cho Kênh
  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          const ExcludeSemantics(
            child: Icon(
              Icons.subscriptions_outlined,
              size: 64,
              color: _amberDark,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Chưa theo dõi kênh nào',
            style: GoogleFonts.lexend(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Hãy khám phá và bấm "Theo dõi" các giảng viên yêu thích để nhận bài học mới nhất.',
            textAlign: TextAlign.center,
            style: GoogleFonts.lexend(
              fontSize: 14,
              color: Colors.grey.shade700,
            ),
          ),
        ],
      ),
    );
  }
}

