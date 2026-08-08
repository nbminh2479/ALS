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
import '../audio/community_audio_screen.dart';
import '../playlist/playlist_detail_screen.dart';
import '../../widgets/skeleton_loading.dart';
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
  static const Color _likeRed = Color(0xFFDC2626);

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

  // Community & Season Racing state
  CommunityInfo? _community;
  CommunityMemberStatus? _memberStatus;
  List<CommunityTopMember> _topMembers = <CommunityTopMember>[];
  List<CommunityRoadmap> _roadmaps = <CommunityRoadmap>[];
  bool _isCommunityLoading = false;

  @override
  void initState() {
    super.initState();
    CreatorChannelDetailScreen.activeSwitchTabHandler = (index) {
      if (mounted && index >= 0 && index < 3) {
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

    AppContextCollector.instance.setCurrentScreen(
      'creator_channel',
      channelName: widget.creatorName ?? 'Tác giả',
    );
    _tabController = TabController(length: 3, vsync: this);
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
    _loadChannelData();
  }

  @override
  void dispose() {
    CreatorChannelDetailScreen.activeSwitchTabHandler = null;
    CreatorChannelDetailScreen.activeToggleFollowHandler = null;
    CreatorChannelDetailScreen.activeToggleFollowWithParamHandler = null;
    _tabController.dispose();
    super.dispose();
  }

  void _announceTabChange() {
    final tabName = _activeTabIndex == 0
        ? 'Lộ trình và Chặng nhiệm vụ'
        : (_activeTabIndex == 1 ? 'Bảng xếp hạng đua top' : 'Bài học và Danh sách phát');
    SemanticsService.announce('Đã chuyển sang tab $tabName', TextDirection.ltr);
  }

  Future<void> _loadChannelData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final currentUserId = SupabaseService.currentUserId;

      // 1. Tải Profile tác giả
      final profileResponse = await SupabaseService.client
          .from('profiles')
          .select('full_name, avatar_url, bio')
          .eq('id', widget.creatorId)
          .maybeSingle();

      // 2. Tải số lượng người theo dõi
      final followerResponse = await SupabaseService.client
          .from('follows')
          .select('id')
          .eq('following_id', widget.creatorId);

      // 3. Kiểm tra trạng thái Theo dõi của người dùng hiện tại
      bool isFollowing = false;
      if (currentUserId != null) {
        final followCheck = await SupabaseService.client
            .from('follows')
            .select('id')
            .eq('follower_id', currentUserId)
            .eq('following_id', widget.creatorId)
            .maybeSingle();
        isFollowing = followCheck != null;
      }

      // 4. Tải các bài Audio đã đăng công khai
      final lessonsResponse = await SupabaseService.client
          .from('lessons')
          .select('id, title, description, duration_seconds, listen_count, created_at, topics(name)')
          .eq('creator_id', widget.creatorId)
          .eq('is_approved', true)
          .eq('is_hidden', false)
          .order('created_at', ascending: false)
          .limit(100);

      // 5. Tải các Danh sách phát công khai
      final playlistsResponse = await SupabaseService.client
          .from('playlists')
          .select('id, name, description, created_at')
          .eq('owner_id', widget.creatorId)
          .eq('is_public', true)
          .order('created_at', ascending: false)
          .limit(100);

      final rawPlaylists = List<Map<String, dynamic>>.from(playlistsResponse as List);
      final playlistCountById = <String, int>{};

      for (final playlist in rawPlaylists) {
        final playlistId = playlist['id']?.toString() ?? '';
        if (playlistId.isEmpty) continue;
        final items = await SupabaseService.client
            .from('playlist_items')
            .select('id')
            .eq('playlist_id', playlistId);
        playlistCountById[playlistId] = (items as List).length;
      }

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
        followerCount: (followerResponse as List).length,
      );

      final rawLessons = List<Map<String, dynamic>>.from(lessonsResponse as List);
      final lessonIds = rawLessons.map((e) => e['id']?.toString() ?? '').where((id) => id.isNotEmpty).toList();
      final likeCounts = <String, int>{};

      if (lessonIds.isNotEmpty) {
        final likeRes = await SupabaseService.client
            .from('playlist_items')
            .select('lesson_id, playlists!inner(is_default_favorite)')
            .inFilter('lesson_id', lessonIds)
            .eq('playlists.is_default_favorite', true);

        for (final row in List<Map<String, dynamic>>.from(likeRes as List)) {
          final lId = row['lesson_id']?.toString() ?? '';
          if (lId.isNotEmpty) {
            likeCounts[lId] = (likeCounts[lId] ?? 0) + 1;
          }
        }
      }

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

      // 6. Tải thông tin Cộng đồng thi đua, Lộ trình Chặng và Bảng xếp hạng
      CommunityInfo? community;
      CommunityMemberStatus? memberStatus;
      List<CommunityTopMember> topMembers = <CommunityTopMember>[];
      List<CommunityRoadmap> roadmaps = <CommunityRoadmap>[];

      try {
        community = await CommunityService.instance.getCommunityByCreator(widget.creatorId);
        if (community != null) {
          memberStatus = await CommunityService.instance.getMemberStatus(community.id);
          topMembers = await CommunityService.instance.getTopMembers(community.id);
          roadmaps = await CommunityService.instance.getCommunityRoadmapsWithMissions(community.id);
        }
      } catch (commErr) {
        debugPrint('[CreatorChannelDetailScreen] Error loading community: $commErr');
      }

      if (!mounted) return;
      setState(() {
        _channel = channel;
        _lessons = lessons;
        _playlists = playlists;
        _isFollowing = isFollowing;
        _community = community;
        _memberStatus = memberStatus;
        _topMembers = topMembers;
        _roadmaps = roadmaps;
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

      if (community != null && community.isFrozen) {
        final lockNotice = 'Lưu ý: Cộng đồng thi đua của kênh ${channel.name} hiện đang bị khóa. Lý do: ${community.freezeReason ?? "Vi phạm quy chế"}.';
        SemanticsService.announce(lockNotice, TextDirection.ltr);
        SystemSettingsManager.instance.speak(lockNotice);
      } else {
        SemanticsService.announce(
          'Đã tải xong thông tin kênh tác giả ${channel.name}. Có ${_lessons.length} bài audio và ${_playlists.length} danh sách phát.',
          TextDirection.ltr,
        );
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Không thể tải thông tin kênh tác giả. Vui lòng thử lại sau.';
        _isLoading = false;
      });
      HapticFeedback.vibrate();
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
      roadmaps: _roadmaps.map((rm) => {
        'id': rm.id,
        'title': rm.title,
        'isLocked': rm.isLocked,
        'lockReason': rm.lockReason,
        'missions': rm.missions.map((m) => {
          'id': m.id,
          'title': m.title,
          'lessonId': m.lessonId,
          'lessonTitle': m.lessonTitle,
          'xpReward': m.xpReward,
          'isCompleted': m.isCompleted,
          'isLocked': m.isLocked,
        }).toList(),
      }).toList(),
      topMembers: _topMembers.map((m) => {
        'userId': m.userId,
        'fullName': m.fullName,
        'pointsContributed': m.pointsContributed,
        'streakCount': m.streakCount,
      }).toList(),
      community: _community != null ? {
        'id': _community!.id,
        'name': _community!.name,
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

      final msg = targetState
          ? 'Đã theo dõi thành công kênh ${_channel!.name}.'
          : 'Đã bỏ theo dõi kênh ${_channel!.name} thành công.';
      SemanticsService.announce(msg, TextDirection.ltr);
      await SystemSettingsManager.instance.speak(msg);
    } catch (e) {
      debugPrint('[CreatorChannelDetailScreen] Lỗi theo dõi kênh: $e');
      HapticFeedback.vibrate();
      if (!mounted) return;
      await SystemSettingsManager.instance.speak('Thao tác không thành công, vui lòng thử lại.');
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

  void _openAudioLesson(String lessonId, {bool isSeekDisabled = false}) {
    HapticFeedback.lightImpact();
    SemanticsService.announce('Mở bài học', TextDirection.ltr);

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AudioScreenWidget(
          lessonId: lessonId,
          isSeekDisabled: isSeekDisabled,
        ),
      ),
    );
  }

  void _openCommunityMissionAudio(String lessonId, String roadmapId, {String? missionTitle}) {
    HapticFeedback.lightImpact();
    SemanticsService.announce('Mở bài học chặng nhiệm vụ cộng đồng', TextDirection.ltr);

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CommunityAudioScreenWidget(
          lessonId: lessonId,
          roadmapId: roadmapId,
          missionTitle: missionTitle,
        ),
      ),
    );
  }

  Widget _buildRoadmapsSliverList() {
    if (_roadmaps.isEmpty) {
      return SliverToBoxAdapter(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            children: [
              const Icon(Icons.alt_route_rounded, size: 54, color: _amberDark),
              const SizedBox(height: 12),
              Text(
                'Chưa có Lộ trình Thi đua nào',
                style: GoogleFonts.lexend(fontSize: 16, fontWeight: FontWeight.bold, color: _textDark),
              ),
              const SizedBox(height: 6),
              Text(
                'Chủ Cộng đồng chưa tạo Lộ trình nhiệm vụ. Hãy quay lại sau nhé!',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 13, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      );
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final rm = _roadmaps[index];
          final isRoadmapLocked = rm.isLocked;
          final completedCount = rm.missions.where((m) => m.isCompleted).length;
          final totalMissions = rm.missions.length;
          final progressPercent = totalMissions > 0 ? (completedCount / totalMissions) : 0.0;

          final roadmapSemantics = isRoadmapLocked
              ? 'Lộ trình thứ ${index + 1}: ${rm.title}. ĐANG BỊ KHÓA. Lý do: ${rm.lockReason ?? "Cần hoàn thành Lộ trình trước"}'
              : 'Lộ trình thứ ${index + 1}: ${rm.title}. Tiến độ hoàn thành $completedCount trên $totalMissions chặng.';

          return Container(
            margin: const EdgeInsets.only(bottom: 20),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isRoadmapLocked ? const Color(0xFFF9FAFB) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isRoadmapLocked ? Colors.grey.shade300 : _amberDark.withValues(alpha: 0.3),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isRoadmapLocked ? 0.02 : 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Roadmap với MergeSemantics
                MergeSemantics(
                  child: Semantics(
                    container: true,
                    label: roadmapSemantics,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: isRoadmapLocked ? Colors.grey.shade200 : _yellowPrimary.withValues(alpha: 0.2),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isRoadmapLocked ? Icons.lock_rounded : Icons.alt_route_rounded,
                                color: isRoadmapLocked ? Colors.grey.shade600 : _amberDark,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    rm.title,
                                    style: GoogleFonts.lexend(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                      color: isRoadmapLocked ? Colors.grey.shade700 : _textDark,
                                    ),
                                  ),
                                  if (rm.description != null && rm.description!.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      rm.description!,
                                      style: GoogleFonts.inter(fontSize: 12.5, color: Colors.grey.shade600),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: isRoadmapLocked ? Colors.grey.shade200 : _amberDark.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                isRoadmapLocked ? 'Đang khóa' : '$completedCount/$totalMissions Chặng',
                                style: GoogleFonts.lexend(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: isRoadmapLocked ? Colors.grey.shade600 : _amberDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (!isRoadmapLocked && totalMissions > 0) ...[
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: progressPercent,
                              minHeight: 6,
                              backgroundColor: Colors.grey.shade200,
                              color: _tealAccent,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                if (isRoadmapLocked && rm.lockReason != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFCA5A5)),
                    ),
                    child: Text(
                      rm.lockReason!,
                      style: GoogleFonts.lexend(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFDC2626),
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 16),
                const Divider(height: 1, color: Color(0xFFE5E7EB)),
                const SizedBox(height: 14),

                // Stepper Timeline Chặng Nhiệm vụ (Learning Stepper Pathway Timeline)
                if (rm.missions.isEmpty)
                  Text(
                    'Chưa có chặng bài học nào trong lộ trình này.',
                    style: GoogleFonts.inter(fontSize: 13, color: Colors.grey),
                  )
                else
                  Column(
                    children: rm.missions.asMap().entries.map((entry) {
                      final mIndex = entry.key;
                      final m = entry.value;
                      final xp = m.xpReward > 0 ? m.xpReward : ((m.durationSeconds ?? 60) * 1.9).round();
                      final isCompleted = m.isCompleted;
                      final isLocked = m.isLocked;
                      final isLast = mIndex == rm.missions.length - 1;

                      final durationText = m.durationSeconds != null ? _formatDuration(m.durationSeconds!) : '';
                      final statusSpeech = isCompleted
                          ? 'Đã hoàn thành, nhận $xp XP'
                          : (isLocked ? 'Đang bị khóa, hoàn thành chặng trước để mở' : 'Đã mở khóa, chạm đúp để bắt đầu học ngay, phao điểm +$xp XP');

                      final missionSemanticsLabel =
                          'Chặng ${mIndex + 1}: ${m.title}. Bài học: ${m.lessonTitle ?? "Bài học audio"}. $durationText. Trạng thái: $statusSpeech.';

                      return IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Timeline Node Column (Biểu tượng Timeline dọc)
                            Column(
                              children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: isCompleted
                                        ? const Color(0xFF10B981)
                                        : (isLocked ? Colors.grey.shade400 : _yellowPrimary),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: isCompleted
                                          ? const Color(0xFF047857)
                                          : (isLocked ? Colors.grey.shade600 : _amberDark),
                                      width: 2,
                                    ),
                                  ),
                                  child: Center(
                                    child: Icon(
                                      isCompleted
                                          ? Icons.check_circle_rounded
                                          : (isLocked ? Icons.lock_rounded : Icons.play_arrow_rounded),
                                      size: 18,
                                      color: isCompleted || isLocked ? Colors.white : Colors.black,
                                    ),
                                  ),
                                ),
                                if (!isLast)
                                  Expanded(
                                    child: Container(
                                      width: 3,
                                      color: isCompleted ? const Color(0xFF10B981) : Colors.grey.shade300,
                                      margin: const EdgeInsets.symmetric(vertical: 4),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(width: 12),

                            // Mission Content Card
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: MergeSemantics(
                                  child: Semantics(
                                    container: true,
                                    button: !isLocked,
                                    label: missionSemanticsLabel,
                                    hint: isLocked
                                        ? 'Chặng đang bị khóa'
                                        : (isCompleted ? 'Chạm hai lần để nghe lại' : 'Chạm hai lần để vào chặng bài học'),
                                    child: Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: isLocked
                                            ? const Color(0xFF1F2937)
                                            : (isCompleted ? const Color(0xFF064E3B) : const Color(0xFF0C0A1C)),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: isLocked
                                              ? Colors.grey.shade700
                                              : (isCompleted ? const Color(0xFF10B981) : _yellowPrimary.withValues(alpha: 0.3)),
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  'Chặng ${mIndex + 1}: ${m.title}',
                                                  style: GoogleFonts.lexend(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.bold,
                                                    color: isLocked ? Colors.grey.shade400 : Colors.white,
                                                  ),
                                                ),
                                              ),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                decoration: BoxDecoration(
                                                  color: isCompleted
                                                      ? const Color(0xFF047857)
                                                      : (isLocked
                                                          ? Colors.grey.shade800
                                                          : _yellowPrimary.withValues(alpha: 0.2)),
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  isCompleted ? 'Đã hoàn thành' : (isLocked ? 'Khóa' : '+$xp XP'),
                                                  style: GoogleFonts.lexend(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                    color: isCompleted ? Colors.green.shade200 : (isLocked ? Colors.grey.shade400 : _yellowPrimary),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (m.lessonTitle != null) ...[
                                            const SizedBox(height: 6),
                                            Text(
                                              'Bài học: ${m.lessonTitle}',
                                              style: GoogleFonts.lexend(fontSize: 13, color: Colors.grey.shade300),
                                            ),
                                          ],
                                          const SizedBox(height: 10),
                                          SizedBox(
                                            height: 48,
                                            width: double.infinity,
                                            child: ElevatedButton.icon(
                                              onPressed: isLocked
                                                  ? () {
                                                      HapticFeedback.vibrate();
                                                      SemanticsService.announce(
                                                        'Chặng bài học này đang bị khóa. Bạn cần nghe hoàn thành tất cả các chặng trước đó để mở khóa.',
                                                        TextDirection.ltr,
                                                      );
                                                      ScaffoldMessenger.of(context).showSnackBar(
                                                        const SnackBar(
                                                          content: Text('Bạn cần hoàn thành chặng bài học trước đó để mở khóa chặng này!'),
                                                          backgroundColor: Color(0xFFDC2626),
                                                          behavior: SnackBarBehavior.floating,
                                                        ),
                                                      );
                                                    }
                                                  : () {
                                                      if (m.lessonId != null) {
                                                        _openCommunityMissionAudio(m.lessonId!, rm.id, missionTitle: m.title);
                                                      }
                                                    },
                                              icon: Icon(
                                                isLocked
                                                    ? Icons.lock_rounded
                                                    : (isCompleted ? Icons.replay_rounded : Icons.play_arrow_rounded),
                                                size: 20,
                                                color: isLocked ? Colors.grey.shade400 : Colors.black,
                                              ),
                                              label: Text(
                                                isLocked ? 'Bị Khóa' : (isCompleted ? 'Nghe Lại Chặng' : 'Vào Học Chặng'),
                                                style: GoogleFonts.lexend(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: isLocked ? Colors.grey.shade400 : Colors.black,
                                                ),
                                              ),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: isLocked
                                                    ? Colors.grey.shade800
                                                    : (isCompleted ? const Color(0xFF34D399) : _yellowPrimary),
                                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
                          ],
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          );
        },
        childCount: _roadmaps.length,
      ),
    );
  }

  Widget _buildLeaderboardSliverList() {
    if (_topMembers.isEmpty) {
      return SliverToBoxAdapter(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            children: [
              const Icon(Icons.emoji_events_rounded, size: 54, color: _amberDark),
              const SizedBox(height: 12),
              Text(
                'Bảng Xếp Hạng Thi Đua',
                style: GoogleFonts.lexend(fontSize: 16, fontWeight: FontWeight.bold, color: _textDark),
              ),
              const SizedBox(height: 6),
              Text(
                'Hãy gia nhập Cộng đồng và làm bài học Chặng để ghi danh lên Bảng Vàng!',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 13, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      );
    }

    final topTitles = ['Hạng 1 Đại Tướng Gánh Đội', 'Hạng 2 Phó Tướng Gánh Đội', 'Hạng 3 Tiên Phong Gánh Đội'];

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final m = _topMembers[index];
          final title = index < 3 ? topTitles[index] : 'Hội viên thứ ${index + 1}';

          final semanticsLabel =
              '$title: ${m.fullName}. Đã đóng góp tổng ${formatNumber(m.pointsContributed)} XP cho cộng đồng. ${m.streakCount >= 7 ? "Chuỗi chăm chỉ ${m.streakCount} ngày." : ""}';

          return MergeSemantics(
            child: Semantics(
              container: true,
              label: semanticsLabel,
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF0C0A1C),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: index == 0 ? _yellowPrimary : (index == 1 ? const Color(0xFFC0C0C0) : const Color(0xFFCD7F32)),
                    width: index < 3 ? 2 : 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Stack(
                      children: [
                        CircleAvatar(
                          radius: 26,
                          backgroundColor: _yellowPrimary.withValues(alpha: 0.2),
                          backgroundImage: m.avatarUrl != null && m.avatarUrl!.isNotEmpty
                              ? NetworkImage(m.avatarUrl!)
                              : null,
                          child: m.avatarUrl == null || m.avatarUrl!.isEmpty
                              ? Text(
                                  m.fullName.isNotEmpty ? m.fullName[0].toUpperCase() : 'U',
                                  style: GoogleFonts.lexend(fontSize: 18, fontWeight: FontWeight.bold, color: _yellowPrimary),
                                )
                              : null,
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(
                              color: _amberDark,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${index + 1}',
                              style: GoogleFonts.lexend(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 14),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.fullName,
                            style: GoogleFonts.lexend(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            title,
                            style: GoogleFonts.lexend(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: index == 0 ? _yellowPrimary : Colors.grey.shade300,
                            ),
                          ),
                          if (m.streakCount >= 7) ...[
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                const Icon(Icons.local_fire_department_rounded, size: 14, color: Color(0xFFF97316)),
                                const SizedBox(width: 2),
                                Expanded(
                                  child: Text(
                                    'Chuỗi chăm chỉ (${m.streakCount} ngày)',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.lexend(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFFF97316)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),

                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${formatNumber(m.pointsContributed)} XP',
                          style: GoogleFonts.lexend(fontSize: 16, fontWeight: FontWeight.w900, color: _yellowPrimary),
                        ),
                        Text(
                          'ĐÓNG GÓP',
                          style: GoogleFonts.lexend(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.grey.shade400),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
        childCount: _topMembers.length,
      ),
    );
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
                            physics: const AlwaysScrollableScrollPhysics(),
                            slivers: [
                              // 1. Profile Header Banner
                              SliverToBoxAdapter(
                                child: _buildProfileHeader(channel),
                              ),

                              // 2. Thẻ Cộng Đồng Thi Đua Mùa Giải & Tiến Độ XP
                              if (_community != null)
                                SliverToBoxAdapter(
                                  child: _buildCommunitySeasonCard(_community!),
                                ),

                              // 3. Sticky Tab Bar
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
                                    tabs: const [
                                      Tab(text: '🗺️ Lộ trình & Chặng'),
                                      Tab(text: '🏆 Đua Top Hội viên'),
                                      Tab(text: '📻 Bài học & Playlist'),
                                    ],
                                  ),
                                ),
                              ),

                              // 3. Tab Body Content
                              SliverPadding(
                                padding: const EdgeInsets.all(16),
                                sliver: _activeTabIndex == 0
                                    ? _buildRoadmapsSliverList()
                                    : (_activeTabIndex == 1
                                        ? _buildLeaderboardSliverList()
                                        : _buildLessonsSliverList()),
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
            label: _isFollowing ? 'Hủy theo dõi kênh ${channel.name}' : 'Theo dõi kênh ${channel.name}',
            hint: _isFollowing ? 'Chạm đúp để bỏ theo dõi' : 'Chạm đúp để bắt đầu theo dõi kênh này',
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
                        'Theo dõi kênh',
                        style: GoogleFonts.lexend(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: _textDark,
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

  Future<void> _handleJoinCommunity() async {
    final comm = _community;
    if (comm == null || _isCommunityLoading) return;

    setState(() => _isCommunityLoading = true);
    final res = await CommunityService.instance.joinCommunity(comm.id);
    if (!mounted) return;
    setState(() => _isCommunityLoading = false);

    if (res['success'] == true) {
      HapticFeedback.mediumImpact();
      final msg = res['message']?.toString() ?? 'Gia nhập Cộng đồng thành công!';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: _tealAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
      SemanticsService.announce(msg, TextDirection.ltr);

      final status = await CommunityService.instance.getMemberStatus(comm.id);
      final tops = await CommunityService.instance.getTopMembers(comm.id);
      if (mounted) {
        setState(() {
          _memberStatus = status;
          _topMembers = tops;
        });
      }
    } else {
      HapticFeedback.vibrate();
      final errorMsg = res['error']?.toString() ?? 'Không thể gia nhập.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMsg),
          backgroundColor: _likeRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      SemanticsService.announce(errorMsg, TextDirection.ltr);
    }
  }

  Future<void> _handleLeaveCommunity() async {
    final comm = _community;
    if (comm == null || _isCommunityLoading) return;

    setState(() => _isCommunityLoading = true);
    final res = await CommunityService.instance.leaveCommunity(comm.id);
    if (!mounted) return;
    setState(() => _isCommunityLoading = false);

    if (res['success'] == true) {
      HapticFeedback.mediumImpact();
      final msg = res['message']?.toString() ?? 'Đã rời khỏi Cộng đồng.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: Colors.grey.shade800,
          behavior: SnackBarBehavior.floating,
        ),
      );
      SemanticsService.announce(msg, TextDirection.ltr);

      final status = await CommunityService.instance.getMemberStatus(comm.id);
      final tops = await CommunityService.instance.getTopMembers(comm.id);
      if (mounted) {
        setState(() {
          _memberStatus = status;
          _topMembers = tops;
        });
      }
    }
  }

  Widget _buildCommunitySeasonCard(CommunityInfo community) {
    final isMember = _memberStatus?.isMember ?? false;
    final todayXp = _memberStatus?.todayXpContributed ?? 0;
    final isLimitReached = todayXp >= 15000;
    final xpProgress = (todayXp / 15000.0).clamp(0.0, 1.0);

    final tierColors = <String, Color>{
      'Bronze': const Color(0xFFCD7F32),
      'Silver': const Color(0xFFC0C0C0),
      'Gold': const Color(0xFFFFD700),
      'Platinum': const Color(0xFFE5E4E2),
      'Diamond': const Color(0xFF00FFFF),
    };
    final tierColor = tierColors[community.tier] ?? _yellowPrimary;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF0C0A1C),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: _yellowPrimary.withValues(alpha: 0.35),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 16,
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
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _yellowPrimary.withValues(alpha: 0.2),
                  border: Border.all(color: _yellowPrimary, width: 1.5),
                ),
                child: const Center(
                  child: Icon(Icons.emoji_events_rounded, color: _yellowPrimary, size: 24),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CỘNG ĐỒNG THI ĐUA',
                      style: GoogleFonts.lexend(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: _yellowPrimary,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      community.name,
                      style: GoogleFonts.lexend(
                        fontSize: 17,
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
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: tierColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: tierColor, width: 1),
                ),
                child: Text(
                  community.tier,
                  style: GoogleFonts.lexend(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: tierColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 14),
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
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.grey.shade400,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${formatNumber(community.seasonPoints)} XP',
                      style: GoogleFonts.lexend(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: _yellowPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              _isCommunityLoading
                  ? const SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(color: _yellowPrimary, strokeWidth: 2.5),
                    )
                  : isMember
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: _tealAccent.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: _tealAccent),
                              ),
                              child: Text(
                                '✓ Đã gia nhập',
                                style: GoogleFonts.lexend(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF4ADE80),
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              icon: const Icon(Icons.logout_rounded, color: Colors.grey, size: 18),
                              tooltip: 'Rời khỏi Cộng đồng',
                              onPressed: _handleLeaveCommunity,
                            ),
                          ],
                        )
                      : ElevatedButton.icon(
                          onPressed: _handleJoinCommunity,
                          icon: const Icon(Icons.group_add_rounded, size: 16, color: Colors.black),
                          label: Text(
                            'Gia nhập',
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
                              borderRadius: BorderRadius.circular(14),
                            ),
                            elevation: 2,
                          ),
                        ),
            ],
          ),
          if (isMember) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'TIẾN ĐỘ HÔM NAY',
                        style: GoogleFonts.lexend(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: _yellowPrimary,
                        ),
                      ),
                      Text(
                        '${formatNumber(todayXp)} / 15,000 XP',
                        style: GoogleFonts.lexend(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: isLimitReached ? const Color(0xFF4ADE80) : Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: xpProgress,
                      minHeight: 8,
                      backgroundColor: Colors.white12,
                      color: isLimitReached ? const Color(0xFF4ADE80) : _yellowPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isLimitReached
                        ? 'Đã đạt giới hạn tối đa 15,000 XP hôm nay cho Cộng đồng này!'
                        : 'Mỗi ngày cày tối đa 15,000 XP/Cộng đồng để đảm bảo thi đua công bằng.',
                    style: GoogleFonts.lexend(
                      fontSize: 10.5,
                      color: Colors.grey.shade400,
                    ),
                  ),
                ],
              ),
            ),
          ],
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
