/* Hallmark · redesign: CommunityDetailScreen */

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../accessibility/app_context_collector.dart';
import '../../../accessibility/system_settings_manager.dart';
import '../../../core/services/community_service.dart';
import '../../../core/utils/app_formatter.dart';
import '../audio/community_audio_screen.dart';
import '../channel/channel_detail_screen.dart';

/// Màn hình Chi Tiết Cộng Đồng Thi Đua ALS
/// Chứa Lộ trình thi đua, Chặng nhiệm vụ tích điểm XP và Bảng xếp hạng Đua top hội viên.
class CommunityDetailScreen extends StatefulWidget {
  final String communityId;
  final String? creatorId;
  final String? communityName;

  const CommunityDetailScreen({
    super.key,
    required this.communityId,
    this.creatorId,
    this.communityName,
  });

  static Function(int tabIndex)? activeSwitchTabHandler;
  static Future<Map<String, dynamic>> Function({int? roadmapIndex, int? missionIndex, String? missionTitle})? activePlayMissionHandler;
  static Future<Map<String, dynamic>> Function()? activeJoinCommunityHandler;
  static Future<Map<String, dynamic>> Function()? activeLeaveCommunityHandler;

  @override
  State<CommunityDetailScreen> createState() => _CommunityDetailScreenState();
}

class _CommunityDetailScreenState extends State<CommunityDetailScreen>
    with SingleTickerProviderStateMixin {
  // Hallmark Design Tokens
  static const Color _yellowPrimary = Color(0xFFFACC15);
  static const Color _amberDark = Color(0xFFD97706);
  static const Color _tealAccent = Color(0xFF00897B);
  static const Color _textDark = Color(0xFF111827);
  static const Color _likeRed = Color(0xFFDC2626);

  late TabController _tabController;
  int _activeTabIndex = 0;

  bool _isLoading = true;
  String? _error;
  bool _isActionLoading = false;

  CommunityInfo? _community;
  CommunityMemberStatus? _memberStatus;
  List<CommunityTopMember> _topMembers = [];
  List<CommunityRoadmap> _roadmaps = [];

  @override
  void initState() {
    super.initState();
    CommunityDetailScreen.activeSwitchTabHandler = (index) {
      if (mounted && index >= 0 && index < 2) {
        _tabController.animateTo(index);
        setState(() {
          _activeTabIndex = index;
        });
        _updateContext();
      }
    };
    CommunityDetailScreen.activeJoinCommunityHandler = () async {
      await _handleJoinCommunity();
      return {'success': _memberStatus?.isMember ?? false};
    };
    CommunityDetailScreen.activeLeaveCommunityHandler = () async {
      await _handleLeaveCommunity();
      return {'success': !(_memberStatus?.isMember ?? true)};
    };
    CommunityDetailScreen.activePlayMissionHandler = ({roadmapIndex, missionIndex, missionTitle}) async {
      if (_roadmaps.isEmpty) {
        return {'success': false, 'error': 'Cộng đồng này hiện chưa có lộ trình nhiệm vụ nào.'};
      }

      CommunityRoadmap targetRm = _roadmaps[0];
      if (roadmapIndex != null && roadmapIndex >= 0 && roadmapIndex < _roadmaps.length) {
        targetRm = _roadmaps[roadmapIndex];
      }

      if (targetRm.isLocked) {
        return {
          'success': false,
          'isLocked': true,
          'error': 'Lộ trình "${targetRm.title}" hiện đang bị khóa. ${targetRm.lockReason ?? "Bạn cần hoàn thành các lộ trình trước để mở khóa."}'
        };
      }

      if (targetRm.missions.isEmpty) {
        return {'success': false, 'error': 'Lộ trình "${targetRm.title}" chưa có chặng bài học nào.'};
      }

      CommunityMission? targetMission;
      if (missionIndex != null && missionIndex >= 0 && missionIndex < targetRm.missions.length) {
        targetMission = targetRm.missions[missionIndex];
      } else if (missionTitle != null && missionTitle.isNotEmpty) {
        final q = missionTitle.toLowerCase().trim();
        for (final m in targetRm.missions) {
          if (m.title.toLowerCase().contains(q) || (m.lessonTitle != null && m.lessonTitle!.toLowerCase().contains(q))) {
            targetMission = m;
            break;
          }
        }
      } else {
        for (final m in targetRm.missions) {
          if (!m.isCompleted) {
            targetMission = m;
            break;
          }
        }
        targetMission ??= targetRm.missions[0];
      }

      if (targetMission != null) {
        if (targetMission.isLocked) {
          return {
            'success': false,
            'isLocked': true,
            'error': 'Chặng bài học "${targetMission.title}" hiện đang bị khóa. Bạn cần nghe hoàn thành tất cả các chặng bài học trước đó để mở khóa.'
          };
        }

        if (targetMission.lessonId != null) {
          _openCommunityMissionAudio(targetMission.lessonId!, targetRm.id, missionTitle: targetMission.title);
          return {
            'success': true,
            'missionTitle': targetMission.title,
            'roadmapTitle': targetRm.title,
          };
        }
      }
      return {'success': false, 'error': 'Không tìm thấy chặng nhiệm vụ phù hợp.'};
    };

    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging && _activeTabIndex != _tabController.index) {
        setState(() {
          _activeTabIndex = _tabController.index;
        });
        _announceTabChange();
      }
    });

    _loadCommunityData();
  }

  @override
  void dispose() {
    CommunityDetailScreen.activeSwitchTabHandler = null;
    CommunityDetailScreen.activePlayMissionHandler = null;
    CommunityDetailScreen.activeJoinCommunityHandler = null;
    CommunityDetailScreen.activeLeaveCommunityHandler = null;
    _tabController.dispose();
    super.dispose();
  }

  void _announceTabChange() {
    final tabName = _activeTabIndex == 0 ? 'Lộ trình và Chặng nhiệm vụ' : 'Bảng xếp hạng đua top';
    SemanticsService.announce('Đã chuyển sang tab $tabName', TextDirection.ltr);
  }

  Future<void> _loadCommunityData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final comm = await CommunityService.instance.getCommunityById(widget.communityId);
      if (comm == null) {
        if (mounted) {
          setState(() {
            _error = 'Không tìm thấy thông tin Cộng đồng này.';
            _isLoading = false;
          });
        }
        return;
      }

      final status = await CommunityService.instance.getMemberStatus(comm.id);
      final tops = await CommunityService.instance.getTopMembers(comm.id);
      final roadmaps = await CommunityService.instance.getCommunityRoadmapsWithMissions(comm.id);

      if (!mounted) return;
      setState(() {
        _community = comm;
        _memberStatus = status;
        _topMembers = tops;
        _roadmaps = roadmaps;
        _isLoading = false;
      });

      _updateContext();

      if (comm.isFrozen) {
        final lockNotice =
            'Lưu ý: Cộng đồng thi đua "${comm.name}" hiện đang bị khóa. Lý do: ${comm.freezeReason ?? "Vi phạm quy chế"}.';
        SemanticsService.announce(lockNotice, TextDirection.ltr);
        SystemSettingsManager.instance.speak(lockNotice);
      } else {
        SemanticsService.announce(
          'Đã tải xong thông tin Cộng đồng ${comm.name}. Có ${_roadmaps.length} lộ trình thi đua.',
          TextDirection.ltr,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Không thể tải thông tin Cộng đồng. Vui lòng thử lại sau.';
        _isLoading = false;
      });
    }
  }

  void _updateContext() {
    if (_community == null) return;
    AppContextCollector.instance.setCurrentScreen(
      'community_detail',
      channelName: _community!.name,
    );
  }

  Future<void> _refreshRoadmapsQuietly() async {
    if (_community == null) return;
    try {
      final roadmaps = await CommunityService.instance.getCommunityRoadmapsWithMissions(_community!.id);
      final memberStatus = await CommunityService.instance.getMemberStatus(_community!.id);
      final topMembers = await CommunityService.instance.getTopMembers(_community!.id);
      final updatedComm = await CommunityService.instance.getCommunityById(_community!.id);

      if (mounted) {
        setState(() {
          _roadmaps = roadmaps;
          _memberStatus = memberStatus;
          _topMembers = topMembers;
          if (updatedComm != null) _community = updatedComm;
        });
        _updateContext();
      }
    } catch (e) {
      debugPrint('[CommunityDetailScreen] Error refreshing roadmaps quietly: $e');
    }
  }

  Future<void> _openCommunityMissionAudio(String lessonId, String roadmapId, {String? missionTitle}) async {
    final isMember = _memberStatus?.isMember ?? false;
    if (!isMember) {
      HapticFeedback.vibrate();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Vui lòng Gia nhập Cộng đồng "${_community?.name ?? "này"}" để bắt đầu học chặng!'),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
      SemanticsService.announce('Vui lòng gia nhập cộng đồng trước để học chặng này', TextDirection.ltr);
      return;
    }

    HapticFeedback.lightImpact();
    SemanticsService.announce('Mở bài học chặng nhiệm vụ cộng đồng', TextDirection.ltr);

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CommunityAudioScreenWidget(
          lessonId: lessonId,
          roadmapId: roadmapId,
          missionTitle: missionTitle,
        ),
      ),
    );

    if (mounted) {
      _refreshRoadmapsQuietly();
    }
  }

  Future<void> _handleJoinCommunity() async {
    final comm = _community;
    if (comm == null || _isActionLoading) return;

    setState(() => _isActionLoading = true);
    final res = await CommunityService.instance.joinCommunity(comm.id);
    if (!mounted) return;
    setState(() => _isActionLoading = false);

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
      final roadmaps = await CommunityService.instance.getCommunityRoadmapsWithMissions(comm.id);
      if (mounted) {
        setState(() {
          _memberStatus = status;
          _topMembers = tops;
          _roadmaps = roadmaps;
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
    if (comm == null || _isActionLoading) return;

    setState(() => _isActionLoading = true);
    final res = await CommunityService.instance.leaveCommunity(comm.id);
    if (!mounted) return;
    setState(() => _isActionLoading = false);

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
      final roadmaps = await CommunityService.instance.getCommunityRoadmapsWithMissions(comm.id);
      if (mounted) {
        setState(() {
          _memberStatus = status;
          _topMembers = tops;
          _roadmaps = roadmaps;
        });
      }
    }
  }

  String _formatDuration(int totalSeconds) {
    final clamped = totalSeconds < 0 ? 0 : totalSeconds;
    final minutes = clamped ~/ 60;
    final seconds = clamped % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final comm = _community;

    return Scaffold(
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
          title: Text(
            comm?.name ?? widget.communityName ?? 'Cộng đồng',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: _textDark,
            ),
          ),
          actions: [
            if (comm != null)
              IconButton(
                icon: const Icon(Icons.person_rounded, color: _textDark),
                tooltip: 'Xem Kênh của Tác giả',
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CreatorChannelDetailScreen(
                        creatorId: comm.creatorId,
                        creatorName: comm.name,
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
      body: _isLoading
          ? const _CommunityDetailSkeleton()
          : (_error != null
              ? _buildErrorState()
              : RefreshIndicator(
                  color: _yellowPrimary,
                  backgroundColor: const Color(0xFF0C0A1C),
                  onRefresh: _loadCommunityData,
                  child: CustomScrollView(
                    slivers: [
                      // 1. Season & Community Card
                      if (comm != null)
                        SliverToBoxAdapter(
                          child: _buildCommunitySeasonCard(comm),
                        ),

                      // 2. Tab Bar Header
                      SliverPersistentHeader(
                        pinned: true,
                        delegate: _CommunityTabHeaderDelegate(
                          tabBar: TabBar(
                            controller: _tabController,
                            indicatorColor: _amberDark,
                            indicatorWeight: 3.5,
                            labelColor: _amberDark,
                            unselectedLabelColor: Colors.grey.shade700,
                            labelStyle: GoogleFonts.lexend(fontSize: 15, fontWeight: FontWeight.bold),
                            unselectedLabelStyle: GoogleFonts.lexend(fontSize: 14, fontWeight: FontWeight.w600),
                            tabs: const [
                              Tab(text: '🗺️ Lộ trình & Chặng'),
                              Tab(text: '🏆 Đua Top Hội viên'),
                            ],
                          ),
                        ),
                      ),

                      // 3. Tab Body Content
                      SliverPadding(
                        padding: const EdgeInsets.all(16),
                        sliver: _activeTabIndex == 0
                            ? _buildRoadmapsSliverList()
                            : _buildLeaderboardSliverList(),
                      ),
                    ],
                  ),
                )),
    );
  }

  Widget _buildCommunitySeasonCard(CommunityInfo community) {
    final isMember = _memberStatus?.isMember ?? false;
    final todayXp = _memberStatus?.todayXpContributed ?? 0;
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
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 12),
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
              _isActionLoading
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
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: xpProgress,
                      minHeight: 6,
                      backgroundColor: Colors.white12,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        xpProgress >= 1.0 ? const Color(0xFF10B981) : _yellowPrimary,
                      ),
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

  Widget _buildRoadmapsSliverList() {
    final isMember = _memberStatus?.isMember ?? false;

    if (!isMember) {
      return SliverToBoxAdapter(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFE5E7EB), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _yellowPrimary.withValues(alpha: 0.18),
                  border: Border.all(color: _yellowPrimary, width: 2),
                ),
                child: const Center(
                  child: Icon(Icons.lock_person_rounded, size: 34, color: _amberDark),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Yêu cầu Gia nhập Cộng đồng',
                style: GoogleFonts.lexend(fontSize: 17, fontWeight: FontWeight.bold, color: _textDark),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Lộ trình học tập và thi đua chặng chỉ dành riêng cho Hội viên của Cộng đồng "${_community?.name ?? ""}". Hãy gia nhập ngay để mở khóa toàn bộ lộ trình và bắt đầu tích điểm XP nhé!',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 13.5, color: Colors.grey.shade600, height: 1.45),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: _handleJoinCommunity,
                  icon: const Icon(Icons.group_add_rounded, color: Colors.black),
                  label: Text(
                    'Gia nhập Cộng đồng ngay',
                    style: GoogleFonts.lexend(fontSize: 14.5, fontWeight: FontWeight.bold, color: Colors.black),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _yellowPrimary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 2,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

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
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: isRoadmapLocked ? Colors.grey.shade200 : _yellowPrimary.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isRoadmapLocked ? Colors.grey.shade400 : _amberDark,
                          width: 1.5,
                        ),
                      ),
                      child: Center(
                        child: Icon(
                          isRoadmapLocked ? Icons.lock_rounded : Icons.alt_route_rounded,
                          color: isRoadmapLocked ? Colors.grey.shade600 : _amberDark,
                          size: 24,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'LỘ TRÌNH ${index + 1}',
                                style: GoogleFonts.lexend(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: isRoadmapLocked ? Colors.grey.shade600 : _amberDark,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              if (isRoadmapLocked) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade300,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Khóa',
                                    style: GoogleFonts.inter(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.grey.shade800,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            rm.title,
                            style: GoogleFonts.lexend(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: isRoadmapLocked ? Colors.grey.shade700 : _textDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (rm.description != null && rm.description!.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    rm.description!,
                    style: GoogleFonts.inter(fontSize: 13, color: Colors.grey.shade700, height: 1.35),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Tiến độ: $completedCount/$totalMissions chặng',
                      style: GoogleFonts.lexend(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.grey.shade700),
                    ),
                    Text(
                      '${(progressPercent * 100).toInt()}%',
                      style: GoogleFonts.lexend(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: progressPercent >= 1.0 ? const Color(0xFF047857) : _amberDark,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progressPercent,
                    minHeight: 7,
                    backgroundColor: Colors.grey.shade200,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      progressPercent >= 1.0 ? const Color(0xFF10B981) : _amberDark,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 16),

                // Missions Stepper Timeline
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
                      final isCompleted = m.isCompleted;
                      final isLocked = m.isLocked;
                      final isLast = mIndex == rm.missions.length - 1;

                      final durationText = m.durationSeconds != null ? _formatDuration(m.durationSeconds!) : '';

                      return Stack(
                        children: [
                          Positioned(
                            left: 0,
                            top: 0,
                            bottom: 0,
                            child: SizedBox(
                              width: 32,
                              child: Column(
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
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(left: 44, bottom: 16),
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
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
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
                                      const SizedBox(width: 8),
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
                                          isCompleted ? 'Đã hoàn thành' : (isLocked ? 'Khóa' : 'Đang mở'),
                                          style: GoogleFonts.lexend(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: isCompleted
                                                ? Colors.green.shade200
                                                : (isLocked ? Colors.grey.shade400 : _yellowPrimary),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (m.lessonTitle != null || durationText.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        if (m.lessonTitle != null)
                                          Expanded(
                                            child: Text(
                                              'Bài học: ${m.lessonTitle}',
                                              style: GoogleFonts.lexend(fontSize: 13, color: Colors.grey.shade300),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        if (durationText.isNotEmpty) ...[
                                          const SizedBox(width: 8),
                                          Text(
                                            durationText,
                                            style: GoogleFonts.lexend(fontSize: 12, color: _yellowPrimary),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                  const SizedBox(height: 10),
                                  SizedBox(
                                    height: 46,
                                    width: double.infinity,
                                    child: ElevatedButton.icon(
                                      onPressed: isLocked
                                          ? () {
                                              HapticFeedback.vibrate();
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
                        ],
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
    final isMember = _memberStatus?.isMember ?? false;

    if (!isMember) {
      return SliverToBoxAdapter(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFE5E7EB), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _yellowPrimary.withValues(alpha: 0.18),
                  border: Border.all(color: _yellowPrimary, width: 2),
                ),
                child: const Center(
                  child: Icon(Icons.military_tech_rounded, size: 34, color: _amberDark),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Bảng Vàng Đua Top Hội Viên',
                style: GoogleFonts.lexend(fontSize: 17, fontWeight: FontWeight.bold, color: _textDark),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Bảng Xếp Hạng Thi Đua mùa giải chỉ hiển thị cho Hội viên. Hãy gia nhập Cộng đồng "${_community?.name ?? ""}" để cùng tranh tài và vinh danh nhé!',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 13.5, color: Colors.grey.shade600, height: 1.45),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: _handleJoinCommunity,
                  icon: const Icon(Icons.group_add_rounded, color: Colors.black),
                  label: Text(
                    'Gia nhập Cộng đồng',
                    style: GoogleFonts.lexend(fontSize: 14.5, fontWeight: FontWeight.bold, color: Colors.black),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _yellowPrimary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 2,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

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
                'Hãy làm bài học Chặng để ghi danh lên Bảng Vàng!',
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

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: index == 0
                  ? const Color(0xFFFEF3C7)
                  : (index == 1
                      ? const Color(0xFFF1F5F9)
                      : (index == 2 ? const Color(0xFFFFEDD5) : Colors.white)),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: index == 0
                    ? _yellowPrimary
                    : (index == 1
                        ? Colors.grey.shade400
                        : (index == 2 ? const Color(0xFFFB923C) : const Color(0xFFE5E7EB))),
                width: index < 3 ? 1.5 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: index == 0
                      ? _yellowPrimary
                      : (index == 1
                          ? const Color(0xFF94A3B8)
                          : (index == 2 ? const Color(0xFFF97316) : Colors.grey.shade200)),
                ),
                child: Center(
                  child: Text(
                    '${index + 1}',
                    style: GoogleFonts.lexend(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: index < 3 ? Colors.black : Colors.grey.shade700,
                    ),
                  ),
                ),
              ),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      m.fullName.isNotEmpty ? m.fullName : 'Hội viên ẩn danh',
                      style: GoogleFonts.lexend(fontSize: 15, fontWeight: FontWeight.bold, color: _textDark),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (index < 3)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: index == 0
                            ? _yellowPrimary.withValues(alpha: 0.3)
                            : (index == 1
                                ? Colors.grey.shade300
                                : const Color(0xFFFB923C).withValues(alpha: 0.3)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        index == 0 ? '👑 Quán Quân' : (index == 1 ? '🥈 Á Quân' : '🥉 Hạng 3'),
                        style: GoogleFonts.lexend(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: index == 0
                              ? _amberDark
                              : (index == 1 ? Colors.grey.shade800 : const Color(0xFFC2410C)),
                        ),
                      ),
                    ),
                ],
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  title,
                  style: GoogleFonts.inter(fontSize: 12.5, color: Colors.grey.shade600),
                ),
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatNumber(m.pointsContributed),
                    style: GoogleFonts.lexend(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: _amberDark,
                    ),
                  ),
                  Text(
                    'XP Đóng góp',
                    style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.grey.shade500),
                  ),
                ],
              ),
            ),
          );
        },
        childCount: _topMembers.length,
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
                _loadCommunityData();
              },
              icon: const Icon(Icons.refresh),
              label: Text('Thử lại', style: GoogleFonts.lexend(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommunityTabHeaderDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  _CommunityTabHeaderDelegate({required this.tabBar});

  @override
  double get minExtent => 48;
  @override
  double get maxExtent => 48;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: const Color(0xFFF3F1FA),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: tabBar,
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _CommunityTabHeaderDelegate oldDelegate) => false;
}

class _CommunityDetailSkeleton extends StatelessWidget {
  const _CommunityDetailSkeleton();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Container(
            height: 160,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(24),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          const SizedBox(height: 16),
          ...List.generate(3, (i) => Container(
                height: 120,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(20),
                ),
              )),
        ],
      ),
    );
  }
}
