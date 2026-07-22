import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/services/supabase_service.dart';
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
class ChannelTab extends StatefulWidget {
  const ChannelTab({super.key});

  @override
  State<ChannelTab> createState() => _ChannelTabState();
}

class _ChannelTabState extends State<ChannelTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  static const Color _primaryBlue = Color(0xFFFACC15);
  static const Color _dangerRed = Color(0xFFDF1519);

  bool _isLoading = true;
  String? _error;
  List<_FollowedChannelItem> _channels = <_FollowedChannelItem>[];

  @override
  void initState() {
    super.initState();
    _loadFollowedChannels();
  }

  Future<void> _loadFollowedChannels() async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) {
      setState(() {
        _isLoading = false;
        _error = 'Vui lòng đăng nhập để xem các kênh đã theo dõi.';
      });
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
        return;
      }

      // 2. Lấy thông tin profiles của các creator
      final profilesResponse = await SupabaseService.client
          .from('profiles')
          .select('id, full_name, avatar_url, bio')
          .inFilter('id', followingIds);

      final rawProfiles = List<Map<String, dynamic>>.from(profilesResponse as List);
      final items = <_FollowedChannelItem>[];

      for (final profile in rawProfiles) {
        final profileId = profile['id']?.toString() ?? '';
        if (profileId.isEmpty) continue;

        final fullName = (profile['full_name'] as String?)?.trim();
        final name = (fullName != null && fullName.isNotEmpty)
            ? fullName
            : 'Kênh ẩn danh';

        // Lấy số người theo dõi của kênh
        final followerRes = await SupabaseService.client
            .from('follows')
            .select('id')
            .eq('following_id', profileId);
        final followerCount = (followerRes as List).length;

        // Lấy số bài học audio khả dụng của kênh
        final lessonRes = await SupabaseService.client
            .from('lessons')
            .select('id')
            .eq('creator_id', profileId)
            .eq('is_approved', true)
            .eq('is_hidden', false);
        final lessonCount = (lessonRes as List).length;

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
      setState(() {
        _channels = items;
        _isLoading = false;
      });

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
    final userId = SupabaseService.currentUserId;
    if (userId == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bỏ theo dõi kênh'),
        content: Text('Bạn có chắc chắn muốn bỏ theo dõi kênh "${channel.name}"?'),
        actions: [
          TextButton(
            onPressed: () {
              HapticFeedback.lightImpact();
              Navigator.of(dialogContext).pop(false);
            },
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _dangerRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              HapticFeedback.mediumImpact();
              Navigator.of(dialogContext).pop(true);
            },
            child: const Text('Bỏ theo dõi'),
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
        SnackBar(content: Text('Đã bỏ theo dõi kênh ${channel.name}')),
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
        const SnackBar(content: Text('Bỏ theo dõi thất bại, vui lòng thử lại.')),
      );
    }
  }

  void _openChannelDetail(_FollowedChannelItem channel) {
    HapticFeedback.lightImpact();
    SemanticsService.announce(
      'Mở màn hình chi tiết kênh ${channel.name}',
      TextDirection.ltr,
    );

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CreatorChannelDetailScreen(
          creatorId: channel.id,
          creatorName: channel.name,
          creatorAvatarUrl: channel.avatarUrl,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final textTheme = Theme.of(context).textTheme;

    return RefreshIndicator(
      onRefresh: _loadFollowedChannels,
      color: _primaryBlue,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: 'Trang danh sách các kênh bạn đã theo dõi',
        child: _buildBody(textTheme),
      ),
    );
  }

  Widget _buildBody(TextTheme textTheme) {
    if (_isLoading) {
      return Center(
        child: Semantics(
          label: 'Đang tải danh sách kênh theo dõi',
          child: const CircularProgressIndicator(color: _primaryBlue),
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: textTheme.bodyLarge?.copyWith(
                  fontFamily: GoogleFonts.inter().fontFamily,
                  color: Colors.red.shade700,
                ),
              ),
              const SizedBox(height: 16),
              Semantics(
                button: true,
                label: 'Thử lại',
                hint: 'Chạm đúp để tải lại danh sách kênh',
                child: ElevatedButton.icon(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    _loadFollowedChannels();
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Thử lại'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_channels.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.5,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const ExcludeSemantics(
                      child: Icon(
                        Icons.subscriptions_outlined,
                        size: 64,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Chưa theo dõi kênh nào',
                      style: textTheme.titleLarge?.copyWith(
                        fontFamily: GoogleFonts.roboto().fontFamily,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Hãy tìm kiếm các kênh học tập yêu thích và bấm "Theo dõi" để không bỏ lỡ bài giảng mới.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        fontFamily: GoogleFonts.inter().fontFamily,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: _channels.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Semantics(
              header: true,
              label: 'Danh sách ${_channels.length} kênh đã theo dõi',
              child: ExcludeSemantics(
                child: Text(
                  'Các kênh đã theo dõi (${_channels.length}):',
                  style: textTheme.titleMedium?.copyWith(
                    fontFamily: GoogleFonts.roboto().fontFamily,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
            ),
          );
        }

        final channel = _channels[index - 1];

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: MergeSemantics(
              child: Semantics(
                container: true,
                button: true,
                label:
                    'Kênh ${channel.name}. ${channel.followerCount} người theo dõi. ${channel.lessonCount} bài học audio. ${channel.bio ?? ""}. Chạm hai lần để xem chi tiết kênh.',
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _openChannelDetail(channel),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        // Avatar kênh
                        ExcludeSemantics(
                          child: CircleAvatar(
                            radius: 28,
                            backgroundColor: _primaryBlue.withOpacity(0.1),
                            backgroundImage: (channel.avatarUrl != null &&
                                    channel.avatarUrl!.isNotEmpty)
                                ? NetworkImage(channel.avatarUrl!)
                                : null,
                            child: (channel.avatarUrl == null ||
                                    channel.avatarUrl!.isEmpty)
                                ? const Icon(
                                    Icons.record_voice_over_rounded,
                                    color: _primaryBlue,
                                    size: 28,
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
                                style: textTheme.titleMedium?.copyWith(
                                  fontFamily: GoogleFonts.roboto().fontFamily,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: '${channel.followerCount} người theo dõi',
                                      style: textTheme.bodySmall?.copyWith(
                                        fontFamily: GoogleFonts.inter().fontFamily,
                                        color: Colors.grey.shade700,
                                      ),
                                    ),
                                    TextSpan(
                                      text: '  •  ${channel.lessonCount} bài audio',
                                      style: textTheme.bodySmall?.copyWith(
                                        fontFamily: GoogleFonts.inter().fontFamily,
                                        color: const Color(0xFFD97706),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (channel.bio != null && channel.bio!.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  channel.bio!,
                                  style: textTheme.bodySmall?.copyWith(
                                    fontFamily: GoogleFonts.inter().fontFamily,
                                    color: Colors.grey.shade600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Nút bỏ theo dõi
                        Semantics(
                          button: true,
                          label: 'Bỏ theo dõi kênh ${channel.name}',
                          hint: 'Chạm đúp để bỏ theo dõi kênh này',
                          child: IconButton(
                            icon: const Icon(
                              Icons.notifications_active,
                              color: Color(0xFFD97706),
                            ),
                            onPressed: () => _unfollowChannel(channel),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
