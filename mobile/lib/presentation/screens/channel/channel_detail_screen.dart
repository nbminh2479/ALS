import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../accessibility/app_context_collector.dart';
import '../../../accessibility/system_settings_manager.dart';
import '../../../core/services/community_service.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/utils/app_formatter.dart';
import '../audio/audio_screen.dart';
import '../community/community_detail_screen.dart';
import '../playlist/playlist_detail_screen.dart';
import '../../widgets/skeleton_loading.dart';
import '../../widgets/report_channel_dialog.dart';
import 'channel_tab.dart';

/// Màn hình Chi tiết Kênh Tác giả — Redesigned với Hallmark Design & Mobile Accessibility
class CreatorChannelDetailScreen extends StatefulWidget {
  const CreatorChannelDetailScreen({
    super.key,
    required this.creatorId,
    this.creatorName,
    this.creatorAvatarUrl,
    this.currentLessonId,
  });

  final String creatorId;
  final String? creatorName;
  final String? creatorAvatarUrl;
  final String? currentLessonId;

  static Function(int tabIndex)? activeSwitchTabHandler;
  static VoidCallback? activeToggleFollowHandler;
  static Function(bool? targetFollow)? activeToggleFollowWithParamHandler;
  static VoidCallback? activeReportChannelHandler;

  static void clearCache() {
    _CreatorChannelDetailScreenState._cache.clear();
  }

  static void markDirty(String? creatorId) {
    if (creatorId != null) {
      _CreatorChannelDetailScreenState._cache.remove(creatorId);
    } else {
      _CreatorChannelDetailScreenState._cache.clear();
    }
  }

  @override
  State<CreatorChannelDetailScreen> createState() => _CreatorChannelDetailScreenState();
}

class _CreatorChannelDetailScreenState extends State<CreatorChannelDetailScreen>
    with SingleTickerProviderStateMixin {
  // Design Tokens (Golden Yellow #FACC15, Teal #00897B, Dark #111827)
  static const Color _yellowPrimary = Color(0xFFFACC15);
  static const Color _amberDark = Color(0xFFD97706);
  static const Color _tealAccent = Color(0xFF00897B);
  static const Color _textDark = Color(0xFF111827);

  bool _isLoading = true;
  String? _error;
  bool _isFollowing = false;
  bool _isFollowLoading = false;
  int _activeTabIndex = 0; // 0: Audio, 1: Playlists

  late TabController _tabController;
  _CreatorChannelSummary? _channel;
  int _lessonsDisplayLimit = 12;
  List<_ChannelLesson> _lessons = <_ChannelLesson>[];
  List<_PublicPlaylist> _playlists = <_PublicPlaylist>[];

  // Community state
  CommunityInfo? _community;
  CommunityMemberStatus? _memberStatus;

  final ScrollController _scrollController = ScrollController();

  static final Map<String, _ChannelDataCache> _cache = {};

  @override
  void initState() {
    super.initState();
    AppContextCollector.instance.registerScrollController(_scrollController, screenKey: 'creator_channel');
    CreatorChannelDetailScreen.activeSwitchTabHandler = (index) {
      if (mounted && index >= 0 && index < 2) {
        _tabController.animateTo(index);
        setState(() {
          _activeTabIndex = index;
        });
        _updateChannelContext();
      }
    };
    CreatorChannelDetailScreen.activeToggleFollowHandler = () {
      if (mounted) _toggleFollow();
    };
    CreatorChannelDetailScreen.activeToggleFollowWithParamHandler = (targetFollow) {
      if (mounted) _toggleFollow(setFollow: targetFollow);
    };
    CreatorChannelDetailScreen.activeReportChannelHandler = () {
      if (mounted) _openReportChannelModal();
    };

    AppContextCollector.instance.setCurrentScreen(
      'creator_channel',
      channelName: widget.creatorName ?? 'Tác giả',
    );
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        setState(() {
          _activeTabIndex = _tabController.index;
        });
        HapticFeedback.lightImpact();
        _announceTabChange();
        _updateChannelContext();
      }
    });

    final cached = _cache[widget.creatorId];
    if (cached != null) {
      _channel = cached.channel;
      _lessons = cached.lessons;
      _playlists = cached.playlists;
      _isFollowing = cached.isFollowing;
      _community = cached.community;
      _memberStatus = cached.memberStatus;
      _isLoading = false;
      _loadChannelData(silent: true);
    } else {
      final initialName = widget.creatorName?.trim().isNotEmpty == true
          ? widget.creatorName!.trim()
          : 'Tác giả';
      _channel = _CreatorChannelSummary(
        id: widget.creatorId,
        name: initialName,
        avatarUrl: widget.creatorAvatarUrl,
        bio: null,
        followerCount: 0,
      );
      _isLoading = true;
      _loadChannelData(silent: false);
    }
  }

  @override
  void dispose() {
    CreatorChannelDetailScreen.activeSwitchTabHandler = null;
    CreatorChannelDetailScreen.activeToggleFollowHandler = null;
    CreatorChannelDetailScreen.activeToggleFollowWithParamHandler = null;
    CreatorChannelDetailScreen.activeReportChannelHandler = null;
    AppContextCollector.instance.unregisterScrollController(_scrollController, screenKey: 'creator_channel');
    _scrollController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _openReportChannelModal() async {
    HapticFeedback.mediumImpact();
    await ReportChannelDialog.show(
      context,
      creatorId: widget.creatorId,
      creatorName: _channel?.name ?? widget.creatorName ?? 'Tác giả',
      creatorAvatarUrl: _channel?.avatarUrl ?? widget.creatorAvatarUrl,
    );
  }

  void _announceTabChange() {
    final tabName = _activeTabIndex == 0 ? 'Bài học Audio' : 'Danh sách phát Playlist';
    SemanticsService.announce('Đã chuyển sang tab $tabName', TextDirection.ltr);
  }

  Future<void> _loadChannelData({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final currentUserId = SupabaseService.currentUserId;

      // ─── TIER 1: Tải song song tất cả các truy vấn độc lập ───
      final results = await Future.wait<dynamic>([
        // 0: Profile tác giả
        SupabaseService.client
            .from('profiles')
            .select('full_name, avatar_url, bio')
            .eq('id', widget.creatorId)
            .maybeSingle()
            .then<dynamic>((v) => v, onError: (_) => null),

        // 1: Số lượng follower
        SupabaseService.client
            .from('follows')
            .select('id')
            .eq('following_id', widget.creatorId)
            .then<dynamic>((v) => v, onError: (_) => <Map<String, dynamic>>[]),

        // 2: Kiểm tra follow của user hiện tại
        currentUserId != null
            ? SupabaseService.client
                .from('follows')
                .select('id')
                .eq('follower_id', currentUserId)
                .eq('following_id', widget.creatorId)
                .maybeSingle()
                .then<dynamic>((v) => v, onError: (_) => null)
            : Future<dynamic>.value(null),

        // 3: Danh sách bài Audio công khai
        SupabaseService.client
            .from('lessons')
            .select('id, title, description, duration_seconds, listen_count, created_at, topics(name)')
            .eq('creator_id', widget.creatorId)
            .eq('is_approved', true)
            .eq('is_hidden', false)
            .order('created_at', ascending: false)
            .limit(50)
            .then<dynamic>((v) => v, onError: (_) => <Map<String, dynamic>>[]),

        // 4: Danh sách phát công khai
        SupabaseService.client
            .from('playlists')
            .select('id, name, description, created_at')
            .eq('owner_id', widget.creatorId)
            .eq('is_public', true)
            .order('created_at', ascending: false)
            .limit(50)
            .then<dynamic>((v) => v, onError: (_) => <Map<String, dynamic>>[]),

        // 5: Thông tin Cộng đồng
        CommunityService.instance
            .getCommunityByCreator(widget.creatorId)
            .then<dynamic>((v) => v, onError: (_) => null),
      ]);

      final profileResponse = results[0];
      final followerResponse = results[1] as List? ?? [];
      final followCheck = results[2];
      final rawLessons = List<Map<String, dynamic>>.from((results[3] as List?) ?? []);
      final rawPlaylists = List<Map<String, dynamic>>.from((results[4] as List?) ?? []);
      final community = results[5] as CommunityInfo?;

      final bool isFollowing = followCheck != null;
      final lessonIds = rawLessons.map((e) => e['id']?.toString() ?? '').where((id) => id.isNotEmpty).toList();
      final playlistIds = rawPlaylists.map((p) => p['id']?.toString() ?? '').where((id) => id.isNotEmpty).toList();

      // ─── TIER 2: Tải song song các truy vấn phụ thuộc (Batch gom nhóm, 0 query thừa) ───
      final tier2Results = await Future.wait<dynamic>([
        // 0: Batch đếm số lượng bài trong mỗi playlist (thay thế hoàn toàn vòng lặp N+1)
        playlistIds.isNotEmpty
            ? SupabaseService.client
                .from('playlist_items')
                .select('playlist_id')
                .inFilter('playlist_id', playlistIds)
                .then<dynamic>((v) => v, onError: (_) => <Map<String, dynamic>>[])
            : Future<dynamic>.value(<Map<String, dynamic>>[]),

        // 1: Batch đếm like cho từng bài học
        lessonIds.isNotEmpty
            ? SupabaseService.client
                .from('playlist_items')
                .select('lesson_id, playlists!inner(is_default_favorite)')
                .inFilter('lesson_id', lessonIds)
                .eq('playlists.is_default_favorite', true)
                .then<dynamic>((v) => v, onError: (_) => <Map<String, dynamic>>[])
            : Future<dynamic>.value(<Map<String, dynamic>>[]),

        // 2: Trạng thái thành viên trong cộng đồng (nếu có cộng đồng)
        community != null
            ? CommunityService.instance
                .getMemberStatus(community.id)
                .then<dynamic>((v) => v, onError: (_) => null)
            : Future<dynamic>.value(null),
      ]);

      // Xử lý playlist item counts
      final playlistCountById = <String, int>{};
      final rawItems = List<Map<String, dynamic>>.from((tier2Results[0] as List?) ?? []);
      for (final row in rawItems) {
        final plId = row['playlist_id']?.toString() ?? '';
        if (plId.isNotEmpty) {
          playlistCountById[plId] = (playlistCountById[plId] ?? 0) + 1;
        }
      }

      // Xử lý like counts
      final likeCounts = <String, int>{};
      final rawLikes = List<Map<String, dynamic>>.from((tier2Results[1] as List?) ?? []);
      for (final row in rawLikes) {
        final lId = row['lesson_id']?.toString() ?? '';
        if (lId.isNotEmpty) {
          likeCounts[lId] = (likeCounts[lId] ?? 0) + 1;
        }
      }

      final memberStatus = tier2Results[2] as CommunityMemberStatus?;

      final profileMap = profileResponse is Map<String, dynamic>
          ? profileResponse
          : <String, dynamic>{};

      final creatorName = (profileMap['full_name'] as String?)?.trim();
      final creatorAvatarUrl = (profileMap['avatar_url'] as String?)?.trim();
      final creatorBio = (profileMap['bio'] as String?)?.trim();

      final channel = _CreatorChannelSummary(
        id: widget.creatorId,
        name: (creatorName != null && creatorName.isNotEmpty)
            ? creatorName
            : (widget.creatorName?.trim().isNotEmpty == true
                ? widget.creatorName!.trim()
                : 'Tác giả'),
        avatarUrl: (creatorAvatarUrl != null && creatorAvatarUrl.isNotEmpty)
            ? creatorAvatarUrl
            : widget.creatorAvatarUrl,
        bio: (creatorBio != null && creatorBio.isNotEmpty) ? creatorBio : null,
        followerCount: followerResponse.length,
      );

      final lessons = rawLessons
          .map((raw) {
            final id = raw['id']?.toString() ?? '';
            return _ChannelLesson.fromJson(
              Map<String, dynamic>.from(raw),
              likeCount: likeCounts[id] ?? 0,
            );
          })
          .toList();

      final playlists = rawPlaylists
          .map((raw) => _PublicPlaylist.fromJson(
                raw,
                itemCount: playlistCountById[raw['id']?.toString() ?? ''] ?? 0,
              ))
          .toList();

      // Lưu vào cache
      _cache[widget.creatorId] = _ChannelDataCache(
        channel: channel,
        lessons: lessons,
        playlists: playlists,
        isFollowing: isFollowing,
        community: community,
        memberStatus: memberStatus,
        timestamp: DateTime.now(),
      );

      if (!mounted) return;
      setState(() {
        _channel = channel;
        _lessons = lessons;
        _playlists = playlists;
        _isFollowing = isFollowing;
        _community = community;
        _memberStatus = memberStatus;
        _isLoading = false;
      });

      AppContextCollector.instance.setVisibleAudioItems(
        _lessons.map((l) => {
          'id': l.id,
          'title': l.title,
          'creatorName': channel.name,
        }).toList(),
      );

      _updateChannelContext();

      if (!silent) {
        if (community != null && community.isFrozen) {
          final lockNotice = 'Lưu ý: Cộng đồng thi đua của kênh ${channel.name} hiện đang bị khóa. Lý do: ${community.freezeReason ?? "Vi phạm quy chế"}.';
          SemanticsService.announce(lockNotice, TextDirection.ltr);
          SystemSettingsManager.instance.speak(lockNotice);
        } else {
          SemanticsService.announce(
            'Kênh ${channel.name} có ${lessons.length} bài audio và ${playlists.length} danh sách phát.',
            TextDirection.ltr,
          );
        }
      }
    } catch (e) {
      debugPrint('[CreatorChannelDetailScreen] Lỗi nạp dữ liệu kênh: $e');
      if (!mounted) return;
      if (!silent || _channel == null) {
        setState(() {
          _isLoading = false;
          _error = 'Có lỗi xảy ra khi tải dữ liệu kênh tác giả.';
        });
      }
    }
  }

  void _updateChannelContext() {
    if (_channel == null) return;
    AppContextCollector.instance.setCreatorChannelContext(
      activeTab: _activeTabIndex,
      summary: {
        'id': _channel!.id,
        'name': _channel!.name,
        'bio': _channel!.bio ?? '',
        'followerCount': _channel!.followerCount,
        'isFollowing': _isFollowing,
      },
      roadmaps: const [],
      topMembers: const [],
      community: _community != null ? {
        'id': _community!.id,
        'name': _community!.name,
        'tier': _community!.tier,
        'totalPoints': _community!.totalPoints,
        'seasonPoints': _community!.seasonPoints,
        'isFrozen': _community!.isFrozen,
        'freezeReason': _community!.freezeReason,
        'isMember': _memberStatus?.isMember ?? false,
      } : null,
    );
  }

  Future<void> _toggleFollow({bool? setFollow}) async {
    final currentUserId = SupabaseService.currentUserId;
    if (currentUserId == null || _channel == null) {
      await SystemSettingsManager.instance.speak('Vui lòng đăng nhập để thực hiện thao tác.');
      return;
    }

    if (currentUserId == widget.creatorId) {
      await SystemSettingsManager.instance.speak('Bạn không thể theo dõi kênh của chính mình.');
      return;
    }

    final targetState = setFollow ?? !_isFollowing;
    if (_isFollowing == targetState) {
      final msg = targetState
          ? 'Bạn đã theo dõi kênh ${_channel!.name} từ trước.'
          : 'Bạn chưa theo dõi kênh ${_channel!.name} để hủy theo dõi.';
      await SystemSettingsManager.instance.speak(msg);
      return;
    }

    setState(() {
      _isFollowLoading = true;
    });

    try {
      if (targetState) {
        await SupabaseService.client.from('follows').insert({
          'follower_id': currentUserId,
          'following_id': widget.creatorId,
        });
      } else {
        await SupabaseService.client
            .from('follows')
            .delete()
            .eq('follower_id', currentUserId)
            .eq('following_id', widget.creatorId);
      }

      HapticFeedback.mediumImpact();
      if (!mounted) return;
      setState(() {
        _isFollowing = targetState;
        _channel = _CreatorChannelSummary(
          id: _channel!.id,
          name: _channel!.name,
          avatarUrl: _channel!.avatarUrl,
          bio: _channel!.bio,
          followerCount: targetState
              ? _channel!.followerCount + 1
              : math.max(_channel!.followerCount - 1, 0),
        );
      });
      _updateChannelContext();
      ChannelTab.markDirty();

      final cached = _cache[widget.creatorId];
      if (cached != null) {
        _cache[widget.creatorId] = _ChannelDataCache(
          channel: _channel!,
          lessons: cached.lessons,
          playlists: cached.playlists,
          isFollowing: targetState,
          community: cached.community,
          memberStatus: cached.memberStatus,
          timestamp: DateTime.now(),
        );
      }

      final msg = targetState
          ? 'Đã theo dõi thành công kênh ${_channel!.name}.'
          : 'Đã bỏ theo dõi kênh ${_channel!.name} thành công.';
      SemanticsService.announce(msg, TextDirection.ltr);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    } catch (e) {
      debugPrint('[CreatorChannelDetailScreen] Lỗi theo dõi kênh: $e');
      HapticFeedback.vibrate();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Thao tác không thành công, vui lòng thử lại.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isFollowLoading = false;
        });
      }
    }
  }

  void _onPlayAudio(_ChannelLesson lesson) {
    HapticFeedback.lightImpact();

    if (lesson.id == widget.currentLessonId) {
      SemanticsService.announce('Đang phát bài học này.', TextDirection.ltr);
      Navigator.of(context).pop(lesson.id);
      return;
    }

    SemanticsService.announce('Mở phát bài audio ${lesson.title}', TextDirection.ltr);

    if (widget.currentLessonId != null) {
      Navigator.of(context).pop(lesson.id);
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => AudioScreenWidget(lessonId: lesson.id),
        ),
      );
    }
  }



  void _openPlaylist(_PublicPlaylist playlist) {
    HapticFeedback.lightImpact();
    SemanticsService.announce(
      'Mở danh sách phát ${playlist.name}',
      TextDirection.ltr,
    );

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlaylistDetailScreen(
          playlistId: playlist.id,
          playlistName: playlist.name,
        ),
      ),
    );
  }

  String _formatDate(DateTime time) {
    final dd = time.day.toString().padLeft(2, '0');
    final mm = time.month.toString().padLeft(2, '0');
    final yyyy = time.year.toString().padLeft(4, '0');
    return '$dd/$mm/$yyyy';
  }

  String _formatDuration(int totalSeconds) {
    final clamped = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = clamped ~/ 3600;
    final minutes = (clamped % 3600) ~/ 60;
    final seconds = clamped % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final channel = _channel;

    return GestureDetector(
      onHorizontalDragEnd: (details) {
        if (details.primaryVelocity != null && details.primaryVelocity! > 250) {
          HapticFeedback.lightImpact();
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF3F1FA),
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: AppBar(
            backgroundColor: _yellowPrimary,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: _textDark, size: 28),
              onPressed: () {
                HapticFeedback.lightImpact();
                Navigator.of(context).pop();
              },
            ),
            centerTitle: true,
            title: Semantics(
              header: true,
              label: 'Kênh tác giả ${channel?.name ?? ""}',
              child: Text(
                'Kênh tác giả',
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: _textDark,
                ),
              ),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.flag_outlined, color: _textDark, size: 24),
                tooltip: 'Báo cáo kênh tác giả',
                onPressed: _openReportChannelModal,
              ),
            ],
          ),
        ),
        body: SafeArea(
          child: _isLoading
              ? const ChannelDetailSkeleton()
              : _error != null
                  ? _buildErrorState()
                  : channel == null
                      ? const Center(child: Text('Không tìm thấy thông tin kênh tác giả.'))
                      : RefreshIndicator(
                          onRefresh: _loadChannelData,
                          color: _yellowPrimary,
                          child: CustomScrollView(
                            controller: _scrollController,
                            physics: const AlwaysScrollableScrollPhysics(),
                            slivers: [
                              // 1. Profile Header Banner
                              SliverToBoxAdapter(
                                child: _buildProfileHeader(channel),
                              ),

                              // 2. Thẻ Cộng Đồng Thi Đua của Tác giả (Dẫn sang CommunityDetailScreen)
                              if (_community != null)
                                SliverToBoxAdapter(
                                  child: _buildCommunityChannelCard(_community!),
                                ),

                              // 3. Sticky Tab Bar Kênh Tác Giả (Bài học & Playlists)
                              SliverPersistentHeader(
                                pinned: true,
                                delegate: _SliverTabBarDelegate(
                                  TabBar(
                                    controller: _tabController,
                                    indicatorColor: _amberDark,
                                    indicatorWeight: 3.5,
                                    labelColor: _amberDark,
                                    unselectedLabelColor: Colors.grey.shade700,
                                    labelStyle: GoogleFonts.lexend(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    unselectedLabelStyle: GoogleFonts.lexend(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    tabs: [
                                      Tab(text: '📻 Bài học (${_lessons.length})'),
                                      Tab(text: '📑 Playlist (${_playlists.length})'),
                                    ],
                                  ),
                                ),
                              ),

                              // 4. Tab Body Content của Kênh
                              SliverPadding(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                sliver: _activeTabIndex == 0
                                    ? _buildLessonsSliverList()
                                    : _buildPlaylistsSliverList(),
                              ),
                            ],
                          ),
                        ),
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded, color: Colors.red, size: 54),
            const SizedBox(height: 16),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: GoogleFonts.lexend(fontSize: 16, color: Colors.red.shade700),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _yellowPrimary,
                foregroundColor: _textDark,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                HapticFeedback.lightImpact();
                _loadChannelData();
              },
              icon: const Icon(Icons.refresh),
              label: Text('Thử lại', style: GoogleFonts.lexend(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  /// Visual Banner Header cho Kênh tác giả
  Widget _buildProfileHeader(_CreatorChannelSummary channel) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5E7EB), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Row Avatar + Tên + Nút theo dõi
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Avatar lớn trợ năng
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.amber.shade100,
                  border: Border.all(color: _yellowPrimary, width: 2.5),
                ),
                child: ClipOval(
                  child: channel.avatarUrl != null && channel.avatarUrl!.isNotEmpty
                      ? Image.network(
                          channel.avatarUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _buildAvatarFallback(channel.name),
                        )
                      : _buildAvatarFallback(channel.name),
                ),
              ),
              const SizedBox(width: 16),

              // Thông tin tác giả
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      channel.name,
                      style: GoogleFonts.lexend(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: _textDark,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),

                    // Badges thông số
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade50,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.amber.shade200),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.people_rounded, size: 14, color: _amberDark),
                              const SizedBox(width: 4),
                              Text(
                                '${channel.followerCount} người theo dõi',
                                style: GoogleFonts.lexend(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: _amberDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Nút Theo dõi / Đang theo dõi (Chịu tác động Accessibility)
          Semantics(
            button: true,
            selected: _isFollowing,
            label: _isFollowing ? 'Kênh ${channel.name}. Đang theo dõi' : 'Theo dõi kênh ${channel.name}',
            hint: _isFollowing ? 'Chạm đúp để bỏ theo dõi' : 'Chạm đúp để theo dõi',
            child: ExcludeSemantics(
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: _isFollowing
                    ? OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: _tealAccent, width: 2),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          backgroundColor: _tealAccent.withValues(alpha: 0.08),
                        ),
                        onPressed: _isFollowLoading ? null : _toggleFollow,
                        icon: _isFollowLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: _tealAccent),
                              )
                            : const Icon(Icons.check_circle_rounded, color: _tealAccent, size: 22),
                        label: Text(
                          'Đang theo dõi',
                          style: GoogleFonts.lexend(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: _tealAccent,
                          ),
                        ),
                      )
                    : ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _yellowPrimary,
                          foregroundColor: _textDark,
                          elevation: 2,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: _isFollowLoading ? null : _toggleFollow,
                        icon: _isFollowLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: _textDark),
                              )
                            : const Icon(Icons.person_add_alt_1_rounded, color: _textDark, size: 22),
                        label: Text(
                          'Theo dõi',
                          style: GoogleFonts.lexend(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: _textDark,
                          ),
                        ),
                      ),
              ),
            ),
          ),

          // Bio của tác giả nếu có
          if (channel.bio != null && channel.bio!.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Text(
                channel.bio!,
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  color: Colors.grey.shade800,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }


  Widget _buildCommunityChannelCard(CommunityInfo community) {
    final isMember = _memberStatus?.isMember ?? false;

    final tierColors = <String, Color>{
      'Bronze': const Color(0xFFCD7F32),
      'Silver': const Color(0xFFC0C0C0),
      'Gold': const Color(0xFFFFD700),
      'Platinum': const Color(0xFFE5E4E2),
      'Diamond': const Color(0xFF00FFFF),
    };
    final tierColor = tierColors[community.tier] ?? _yellowPrimary;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0C0A1C),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _yellowPrimary.withValues(alpha: 0.35),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _yellowPrimary.withValues(alpha: 0.2),
                  border: Border.all(color: _yellowPrimary, width: 1.5),
                ),
                child: const Center(
                  child: Icon(Icons.emoji_events_rounded, color: _yellowPrimary, size: 22),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CỘNG ĐỒNG THI ĐUA CỦA TÁC GIẢ',
                      style: GoogleFonts.lexend(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: _yellowPrimary,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      community.name,
                      style: GoogleFonts.lexend(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: tierColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: tierColor, width: 1),
                ),
                child: Text(
                  community.tier,
                  style: GoogleFonts.lexend(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: tierColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TỔNG ĐIỂM MÙA GIẢI',
                      style: GoogleFonts.lexend(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.grey.shade400,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${formatNumber(community.seasonPoints)} XP',
                      style: GoogleFonts.lexend(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: _yellowPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CommunityDetailScreen(
                        communityId: community.id,
                        creatorId: widget.creatorId,
                        communityName: community.name,
                      ),
                    ),
                  ).then((_) => _loadChannelData());
                },
                icon: const Icon(Icons.arrow_forward_rounded, size: 16, color: Colors.black),
                label: Text(
                  isMember ? 'Vào xem' : 'Khám phá',
                  style: GoogleFonts.lexend(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _yellowPrimary,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 2,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarFallback(String name) {
    final letter = name.isNotEmpty ? name.characters.first.toUpperCase() : 'T';
    return Container(
      color: Colors.amber.shade100,
      alignment: Alignment.center,
      child: Text(
        letter,
        style: GoogleFonts.lexend(
          fontSize: 28,
          fontWeight: FontWeight.bold,
          color: _amberDark,
        ),
      ),
    );
  }

  /// Danh sách Audio của tác giả
  Widget _buildLessonsSliverList() {
    if (_lessons.isEmpty) {
      return SliverToBoxAdapter(
        child: Container(
          padding: const EdgeInsets.all(24),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              const Icon(Icons.audiotrack_rounded, size: 48, color: Colors.grey),
              const SizedBox(height: 12),
              Text(
                'Tác giả chưa đăng bài audio công khai nào.',
                style: GoogleFonts.lexend(fontSize: 15, color: Colors.grey.shade700),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 24),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final displayedCount = _lessons.length < _lessonsDisplayLimit
                ? _lessons.length
                : _lessonsDisplayLimit;

            if (index < displayedCount) {
              final lesson = _lessons[index];
              final isCurrent = lesson.id == widget.currentLessonId;

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isCurrent ? _yellowPrimary : const Color(0xFFE5E7EB),
                    width: isCurrent ? 2.0 : 1.2,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x06000000),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Material(
                    color: Colors.transparent,
                    child: Semantics(
                      container: true,
                      button: true,
                      selected: isCurrent,
                      label:
                          'Bài audio ${lesson.title}. ${isCurrent ? "Đang phát bài này." : ""} ${lesson.topicName != null ? "Chủ đề ${lesson.topicName}." : ""} ${lesson.listenCount} lượt nghe. ${lesson.likeCount} lượt thích. Thời lượng ${formatDurationSpoken(lesson.durationSeconds)}. Đăng ngày ${_formatDate(lesson.createdAt)}.',
                      onTap: () => _onPlayAudio(lesson),
                      child: ExcludeSemantics(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _onPlayAudio(lesson),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                // Nội dung bài học (Bên trái)
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        lesson.title,
                                        style: GoogleFonts.inter(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: _textDark,
                                          height: 1.3,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      if (lesson.topicName != null && lesson.topicName!.isNotEmpty) ...[
                                        const SizedBox(height: 5),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFEF3C7),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            lesson.topicName!,
                                            style: GoogleFonts.inter(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color: const Color(0xFFD97706),
                                            ),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 8),

                                      // Lượt nghe, Lượt thích & Thời lượng
                                      Row(
                                        children: [
                                          const Icon(Icons.headphones_rounded, size: 13, color: Color(0xFF4B5563)),
                                          const SizedBox(width: 3),
                                          Text(
                                            '${lesson.listenCount}',
                                            style: GoogleFonts.inter(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color: const Color(0xFF4B5563),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          const Icon(Icons.favorite_rounded, size: 13, color: Colors.red),
                                          const SizedBox(width: 3),
                                          Text(
                                            '${lesson.likeCount}',
                                            style: GoogleFonts.inter(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.red,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          const Icon(Icons.access_time_rounded, size: 13, color: Color(0xFF4B5563)),
                                          const SizedBox(width: 3),
                                          Text(
                                            _formatDuration(lesson.durationSeconds),
                                            style: GoogleFonts.inter(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color: const Color(0xFF4B5563),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),

                                // Icon Nút phát Vàng tròn nổi bật (Bên phải)
                                ExcludeSemantics(
                                  child: Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: _yellowPrimary,
                                      boxShadow: [
                                        BoxShadow(
                                          color: _yellowPrimary.withValues(alpha: 0.35),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      isCurrent ? Icons.volume_up_rounded : Icons.play_arrow_rounded,
                                      color: _textDark,
                                      size: 28,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }

            // Nút Tải thêm bài giảng của kênh
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Semantics(
                button: true,
                label: 'Tải thêm 12 bài giảng audio tiếp theo',
                hint: 'Chạm đúp để xem thêm bài giảng audio của tác giả',
                child: OutlinedButton.icon(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    setState(() {
                      _lessonsDisplayLimit += 12;
                    });
                  },
                  icon: const Icon(Icons.expand_more_rounded, color: _textDark, size: 20),
                  label: Text(
                    'Tải thêm bài giảng (${_lessons.length - displayedCount} bài còn lại)',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: _textDark,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFFE5E7EB), width: 1.2),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            );
          },
          childCount: _lessons.length > _lessonsDisplayLimit
              ? _lessonsDisplayLimit + 1
              : _lessons.length,
        ),
      ),
    );
  }

  /// Danh sách Playlist công khai
  Widget _buildPlaylistsSliverList() {
    if (_playlists.isEmpty) {
      return SliverToBoxAdapter(
        child: Container(
          padding: const EdgeInsets.all(24),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              const Icon(Icons.queue_music_rounded, size: 48, color: Colors.grey),
              const SizedBox(height: 12),
              Text(
                'Tác giả chưa tạo danh sách phát công khai nào.',
                style: GoogleFonts.lexend(fontSize: 15, color: Colors.grey.shade700),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final playlist = _playlists[index];

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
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
              borderRadius: BorderRadius.circular(16),
              child: MergeSemantics(
                child: Semantics(
                  container: true,
                  button: true,
                  label:
                      'Danh sách phát ${playlist.name}. Có ${playlist.itemCount} audio. ${playlist.description ?? ""}. Chạm hai lần để xem chi tiết.',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _openPlaylist(playlist),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          // Icon Playlist Badge
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: _tealAccent.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.queue_music_rounded,
                              color: _tealAccent,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 14),

                          // Thông tin Playlist
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  playlist.name,
                                  style: GoogleFonts.lexend(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: _textDark,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.amber.shade50,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: Colors.amber.shade200),
                                      ),
                                      child: Text(
                                        '${playlist.itemCount} audio',
                                        style: GoogleFonts.lexend(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: _amberDark,
                                        ),
                                      ),
                                    ),
                                    if (playlist.description != null &&
                                        playlist.description!.trim().isNotEmpty) ...[
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          playlist.description!,
                                          style: GoogleFonts.inter(
                                            fontSize: 12,
                                            color: Colors.grey.shade600,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),

                          const Icon(
                            Icons.chevron_right_rounded,
                            color: Colors.grey,
                            size: 24,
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
        childCount: _playlists.length,
      ),
    );
  }
}

/// Helper Sliver Header cho Pinned Tab Bar
class _SliverTabBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverTabBarDelegate(this._tabBar);

  final TabBar _tabBar;

  @override
  double get minExtent => _tabBar.preferredSize.height + 8;

  @override
  double get maxExtent => _tabBar.preferredSize.height + 8;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: const Color(0xFFF3F1FA),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      alignment: Alignment.centerLeft,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: _tabBar,
      ),
    );
  }

  @override
  bool shouldRebuild(_SliverTabBarDelegate oldDelegate) {
    return false;
  }
}

class _CreatorChannelSummary {
  const _CreatorChannelSummary({
    required this.id,
    required this.name,
    required this.followerCount,
    this.avatarUrl,
    this.bio,
  });

  final String id;
  final String name;
  final int followerCount;
  final String? avatarUrl;
  final String? bio;
}

class _ChannelLesson {
  const _ChannelLesson({
    required this.id,
    required this.title,
    required this.durationSeconds,
    required this.listenCount,
    required this.likeCount,
    required this.createdAt,
    this.topicName,
  });

  final String id;
  final String title;
  final int durationSeconds;
  final int listenCount;
  final int likeCount;
  final DateTime createdAt;
  final String? topicName;

  factory _ChannelLesson.fromJson(Map<String, dynamic> json, {int likeCount = 0}) {
    final rawTopic = json['topics'];
    String? topicName;
    if (rawTopic is Map<String, dynamic>) {
      topicName = rawTopic['name']?.toString();
    } else if (rawTopic is Map) {
      topicName = rawTopic['name']?.toString();
    }

    return _ChannelLesson(
      id: json['id']?.toString() ?? '',
      title: (json['title'] ?? 'Không có tiêu đề').toString(),
      durationSeconds: (json['duration_seconds'] as num?)?.toInt() ?? 0,
      listenCount: (json['listen_count'] as num?)?.toInt() ?? 0,
      likeCount: likeCount,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ?? DateTime.now(),
      topicName: topicName,
    );
  }
}

class _PublicPlaylist {
  const _PublicPlaylist({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.itemCount,
    this.description,
  });

  final String id;
  final String name;
  final String? description;
  final DateTime createdAt;
  final int itemCount;

  factory _PublicPlaylist.fromJson(
    Map<String, dynamic> json, {
    required int itemCount,
  }) {
    return _PublicPlaylist(
      id: json['id']?.toString() ?? '',
      name: (json['name'] ?? 'Playlist').toString(),
      description: json['description']?.toString(),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ?? DateTime.now(),
      itemCount: itemCount,
    );
  }
}

class _ChannelDataCache {
  final _CreatorChannelSummary channel;
  final List<_ChannelLesson> lessons;
  final List<_PublicPlaylist> playlists;
  final bool isFollowing;
  final CommunityInfo? community;
  final CommunityMemberStatus? memberStatus;
  final DateTime timestamp;

  const _ChannelDataCache({
    required this.channel,
    required this.lessons,
    required this.playlists,
    required this.isFollowing,
    this.community,
    this.memberStatus,
    required this.timestamp,
  });

  bool get isExpired => DateTime.now().difference(timestamp).inMinutes > 3;
}
