/* Hallmark · pre-emit critique: P5 H5 E5 S5 R5 V5 · redesign: CommunityTab */

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../accessibility/app_context_collector.dart';
import '../../../accessibility/system_settings_manager.dart';
import '../../../config/routes/app_routes.dart';
import '../../../core/services/community_service.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/utils/app_formatter.dart';
import 'community_detail_screen.dart';

/// Tab Cộng Đồng — Tìm kiếm, xem danh sách và gia nhập các Cộng đồng thi đua ALS
/// Thiết kế chuẩn Hallmark Design System & Mobile Accessibility cho Người Khiếm Thị.
class CommunityTab extends StatefulWidget {
  const CommunityTab({super.key});

  static Future<Map<String, dynamic>> Function(String idOrName)? activeJoinCommunityHandler;
  static Future<Map<String, dynamic>> Function(String idOrName)? activeLeaveCommunityHandler;
  static void Function(String tier)? activeFilterTierHandler;
  static void Function(String? query, String? tier)? activeSearchCommunityHandler;
  static bool Function(String? name, int? index, bool onlyJoined)? activeOpenCommunityDetailHandler;
  static Future<Map<String, dynamic>> Function()? activeCheckInHandler;
  static Future<void> Function()? activeReloadDataHandler;
  static List<JoinedCommunityDetail> Function()? activeGetJoinedCommunitiesHandler;
  static List<CommunityInfo> Function()? activeGetDiscoveryCommunitiesHandler;
  static List<CommunityInfo> Function()? activeGetTopLeaderboardHandler;
  static List<CommunityTopMember> Function()? activeGetStreakLeaderboardHandler;

  @override
  State<CommunityTab> createState() => _CommunityTabState();
}

class _CommunityTabState extends State<CommunityTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  // 🎨 Hallmark Design System Tokens (Đồng nhất 100% với HomeTab & SettingsTab)
  static const Color _yellowPrimary = Color(0xFFFACC15); // Warm Golden Yellow
  static const Color _amberDark = Color(0xFFD97706);     // Dark Amber Accent
  static const Color _tealAccent = Color(0xFF00897B);    // Teal Verified Accent
  static const Color _textDark = Color(0xFF111827);      // Primary Text Dark
  static const Color _textMuted = Color(0xFF6B7280);     // Secondary Text Muted
  static const Color _surfaceBg = Color(0xFFF6F5FA);     // App Background Slate
  static const Color _cardBorder = Color(0xFFE5E3ED);    // Light Card Border
  static const Color _darkCardBg = Color(0xFF1E293B);    // Dark Navy Accent Card

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  Timer? _debounceTimer;

  List<CommunityInfo> _communities = [];
  List<JoinedCommunityDetail> _joinedCommunities = [];
  List<CommunityTopMember> _globalStreakLeaders = [];
  Set<String> _joinedCommunityIds = {};
  CommunitySeasonInfo? _activeSeason;
  bool _isLoading = true;
  bool _isCheckingInQuick = false;
  String _selectedTier = 'Tất cả';
  String _searchQuery = '';
  String? _actionLoadingCommunityId;
  String _topLeaderboardMode = 'community'; // 'community' | 'streak'

  bool _isJoinedExpanded = false;
  bool _isTop10Expanded = false;

  final List<String> _tierFilters = [
    'Tất cả',
    'Diamond',
    'Platinum',
    'Gold',
    'Silver',
    'Bronze',
  ];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);

    CommunityTab.activeJoinCommunityHandler = (idOrName) async {
      CommunityInfo? target;
      for (final c in _communities) {
        if (c.id == idOrName || c.name.toLowerCase().contains(idOrName.toLowerCase())) {
          target = c;
          break;
        }
      }
      if (target != null) {
        final isJoined = _joinedCommunityIds.contains(target.id);
        if (isJoined) {
          return {'success': true, 'message': 'Bạn đã gia nhập cộng đồng ${target.name}.'};
        }
        final res = await CommunityService.instance.joinCommunity(target.id);
        await _loadData();
        return res;
      }
      return {'success': false, 'error': 'Không tìm thấy cộng đồng "$idOrName".'};
    };

    CommunityTab.activeLeaveCommunityHandler = (idOrName) async {
      String? targetId;
      for (final j in _joinedCommunities) {
        if (j.community.id == idOrName || j.community.name.toLowerCase().contains(idOrName.toLowerCase())) {
          targetId = j.community.id;
          break;
        }
      }
      if (targetId == null) {
        for (final c in _communities) {
          if (c.id == idOrName || c.name.toLowerCase().contains(idOrName.toLowerCase())) {
            targetId = c.id;
            break;
          }
        }
      }
      if (targetId != null) {
        final res = await CommunityService.instance.leaveCommunity(targetId);
        await _loadData();
        return res;
      }
      return {'success': false, 'error': 'Không tìm thấy cộng đồng "$idOrName".'};
    };

    CommunityTab.activeReloadDataHandler = () async {
      if (mounted) await _loadData();
    };

    CommunityTab.activeFilterTierHandler = (tier) {
      if (mounted) {
        setState(() {
          _selectedTier = tier;
        });
        _loadData();
      }
    };

    CommunityTab.activeSearchCommunityHandler = (query, tier) {
      if (mounted) {
        setState(() {
          if (query != null) {
            _searchQuery = query;
            _searchController.text = query;
          }
          if (tier != null && tier.isNotEmpty) {
            _selectedTier = tier;
          }
        });
        _loadData();
      }
    };

    CommunityTab.activeOpenCommunityDetailHandler = (name, index, onlyJoined) {
      if (!mounted) return false;
      CommunityInfo? target;
      final sourceList = onlyJoined ? _joinedCommunities.map((j) => j.community).toList() : _communities;

      if (index != null && index >= 0 && index < sourceList.length) {
        target = sourceList[index];
      } else if (name != null && name.isNotEmpty) {
        final q = name.toLowerCase().trim();
        for (final c in sourceList) {
          if (c.name.toLowerCase().contains(q)) {
            target = c;
            break;
          }
        }
      }

      if (target != null) {
        _openCommunityDetail(target);
        return true;
      }
      return false;
    };

    CommunityTab.activeCheckInHandler = () async {
      final activeUnchecked = _joinedCommunities
          .where((item) => !item.community.isFrozen && !item.memberStatus.hasCheckedInToday)
          .toList();

      if (activeUnchecked.isEmpty) {
        final anyActive = _joinedCommunities.any((item) => !item.community.isFrozen);
        if (!anyActive && _joinedCommunities.isNotEmpty) {
          final msg = 'Cộng đồng bạn tham gia đang bị tạm khóa nên không thể điểm danh.';
          await SystemSettingsManager.instance.speakAndWait(msg);
          return {'success': false, 'error': msg};
        }
        final msg = 'Bạn đã điểm danh tất cả cộng đồng hôm nay rồi.';
        await SystemSettingsManager.instance.speakAndWait(msg);
        return {'success': false, 'error': msg};
      }

      await _handleQuickCheckIn();
      return {'success': true};
    };

    CommunityTab.activeGetJoinedCommunitiesHandler = () => _joinedCommunities;
    CommunityTab.activeGetDiscoveryCommunitiesHandler = () => _communities;
    CommunityTab.activeGetTopLeaderboardHandler = () {
      final list = List<CommunityInfo>.from(_communities);
      list.sort((a, b) => b.memberCount.compareTo(a.memberCount));
      return list.take(10).toList();
    };
    CommunityTab.activeGetStreakLeaderboardHandler = () => _globalStreakLeaders;

    _loadData(isInitial: true);
    AppContextCollector.instance.registerScrollController(_scrollController, screenKey: 'community_tab');
  }

  @override
  void dispose() {
    CommunityTab.activeJoinCommunityHandler = null;
    CommunityTab.activeLeaveCommunityHandler = null;
    CommunityTab.activeFilterTierHandler = null;
    CommunityTab.activeSearchCommunityHandler = null;
    CommunityTab.activeOpenCommunityDetailHandler = null;
    CommunityTab.activeCheckInHandler = null;
    CommunityTab.activeReloadDataHandler = null;
    CommunityTab.activeGetJoinedCommunitiesHandler = null;
    CommunityTab.activeGetDiscoveryCommunitiesHandler = null;
    CommunityTab.activeGetTopLeaderboardHandler = null;
    CommunityTab.activeGetStreakLeaderboardHandler = null;
    AppContextCollector.instance.unregisterScrollController(_scrollController, screenKey: 'community_tab');
    _debounceTimer?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _searchFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        setState(() {
          _searchQuery = _searchController.text;
        });
        _loadData();
      }
    });
  }

  // In-memory cache for instant 0ms tab switching
  static List<CommunityInfo>? _cachedCommunities;
  static List<JoinedCommunityDetail>? _cachedJoined;
  static List<CommunityTopMember>? _cachedStreakLeaders;
  static CommunitySeasonInfo? _cachedActiveSeason;

  Future<void> _loadData({bool isInitial = false}) async {
    // Nếu có cache, render ngay lập tức cho người dùng
    if (_cachedCommunities != null && isInitial) {
      final joined = _cachedJoined ?? [];
      final joinedIds = joined.map((j) => j.community.id).toSet();
      setState(() {
        _communities = _cachedCommunities!;
        _joinedCommunities = joined;
        _joinedCommunityIds = joinedIds;
        _globalStreakLeaders = _cachedStreakLeaders ?? [];
        _activeSeason = _cachedActiveSeason;
        _isLoading = false;
      });
    }

    try {
      final results = await Future.wait([
        CommunityService.instance.getAllCommunities(
          searchQuery: _searchQuery,
          tierFilter: _selectedTier,
        ),
        CommunityService.instance.getJoinedCommunitiesWithStatus(),
        CommunityService.instance.getGlobalStreakLeaderboard(limit: 10),
        CommunityService.instance.getActiveSeason(),
      ]);

      if (!mounted) return;

      final communities = results[0] as List<CommunityInfo>;
      final joined = results[1] as List<JoinedCommunityDetail>;
      final joinedIds = joined.map((j) => j.community.id).toSet();
      final streakLeaders = results[2] as List<CommunityTopMember>;
      final activeSeason = results[3] as CommunitySeasonInfo?;

      // Lưu cache
      _cachedCommunities = communities;
      _cachedJoined = joined;
      _cachedStreakLeaders = streakLeaders;
      _cachedActiveSeason = activeSeason;

      setState(() {
        _communities = communities;
        _joinedCommunities = joined;
        _joinedCommunityIds = joinedIds;
        _globalStreakLeaders = streakLeaders;
        _activeSeason = activeSeason;
        _isLoading = false;
      });

      // Đăng ký danh sách cho trợ lý giọng nói & Trợ năng màn hình khiếm thị
      AppContextCollector.instance.setVisibleAudioItems(
        communities.map((c) => {
          'id': c.id,
          'title': c.name,
          'tier': c.tier,
          'isJoined': joinedIds.contains(c.id),
        }).toList(),
      );

      AppContextCollector.instance.setCommunityContext(
        joinedCommunities: joined.map((j) => {
          'id': j.community.id,
          'name': j.community.name,
          'tier': j.community.tier,
          'level': j.community.level,
          'pointsContributed': j.memberStatus.pointsContributed,
          'todayXpContributed': j.memberStatus.todayXpContributed,
          'streakCount': j.memberStatus.streakCount,
        }).toList(),
        visibleCommunities: communities.map((c) => {
          'id': c.id,
          'name': c.name,
          'tier': c.tier,
          'level': c.level,
          'memberCount': c.memberCount,
          'seasonPoints': c.seasonPoints,
          'isJoined': joinedIds.contains(c.id),
        }).toList(),
      );
    } catch (e) {
      debugPrint('[CommunityTab] Load data error: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// Hiển thị hộp thoại yêu cầu đăng nhập đối với tài khoản Khách
  void _showGuestLoginPromptDialog(String action) {
    HapticFeedback.mediumImpact();
    SemanticsService.announce('Bạn đang ở chế độ Khách. Vui lòng đăng nhập để $action.', TextDirection.ltr);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        actionsPadding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.lock_outline_rounded, color: Color(0xFFD97706), size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Yêu Cầu Đăng Nhập',
                style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
              ),
            ),
          ],
        ),
        content: Text(
          'Tài khoản Khách chỉ có thể nghe audio bài học. Vui lòng đăng nhập bằng tài khoản Google để $action!',
          style: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF4B5563), height: 1.45),
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text('Để sau', style: GoogleFonts.inter(color: Colors.grey.shade600, fontWeight: FontWeight.w600)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).pushNamed(AppRoutes.login);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFACC15),
                    foregroundColor: const Color(0xFF0F172A),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: Text('Đăng nhập', style: GoogleFonts.inter(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _handleJoinLeave(CommunityInfo comm) async {
    final isJoined = _joinedCommunityIds.contains(comm.id);

    // Chặn tài khoản Khách tham gia Cộng đồng
    if (!isJoined && SupabaseService.currentUserId == null) {
      _showGuestLoginPromptDialog('tham gia Cộng đồng và đóng góp điểm thi đua');
      return;
    }

    setState(() => _actionLoadingCommunityId = comm.id);

    if (isJoined) {
      final res = await CommunityService.instance.leaveCommunity(comm.id);
      if (!mounted) return;
      setState(() => _actionLoadingCommunityId = null);

      if (res['success'] == true) {
        HapticFeedback.mediumImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['message']?.toString() ?? 'Đã rời khỏi Cộng đồng.',
              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500),
            ),
            backgroundColor: _textDark,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
        SemanticsService.announce('Đã rời khỏi Cộng đồng ${comm.name}', TextDirection.ltr);
        _loadData();
      }
    } else {
      final res = await CommunityService.instance.joinCommunity(comm.id);
      if (!mounted) return;
      setState(() => _actionLoadingCommunityId = null);

      if (res['success'] == true) {
        HapticFeedback.mediumImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['message']?.toString() ?? 'Gia nhập Cộng đồng thành công!',
              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            backgroundColor: _tealAccent,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
        SemanticsService.announce('Gia nhập Cộng đồng ${comm.name} thành công!', TextDirection.ltr);
        _loadData();
      } else {
        HapticFeedback.vibrate();
        final errorMsg = res['error']?.toString() ?? 'Không thể gia nhập.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              errorMsg,
              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500),
            ),
            backgroundColor: const Color(0xFFDC2626),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
        SemanticsService.announce(errorMsg, TextDirection.ltr);
      }
    }
  }

  void _showJoinRequiredDialog(CommunityInfo comm) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: const BoxDecoration(
            color: Color(0xFF0C0A1C),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: _yellowPrimary, width: 2)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _yellowPrimary.withValues(alpha: 0.15),
                  border: Border.all(color: _yellowPrimary, width: 2),
                ),
                child: const Center(
                  child: Icon(Icons.groups_rounded, color: _yellowPrimary, size: 34),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Gia nhập Cộng đồng',
                style: GoogleFonts.lexend(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
              ),
              const SizedBox(height: 8),
              Text(
                'Bạn cần gia nhập "${comm.name}" để mở khóa và xem Lộ trình thi đua, bài học chặng và Bảng xếp hạng bên trong.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 14, color: Colors.grey.shade300, height: 1.45),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.of(ctx).pop();
                    await _handleJoinLeave(comm);
                    if (_joinedCommunityIds.contains(comm.id)) {
                      _openCommunityDetail(comm);
                    }
                  },
                  icon: const Icon(Icons.group_add_rounded, color: Colors.black),
                  label: Text(
                    'Gia nhập ngay để vào xem',
                    style: GoogleFonts.lexend(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.black),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _yellowPrimary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text('Đóng', style: GoogleFonts.inter(color: Colors.grey.shade400)),
              ),
            ],
          ),
        );
      },
    );
  }

  void _openCommunityDetail(CommunityInfo comm) {
    if (comm.isFrozen) {
      HapticFeedback.vibrate();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Cộng đồng "${comm.name}" đang bị khóa. ${comm.freezeReason != null ? "Lý do: ${comm.freezeReason}" : ""}',
            style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500),
          ),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    final isJoined = _joinedCommunityIds.contains(comm.id);
    if (!isJoined) {
      HapticFeedback.vibrate();
      _showJoinRequiredDialog(comm);
      return;
    }

    HapticFeedback.lightImpact();
    CommunityMemberStatus? memberStatus;
    for (final j in _joinedCommunities) {
      if (j.community.id == comm.id) {
        memberStatus = j.memberStatus;
        break;
      }
    }

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CommunityDetailScreen(
          communityId: comm.id,
          creatorId: comm.creatorId,
          communityName: comm.name,
          initialCommunity: comm,
          initialMemberStatus: memberStatus,
        ),
      ),
    ).then((_) => _loadData());
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      backgroundColor: _surfaceBg,
      body: SafeArea(
        child: _isLoading
            ? const SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                child: _CommunitySkeletonWidget(),
              )
            : RefreshIndicator(
                onRefresh: _loadData,
                color: _amberDark,
                child: SingleChildScrollView(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ─── 🔍 Focus Priority #1: Ô Tìm Kiếm & Dải Bộ Lọc Trượt Ngang ───
                      _buildHeaderSearchAndFilterSection(),

                      const SizedBox(height: 16),

                      // ─── ⚡ Focus Priority #2: Tiến Độ XP Cá Nhân Hàng Ngày ─────────
                      _buildPersonalDailyProgressCard(),

                      const SizedBox(height: 16),

                      // ─── 📍 Focus Priority #3: Cộng Đồng Đã Tham Gia ───────────────
                      _buildJoinedCommunitiesSection(),

                      const SizedBox(height: 18),

                      // ─── 🏆 Focus Priority #4: Bảng Xếp Hạng Top 10 ─────────────────
                      _buildTop10LeaderboardSection(),

                      const SizedBox(height: 20),

                      // ─── 🌐 Focus Priority #5: Danh Sách Khám Phá / Kết Quả Tìm Kiếm ─
                      _buildExploreCommunitiesSection(),

                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  /// 🔍 Khối Tìm Kiếm & Dải Bộ Lọc Trượt Ngang Trợ Năng (Focus Priority #1)
  Widget _buildHeaderSearchAndFilterSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Ô Tìm Kiếm (Đạt Focus màn hình đầu tiên)
          Semantics(
            label: 'Ô tìm kiếm Cộng đồng hoặc Tác giả',
            hint: 'Nhập tên cộng đồng hoặc tên tác giả để tìm kiếm ngay',
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: _textDark,
              ),
              decoration: InputDecoration(
                hintText: 'Nhập tên Cộng đồng, Tác giả...',
                hintStyle: GoogleFonts.inter(
                  fontSize: 14,
                  color: _textMuted,
                ),
                prefixIcon: const Icon(Icons.search_rounded, color: _amberDark, size: 24),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.cancel_rounded, color: Colors.grey, size: 20),
                        tooltip: 'Xóa từ khóa tìm kiếm',
                        onPressed: () {
                          _searchController.clear();
                          _searchFocusNode.unfocus();
                          SemanticsService.announce('Đã xóa từ khóa tìm kiếm.', TextDirection.ltr);
                        },
                      )
                    : null,
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _amberDark, width: 2.0),
                ),
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Thanh Bộ Lọc Trượt Ngang (Touch Target 48dp Chuẩn Trợ Năng Khiếm Thị)
          Semantics(
            container: true,
            label: 'Thanh bộ lọc trượt ngang hạng cộng đồng, chọn một hạng để lọc danh sách',
            child: SizedBox(
              height: 48,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _tierFilters.length,
                itemBuilder: (context, index) {
                  final tier = _tierFilters[index];
                  final isSelected = _selectedTier == tier;

                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Semantics(
                      button: true,
                      selected: isSelected,
                      label: 'Lọc theo Hạng $tier',
                      hint: 'Chạm hai lần để lọc danh sách theo hạng $tier',
                      child: SizedBox(
                        height: 48,
                        child: FilterChip(
                          label: Text(
                            tier,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                              color: isSelected ? Colors.white : _textDark,
                            ),
                          ),
                          selected: isSelected,
                          onSelected: (selected) {
                            if (selected) {
                              HapticFeedback.lightImpact();
                              SemanticsService.announce('Đã chọn lọc hạng $tier', TextDirection.ltr);
                              setState(() {
                                _selectedTier = tier;
                              });
                              _loadData();
                            }
                          },
                          selectedColor: _amberDark,
                          backgroundColor: const Color(0xFFF1F5F9),
                          checkmarkColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                              color: isSelected ? _amberDark : const Color(0xFFCBD5E1),
                              width: isSelected ? 1.5 : 1.0,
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
        ],
      ),
    );
  }

  /// Xử lý Điểm danh nhanh từ màn hình chính Cộng đồng (Chỉ điểm danh cho các cộng đồng KHÔNG BỊ KHÓA)
  Future<void> _handleQuickCheckIn() async {
    if (_isCheckingInQuick) return;

    if (SupabaseService.currentUserId == null) {
      _showGuestLoginPromptDialog('thực hiện điểm danh và nhận điểm thưởng');
      return;
    }

    // Lọc ra các cộng đồng hợp lệ đã tham gia mà KHÔNG BỊ KHÓA và CHƯA ĐIỂM DANH HÔM NAY
    final activeUnchecked = _joinedCommunities
        .where((item) => !item.community.isFrozen && !item.memberStatus.hasCheckedInToday)
        .toList();

    if (activeUnchecked.isEmpty) {
      final anyActive = _joinedCommunities.any((item) => !item.community.isFrozen);
      final msg = (!anyActive && _joinedCommunities.isNotEmpty)
          ? '🔒 Cộng đồng bạn tham gia đang bị tạm khóa nên không thể điểm danh.'
          : '✅ Bạn đã điểm danh hôm nay rồi!';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: (!anyActive && _joinedCommunities.isNotEmpty) ? const Color(0xFFDC2626) : Colors.grey.shade800,
          behavior: SnackBarBehavior.floating,
        ),
      );
      SystemSettingsManager.instance.speak(msg);
      return;
    }

    setState(() => _isCheckingInQuick = true);

    int totalXpEarned = 0;
    int successCount = 0;
    bool hasStreakBonus = false;
    String lastMessage = '';

    for (final item in activeUnchecked) {
      final res = await CommunityService.instance.checkIn(item.community.id);
      if (res.success) {
        successCount++;
        totalXpEarned += res.xpEarned;
        if (res.isStreakBonus) hasStreakBonus = true;
        lastMessage = res.message ?? '';
      }
    }

    if (!mounted) return;
    setState(() => _isCheckingInQuick = false);

    if (successCount > 0) {
      HapticFeedback.heavyImpact();
      SystemSound.play(SystemSoundType.click);
      final msg = successCount == 1 && lastMessage.isNotEmpty
          ? lastMessage
          : (hasStreakBonus
              ? '🔥 Điểm danh thành công $successCount cộng đồng! Nhận x2 thưởng: +${formatNumber(totalXpEarned)} XP!'
              : '🎉 Điểm danh thành công $successCount cộng đồng! Nhận +${formatNumber(totalXpEarned)} XP!');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Text(hasStreakBonus ? '🔥 ' : '🎉 ', style: const TextStyle(fontSize: 18)),
              Expanded(
                child: Text(
                  msg,
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: Colors.white),
                ),
              ),
            ],
          ),
          backgroundColor: hasStreakBonus ? const Color(0xFFEA580C) : _tealAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
      SemanticsService.announce(msg, TextDirection.ltr);
      SystemSettingsManager.instance.speak(msg);
      _loadData();
    } else {
      HapticFeedback.vibrate();
      final msg = 'Không thể điểm danh do cộng đồng đang bị tạm khóa hoặc đã điểm danh.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: const Color(0xFFDC2626), behavior: SnackBarBehavior.floating),
      );
      SemanticsService.announce(msg, TextDirection.ltr);
      SystemSettingsManager.instance.speak(msg);
    }
  }

  /// ⚡ Khối Tiến Độ XP Cá Nhân Hàng Ngày & Chuỗi Điểm Danh
  Widget _buildPersonalDailyProgressCard() {
    int totalTodayXp = 0;
    int maxStreak = 0;

    // Phân loại cộng đồng đang hoạt động vs bị khóa
    final activeJoined = _joinedCommunities.where((item) => !item.community.isFrozen).toList();
    final frozenJoined = _joinedCommunities.where((item) => item.community.isFrozen).toList();
    final activeUnchecked = activeJoined.where((item) => !item.memberStatus.hasCheckedInToday).toList();

    for (final item in _joinedCommunities) {
      totalTodayXp += item.memberStatus.todayXpContributed;
    }

    for (final item in (activeJoined.isNotEmpty ? activeJoined : frozenJoined)) {
      if (item.memberStatus.streakCount > maxStreak) {
        maxStreak = item.memberStatus.streakCount;
      }
    }

    final isLimitReached = totalTodayXp >= 15000;
    final progress = (totalTodayXp / 15000.0).clamp(0.0, 1.0);
    final bool isAllJoinedFrozen = activeJoined.isEmpty && frozenJoined.isNotEmpty;
    final bool isAllActiveCheckedIn = activeJoined.isNotEmpty && activeUnchecked.isEmpty;
    final bool canCheckIn = activeUnchecked.isNotEmpty;
    final bool hasAnyStreakBonus = activeUnchecked.any((item) {
      final nextStreak = item.memberStatus.streakCount + 1;
      return nextStreak >= 7 && (nextStreak % 7 == 0);
    });

    final semanticsLabel =
        'Báo cáo tiến độ học tập hôm nay. Tổng số XP tích lũy: ${formatNumber(totalTodayXp)} trên 15,000 XP giới hạn. Chuỗi điểm danh: $maxStreak ngày. ${isLimitReached ? "Bạn đã đạt giới hạn cày điểm hôm nay." : "Hãy tiếp tục nghe audio bài học để đóng góp điểm cho cộng đồng."}';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _darkCardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _amberDark.withValues(alpha: 0.3), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            label: semanticsLabel,
            excludeSemantics: true,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _amberDark.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.bolt_rounded, color: _yellowPrimary, size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'TIẾN ĐỘ TÍCH LŨY XP HÔM NAY',
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                Text(
                  '${formatNumber(totalTodayXp)} / 15K',
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: isLimitReached ? const Color(0xFF4ADE80) : _yellowPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: Colors.white12,
                color: isLimitReached ? const Color(0xFF4ADE80) : _yellowPrimary,
              ),
            ),
          ),
          if (_joinedCommunities.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(color: Colors.white10, height: 1),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Semantics(
                  label: 'Chuỗi điểm danh $maxStreak ngày liên tiếp',
                  excludeSemantics: true,
                  child: Row(
                    children: [
                      const Icon(Icons.local_fire_department_rounded, color: Color(0xFFFB923C), size: 18),
                      const SizedBox(width: 4),
                      Text(
                        'Chuỗi: $maxStreak ngày',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: maxStreak >= 7 ? const Color(0xFFFB923C) : Colors.white,
                        ),
                      ),
                      if (maxStreak >= 7) ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEA580C).withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'x2 XP',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color: const Color(0xFFFB923C),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (isAllJoinedFrozen)
                  Semantics(
                    label: 'Tất cả cộng đồng của bạn hiện đang bị khóa',
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDC2626).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFDC2626).withValues(alpha: 0.5)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.lock_rounded, color: Color(0xFFF87171), size: 14),
                          const SizedBox(width: 4),
                          Text(
                            'Cộng đồng bị khóa',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFF87171),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (isAllActiveCheckedIn)
                  Semantics(
                    label: 'Đã điểm danh hôm nay',
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.check_circle_rounded, color: Color(0xFF4ADE80), size: 14),
                          const SizedBox(width: 4),
                          Text(
                            'Đã điểm danh',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF4ADE80),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (canCheckIn)
                  Semantics(
                    button: true,
                    label: hasAnyStreakBonus ? 'Điểm danh hằng ngày, nhận nhân hai XP' : 'Điểm danh hằng ngày, nhận cộng một nghìn XP',
                    child: SizedBox(
                      height: 32,
                      child: ElevatedButton.icon(
                        onPressed: _isCheckingInQuick ? null : _handleQuickCheckIn,
                        icon: _isCheckingInQuick
                            ? const SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                              )
                            : Icon(
                                hasAnyStreakBonus ? Icons.card_giftcard_rounded : Icons.local_fire_department_rounded,
                                size: 14,
                                color: Colors.black,
                              ),
                        label: Text(
                          hasAnyStreakBonus ? 'Điểm danh (x2 XP)' : 'Điểm danh (+1K)',
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            color: Colors.black,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: hasAnyStreakBonus ? const Color(0xFFFB923C) : _yellowPrimary,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          elevation: 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// 📍 Phần hiển thị các Cộng đồng Độc giả ĐÃ GIA NHẬP
  Widget _buildJoinedCommunitiesSection() {
    final displayList = _isJoinedExpanded
        ? _joinedCommunities
        : _joinedCommunities.take(3).toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: _tealAccent.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.verified_rounded, color: _tealAccent, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'CỘNG ĐỒNG ĐÃ THAM GIA (${_joinedCommunities.length})',
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: _textDark,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (_joinedCommunities.isEmpty)
            Semantics(
              label: 'Bạn chưa gia nhập Cộng đồng nào. Hãy khám phá bên dưới để gia nhập.',
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: _amberDark, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Bạn chưa gia nhập Cộng đồng nào. Hãy bấm nút Khám phá để tham gia thi đua nhé!',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: _textMuted,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Column(
              children: [
                ...displayList.map((item) {
                  final comm = item.community;
                  final status = item.memberStatus;
                  final todayXp = status.todayXpContributed;
                  final isLimitReached = todayXp >= 15000;
                  final xpProgress = (todayXp / 15000.0).clamp(0.0, 1.0);

                  final semanticsText = comm.isFrozen
                      ? 'Cộng đồng ${comm.name}. ĐÃ BỊ KHÓA. Lý do: ${comm.freezeReason ?? "Vi phạm quy chế"}.'
                      : 'Cộng đồng ${comm.name}, Đã gia nhập. Hạng ${comm.tier}. Tiến độ cày XP hôm nay $todayXp trên 15000 XP.';

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: comm.isFrozen ? const Color(0xFF1E0B13) : _darkCardBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: comm.isFrozen ? const Color(0xFFDC2626) : _yellowPrimary.withValues(alpha: 0.3),
                        width: comm.isFrozen ? 1.5 : 1.0,
                      ),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _openCommunityDetail(comm),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Semantics(
                                label: semanticsText,
                                excludeSemantics: true,
                                child: Row(
                                  children: [
                                    Icon(
                                      comm.isFrozen ? Icons.lock_rounded : Icons.emoji_events_rounded,
                                      color: comm.isFrozen ? const Color(0xFFDC2626) : _yellowPrimary,
                                      size: 22,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            comm.name,
                                            style: GoogleFonts.inter(
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          if (comm.isFrozen && comm.freezeReason != null)
                                            Text(
                                              'Lý do: ${comm.freezeReason}',
                                              style: GoogleFonts.inter(
                                                fontSize: 11,
                                                color: const Color(0xFFF87171),
                                                fontStyle: FontStyle.italic,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: _yellowPrimary.withValues(alpha: 0.2),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: _yellowPrimary, width: 1),
                                      ),
                                      child: Text(
                                        comm.tier,
                                        style: GoogleFonts.inter(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: _yellowPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 10),
                              ExcludeSemantics(
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Tích lũy hôm nay:',
                                      style: GoogleFonts.inter(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: _yellowPrimary,
                                      ),
                                    ),
                                    Text(
                                      '${formatNumber(todayXp)} / 15,000 XP',
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: isLimitReached ? const Color(0xFF4ADE80) : Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              ExcludeSemantics(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: xpProgress,
                                    minHeight: 6,
                                    backgroundColor: Colors.white12,
                                    color: isLimitReached ? const Color(0xFF4ADE80) : _yellowPrimary,
                                  ),
                                ),
                              ),

                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Semantics(
                                    button: true,
                                    label: 'Rời khỏi cộng đồng ${comm.name}',
                                    child: SizedBox(
                                      height: 48,
                                      child: TextButton.icon(
                                        onPressed: () => _handleJoinLeave(comm),
                                        icon: const Icon(Icons.logout_rounded, size: 16, color: Colors.grey),
                                        label: Text(
                                          'Rời khỏi',
                                          style: GoogleFonts.inter(
                                            fontSize: 12.5,
                                            color: Colors.grey.shade400,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Semantics(
                                    button: true,
                                    label: 'Vào kênh cộng đồng ${comm.name}',
                                    child: SizedBox(
                                      height: 48,
                                      child: ElevatedButton.icon(
                                        onPressed: () => _openCommunityDetail(comm),
                                        icon: const Icon(Icons.arrow_forward_rounded, size: 16, color: Colors.black),
                                        label: Text(
                                          'Vào Kênh',
                                          style: GoogleFonts.inter(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.black,
                                          ),
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: _yellowPrimary,
                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),

                if (_joinedCommunities.length > 3)
                  Semantics(
                    button: true,
                    label: _isJoinedExpanded
                        ? 'Thu gọn danh sách cộng đồng đã tham gia'
                        : 'Xem tất cả ${_joinedCommunities.length} cộng đồng đã tham gia',
                    child: SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: TextButton.icon(
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          setState(() {
                            _isJoinedExpanded = !_isJoinedExpanded;
                          });
                        },
                        icon: Icon(
                          _isJoinedExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                          color: _tealAccent,
                        ),
                        label: Text(
                          _isJoinedExpanded
                              ? 'Thu gọn danh sách'
                              : 'Xem tất cả (${_joinedCommunities.length}) Cộng đồng',
                          style: GoogleFonts.inter(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: _tealAccent,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  /// 🏆 Phần Bảng Xếp Hạng Top 10 (Hỗ trợ 2 chế độ: 🏆 Cộng Đồng XP & 🔥 Chiến Thần Điểm Danh)
  Widget _buildTop10LeaderboardSection() {
    final top10Communities = _communities.take(10).toList();
    if (top10Communities.isEmpty && _globalStreakLeaders.isEmpty) return const SizedBox.shrink();

    final isStreakMode = _topLeaderboardMode == 'streak';
    final displayCommunityList = _isTop10Expanded ? top10Communities : top10Communities.take(3).toList();
    final displayStreakList = _isTop10Expanded ? _globalStreakLeaders : _globalStreakLeaders.take(3).toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _darkCardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.3), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header + Icon
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isStreakMode ? Icons.local_fire_department_rounded : Icons.emoji_events_rounded,
                  color: const Color(0xFFFBBF24),
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isStreakMode ? 'TOP CHIẾN THẦN ĐIỂM DANH' : 'BẢNG XẾP HẠNG TOP 10 CỘNG ĐỒNG',
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 0.4,
                      ),
                    ),
                    Text(
                      isStreakMode
                          ? 'Hội viên giữ chuỗi điểm danh dài nhất toàn hệ thống'
                          : 'Thứ hạng các Cộng đồng đua Top toàn mạng lưới Audify',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: Colors.grey.shade400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_activeSeason != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFFF59E0B).withValues(alpha: 0.15),
                    const Color(0xFF8B5CF6).withValues(alpha: 0.12),
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.military_tech_rounded,
                      color: Color(0xFFFBBF24),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'MÙA ${_activeSeason!.seasonNumber}: ${_activeSeason!.name.toUpperCase()}',
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                color: const Color(0xFFFBBF24),
                                letterSpacing: 0.3,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981).withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                              ),
                              child: Text(
                                'LIVE',
                                style: GoogleFonts.inter(
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w900,
                                  color: const Color(0xFF34D399),
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          _activeSeason!.endDate != null
                              ? '⏳ Kết thúc: ${_activeSeason!.endDate!.day.toString().padLeft(2, '0')}/${_activeSeason!.endDate!.month.toString().padLeft(2, '0')}/${_activeSeason!.endDate!.year}'
                              : '⏳ Đang diễn ra trực tiếp toàn mạng lưới',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            color: Colors.grey.shade300,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),

          // Segmented Toggle Filter
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () {
                      if (_topLeaderboardMode != 'community') {
                        HapticFeedback.selectionClick();
                        setState(() => _topLeaderboardMode = 'community');
                        SemanticsService.announce('Đã chuyển sang bảng xếp hạng Top Cộng Đồng', TextDirection.ltr);
                      }
                    },
                    borderRadius: BorderRadius.circular(9),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: !isStreakMode ? _yellowPrimary : Colors.transparent,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Center(
                        child: Text(
                          '🏆 Cộng Đồng (XP)',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: !isStreakMode ? Colors.black : Colors.grey.shade400,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: InkWell(
                    onTap: () {
                      if (_topLeaderboardMode != 'streak') {
                        HapticFeedback.selectionClick();
                        setState(() => _topLeaderboardMode = 'streak');
                        SemanticsService.announce('Đã chuyển sang bảng xếp hạng Chuỗi Điểm Danh', TextDirection.ltr);
                      }
                    },
                    borderRadius: BorderRadius.circular(9),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: isStreakMode ? const Color(0xFFFB923C) : Colors.transparent,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Center(
                        child: Text(
                          '🔥 Chuỗi Ngày (Top)',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isStreakMode ? Colors.black : Colors.grey.shade400,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // List Body
          if (!isStreakMode) ...[
            // Mode 1: Community Top List
            Column(
              children: [
                ...List.generate(displayCommunityList.length, (idx) {
                  final comm = displayCommunityList[idx];
                  final rank = idx + 1;

                  final rankColor = rank == 1
                      ? const Color(0xFFFBBF24)
                      : rank == 2
                          ? const Color(0xFFE2E8F0)
                          : rank == 3
                              ? const Color(0xFFF97316)
                              : Colors.grey.shade400;

                  final semanticsText =
                      'Hạng $rank: Cộng đồng ${comm.name}. Hạng Rank ${comm.tier}. Có ${comm.memberCount} hội viên. Tổng ${formatNumber(comm.seasonPoints)} XP.';

                  return MergeSemantics(
                    child: Semantics(
                      container: true,
                      label: semanticsText,
                      hint: comm.isFrozen
                          ? 'Cộng đồng này đang bị khóa, không thể truy cập'
                          : 'Chạm hai lần để xem chi tiết cộng đồng',
                      child: InkWell(
                        onTap: () => _openCommunityDetail(comm),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: comm.isFrozen
                                ? const Color(0xFF2E1065).withValues(alpha: 0.4)
                                : (rank <= 3 ? Colors.white.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.03)),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: comm.isFrozen
                                  ? const Color(0xFFDC2626)
                                  : (rank <= 3 ? rankColor.withValues(alpha: 0.4) : Colors.white10),
                              width: comm.isFrozen ? 1.5 : 1.0,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 46,
                                alignment: Alignment.center,
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                decoration: BoxDecoration(
                                  color: rankColor.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: rankColor, width: 1),
                                ),
                                child: Text(
                                  '#$rank',
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                    color: rankColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      comm.name,
                                      style: GoogleFonts.inter(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${comm.memberCount} hội viên • Hạng ${comm.tier}',
                                      style: GoogleFonts.inter(
                                        fontSize: 11,
                                        color: Colors.grey.shade400,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '${formatNumber(comm.seasonPoints)} XP',
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w900,
                                  color: const Color(0xFFFBBF24),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),

                if (top10Communities.length > 3)
                  Semantics(
                    button: true,
                    label: _isTop10Expanded
                        ? 'Thu gọn danh sách Top 10 cộng đồng'
                        : 'Mở rộng xem tất cả Top 10 cộng đồng thi đua',
                    child: SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: TextButton.icon(
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          setState(() {
                            _isTop10Expanded = !_isTop10Expanded;
                          });
                        },
                        icon: Icon(
                          _isTop10Expanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                          color: const Color(0xFFFBBF24),
                        ),
                        label: Text(
                          _isTop10Expanded ? 'Thu gọn Top 10' : 'Mở rộng xem đầy đủ Top 10',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFFBBF24),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ] else ...[
            // Mode 2: Streak Leaders List
            if (_globalStreakLeaders.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                alignment: Alignment.center,
                child: Text(
                  'Chưa có hội viên nào điểm danh hôm nay.\nHãy trở thành Chiến thần điểm danh đầu tiên!',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(fontSize: 13, color: Colors.grey.shade400),
                ),
              )
            else
              Column(
                children: [
                  ...List.generate(displayStreakList.length, (idx) {
                    final leader = displayStreakList[idx];
                    final rank = idx + 1;

                    final rankColor = rank == 1
                        ? const Color(0xFFFBBF24)
                        : rank == 2
                            ? const Color(0xFFE2E8F0)
                            : rank == 3
                                ? const Color(0xFFF97316)
                                : Colors.grey.shade400;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: rank <= 3 ? Colors.white.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.03),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: rank <= 3 ? rankColor.withValues(alpha: 0.4) : Colors.white10,
                          width: 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            decoration: BoxDecoration(
                              color: rankColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: rankColor, width: 1),
                            ),
                            child: Text(
                              '#$rank',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: rankColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  leader.fullName,
                                  style: GoogleFonts.inter(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  leader.communityName ?? 'Cộng đồng thi đua',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: Colors.grey.shade400,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${leader.streakCount} ngày 🔥',
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                  color: const Color(0xFFFB923C),
                                ),
                              ),
                              if (leader.streakCount >= 7) ...[
                                const SizedBox(width: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEA580C).withValues(alpha: 0.3),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'x2',
                                    style: GoogleFonts.inter(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                      color: const Color(0xFFFB923C),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    );
                  }),

                  if (_globalStreakLeaders.length > 3)
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: TextButton.icon(
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          setState(() {
                            _isTop10Expanded = !_isTop10Expanded;
                          });
                        },
                        icon: Icon(
                          _isTop10Expanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                          color: const Color(0xFFFB923C),
                        ),
                        label: Text(
                          _isTop10Expanded ? 'Thu gọn' : 'Xem đầy đủ Top Chiến Thần',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFFB923C),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ],
      ),
    );
  }

  /// 🌐 Khối Tất Cả / Kết Quả Tìm Kiếm Cộng Đồng
  Widget _buildExploreCommunitiesSection() {
    final titleText = _searchQuery.isNotEmpty
        ? 'KẾT QUẢ TÌM KIẾM (${_communities.length})'
        : 'TẤT CẢ CỘNG ĐỒNG THI ĐUA (${_communities.length})';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.explore_rounded, color: _amberDark, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                titleText,
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: _textDark,
                  letterSpacing: 0.4,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Danh Sách Cộng Đồng (Khám Phá / Tìm Kiếm)
        _communities.isEmpty
            ? _buildEmptyState()
            : ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _communities.length,
                itemBuilder: (context, index) {
                  final comm = _communities[index];
                  final isJoined = _joinedCommunityIds.contains(comm.id);
                  final isLoadingAction = _actionLoadingCommunityId == comm.id;

                  return _buildCommunityCard(comm, isJoined, isLoadingAction, index);
                },
              ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _yellowPrimary.withValues(alpha: 0.15),
              ),
              child: const Icon(Icons.groups_rounded, size: 56, color: _amberDark),
            ),
            const SizedBox(height: 16),
            Text(
              'Không tìm thấy Cộng đồng phù hợp',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Thử thay đổi từ khóa hoặc chọn hạng rank khác',
              style: GoogleFonts.inter(
                fontSize: 13,
                color: _textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCommunityCard(CommunityInfo comm, bool isJoined, bool isLoadingAction, int index) {
    final tierColors = <String, Color>{
      'Bronze': const Color(0xFFCD7F32),
      'Silver': const Color(0xFFC0C0C0),
      'Gold': const Color(0xFFFFD700),
      'Platinum': const Color(0xFFE5E4E2),
      'Diamond': const Color(0xFF00FFFF),
    };
    final tierColor = tierColors[comm.tier] ?? _yellowPrimary;

    final semanticsText = comm.isFrozen
        ? 'Cộng đồng thứ ${index + 1}: ${comm.name}. ĐÃ BỊ KHÓA. Lý do: ${comm.freezeReason ?? "Vi phạm quy chế"}. Không thể truy cập.'
        : 'Cộng đồng thứ ${index + 1}: ${comm.name}. Hạng ${comm.tier}. Có ${comm.memberCount} hội viên. Tổng điểm ${formatNumber(comm.seasonPoints)} XP. ${isJoined ? "Đã gia nhập." : "Chưa gia nhập."}';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: comm.isFrozen ? const Color(0xFF1E0B13) : _darkCardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: comm.isFrozen
              ? const Color(0xFFDC2626)
              : (isJoined ? _tealAccent : _yellowPrimary.withValues(alpha: 0.3)),
          width: comm.isFrozen ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: () => _openCommunityDetail(comm),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  label: semanticsText,
                  excludeSemantics: true,
                  hint: comm.isFrozen
                      ? 'Cộng đồng này đang bị khóa, không thể truy cập'
                      : (isJoined ? 'Chạm hai lần để xem chi tiết Kênh' : 'Chạm hai lần để xem chi tiết hoặc bấm nút Gia nhập bên dưới'),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: comm.isFrozen
                              ? const Color(0xFFDC2626).withValues(alpha: 0.2)
                              : _yellowPrimary.withValues(alpha: 0.15),
                          border: Border.all(
                            color: comm.isFrozen ? const Color(0xFFDC2626) : _yellowPrimary,
                            width: 1.5,
                          ),
                        ),
                        child: Center(
                          child: Icon(
                            comm.isFrozen ? Icons.lock_rounded : Icons.groups_rounded,
                            color: comm.isFrozen ? const Color(0xFFDC2626) : _yellowPrimary,
                            size: 24,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              comm.name,
                              style: GoogleFonts.inter(
                                fontSize: 16.5,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (comm.isFrozen && comm.freezeReason != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  'Lý do khóa: ${comm.freezeReason}',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: const Color(0xFFF87171),
                                    fontStyle: FontStyle.italic,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: tierColor.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: tierColor, width: 1),
                        ),
                        child: Text(
                          comm.tier,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: tierColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                if (comm.description != null && comm.description!.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      comm.description!,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: Colors.grey.shade300,
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],

                  const SizedBox(height: 14),
                  const Divider(color: Colors.white12, height: 1),
                  const SizedBox(height: 12),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'TỔNG ĐIỂM MÙA GIẢI',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey.shade400,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${formatNumber(comm.seasonPoints)} XP',
                            style: GoogleFonts.inter(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w900,
                              color: _yellowPrimary,
                            ),
                          ),
                        ],
                      ),
                      isLoadingAction
                          ? const SizedBox(
                              width: 28,
                              height: 28,
                              child: CircularProgressIndicator(color: _yellowPrimary, strokeWidth: 2.5),
                            )
                          : SizedBox(
                              height: 48,
                              child: isJoined
                                  ? ElevatedButton.icon(
                                      onPressed: () => _openCommunityDetail(comm),
                                      icon: const Icon(Icons.arrow_forward_rounded, size: 18, color: Colors.black),
                                      label: Text(
                                        'Vào xem',
                                        style: GoogleFonts.inter(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.black,
                                        ),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: _yellowPrimary,
                                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        elevation: 2,
                                      ),
                                    )
                                  : ElevatedButton.icon(
                                      onPressed: () => _handleJoinLeave(comm),
                                      icon: const Icon(Icons.group_add_rounded, size: 18, color: Colors.black),
                                      label: Text(
                                        'Gia nhập',
                                        style: GoogleFonts.inter(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.black,
                                        ),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: _yellowPrimary,
                                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        elevation: 2,
                                      ),
                                    ),
                            ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
  }
}

/// Skeleton Loading Animation Widget cho Tab Cộng Đồng (Hallmark Redesign & Mobile Accessibility)
class _CommunitySkeletonWidget extends StatefulWidget {
  const _CommunitySkeletonWidget();

  @override
  State<_CommunitySkeletonWidget> createState() => _CommunitySkeletonWidgetState();
}

class _CommunitySkeletonWidgetState extends State<_CommunitySkeletonWidget>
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

  Widget _buildBox({required double width, required double height, double borderRadius = 8, Color? color}) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        final baseColor = color ?? const Color(0xFFE2E8F0);
        return Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: baseColor.withValues(alpha: _animation.value),
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Search & Filter Section Skeleton (Thẻ trắng sạch)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5E3ED)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x06000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildBox(width: double.infinity, height: 48, borderRadius: 14),
              const SizedBox(height: 14),
              Row(
                children: [
                  _buildBox(width: 70, height: 38, borderRadius: 12),
                  const SizedBox(width: 8),
                  _buildBox(width: 80, height: 38, borderRadius: 12),
                  const SizedBox(width: 8),
                  _buildBox(width: 80, height: 38, borderRadius: 12),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // 2. Personal Daily XP Card Skeleton (Thẻ trắng sạch đồng nhất với Trang chủ)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5E3ED)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x06000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _buildBox(width: 36, height: 36, borderRadius: 18, color: const Color(0xFFCBD5E1)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildBox(width: double.infinity, height: 16, borderRadius: 6),
                  ),
                  const SizedBox(width: 12),
                  _buildBox(width: 60, height: 18, borderRadius: 6),
                ],
              ),
              const SizedBox(height: 12),
              _buildBox(width: double.infinity, height: 8, borderRadius: 4),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // 3. Joined Communities Card Skeleton (Thẻ trắng sạch)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5E3ED)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x06000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _buildBox(width: 32, height: 32, borderRadius: 16, color: const Color(0xFFCBD5E1)),
                  const SizedBox(width: 10),
                  _buildBox(width: 180, height: 16, borderRadius: 6),
                ],
              ),
              const SizedBox(height: 12),
              _buildBox(width: double.infinity, height: 90, borderRadius: 14),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // 4. Top 10 Leaderboard Skeleton (Thẻ trắng sạch đồng nhất)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5E3ED)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x06000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _buildBox(width: 34, height: 34, borderRadius: 17, color: const Color(0xFFCBD5E1)),
                  const SizedBox(width: 10),
                  _buildBox(width: 190, height: 16, borderRadius: 6),
                ],
              ),
              const SizedBox(height: 14),
              ...List.generate(3, (idx) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      _buildBox(width: 46, height: 32, borderRadius: 8),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildBox(width: double.infinity, height: 16, borderRadius: 6),
                      ),
                      const SizedBox(width: 10),
                      _buildBox(width: 60, height: 14, borderRadius: 4),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }
}
