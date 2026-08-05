import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../accessibility/app_context_collector.dart';
import '../../../accessibility/system_settings_manager.dart';
import '../../../core/services/community_service.dart';
import '../../../core/utils/app_formatter.dart';
import '../channel/channel_detail_screen.dart';

/// Tab Cộng Đồng — Tìm kiếm, xem danh sách và gia nhập các Cộng đồng thi đua ALS
/// Redesigned với Hallmark Accessibility & section Cộng Đồng Đã Tham Gia.
class CommunityTab extends StatefulWidget {
  const CommunityTab({super.key});

  @override
  State<CommunityTab> createState() => _CommunityTabState();
}

class _CommunityTabState extends State<CommunityTab> {
  static const Color _yellowPrimary = Color(0xFFFACC15);
  static const Color _amberDark = Color(0xFFD97706);
  static const Color _tealAccent = Color(0xFF00897B);
  static const Color _textDark = Color(0xFF111827);

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  List<CommunityInfo> _communities = [];
  List<JoinedCommunityDetail> _joinedCommunities = [];
  Set<String> _joinedCommunityIds = {};
  bool _isLoading = true;
  String _selectedTier = 'Tất cả';
  String _searchQuery = '';
  String? _actionLoadingCommunityId;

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
    AppContextCollector.instance.setCurrentScreen('community_tab');
    _searchController.addListener(_onSearchChanged);
    _loadData();
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() {
      _searchQuery = _searchController.text;
    });
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final results = await Future.wait([
        CommunityService.instance.getAllCommunities(
          searchQuery: _searchQuery,
          tierFilter: _selectedTier,
        ),
        CommunityService.instance.getJoinedCommunitiesWithStatus(),
        CommunityService.instance.getUserJoinedCommunityIds(),
      ]);

      if (!mounted) return;

      final communities = results[0] as List<CommunityInfo>;
      final joined = results[1] as List<JoinedCommunityDetail>;
      final joinedIds = results[2] as Set<String>;

      setState(() {
        _communities = communities;
        _joinedCommunities = joined;
        _joinedCommunityIds = joinedIds;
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
    } catch (e) {
      debugPrint('[CommunityTab] Load data error: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleJoinLeave(CommunityInfo comm) async {
    final isJoined = _joinedCommunityIds.contains(comm.id);
    setState(() => _actionLoadingCommunityId = comm.id);

    if (isJoined) {
      final res = await CommunityService.instance.leaveCommunity(comm.id);
      if (!mounted) return;
      setState(() => _actionLoadingCommunityId = null);

      if (res['success'] == true) {
        HapticFeedback.mediumImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res['message']?.toString() ?? 'Đã rời khỏi Cộng đồng.'),
            backgroundColor: Colors.grey.shade800,
            behavior: SnackBarBehavior.floating,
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
            content: Text(res['message']?.toString() ?? '🎉 Gia nhập Cộng đồng thành công!'),
            backgroundColor: _tealAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
        SemanticsService.announce('🎉 Gia nhập Cộng đồng ${comm.name} thành công!', TextDirection.ltr);
        _loadData();
      } else {
        HapticFeedback.vibrate();
        final errorMsg = res['error']?.toString() ?? 'Không thể gia nhập.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMsg),
            backgroundColor: const Color(0xFFDC2626),
            behavior: SnackBarBehavior.floating,
          ),
        );
        SemanticsService.announce(errorMsg, TextDirection.ltr);
      }
    }
  }

  void _openCommunityDetail(CommunityInfo comm) {
    if (comm.isFrozen) {
      HapticFeedback.vibrate();
      final announcement = 'Cộng đồng ${comm.name} hiện đang bị tạm vô hiệu hóa hoặc bị khóa. Lý do: ${comm.freezeReason ?? "Vi phạm quy chế thi đua"}. Bạn không thể truy cập vào Cộng đồng này.';
      SemanticsService.announce(announcement, TextDirection.ltr);
      SystemSettingsManager.instance.speak(announcement);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('🔒 Cộng đồng "${comm.name}" đang bị khóa. ${comm.freezeReason != null ? "Lý do: ${comm.freezeReason}" : ""}'),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    HapticFeedback.lightImpact();
    SemanticsService.announce('Mở kênh tác giả của Cộng đồng ${comm.name}', TextDirection.ltr);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CreatorChannelDetailScreen(
          creatorId: comm.creatorId,
          creatorName: comm.name,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F1FA),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: AppBar(
          backgroundColor: _yellowPrimary,
          elevation: 0,
          centerTitle: true,
          automaticallyImplyLeading: false,
          title: Semantics(
            header: true,
            label: 'Cộng đồng thi đua ALS',
            child: Text(
              'Cộng đồng ALS',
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
        child: Column(
          children: [
            // ─── Header Search Bar (Chuẩn Trợ năng Khiếm thị) ──────────────
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Semantics(
                label: 'Ô tìm kiếm Cộng đồng',
                hint: 'Nhập tên cộng đồng hoặc tác giả để tìm kiếm',
                child: TextField(
                  controller: _searchController,
                  focusNode: _searchFocusNode,
                  style: GoogleFonts.lexend(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: _textDark,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Tìm kiếm Cộng đồng, Tác giả...',
                    hintStyle: GoogleFonts.lexend(
                      fontSize: 14,
                      color: Colors.grey.shade600,
                    ),
                    prefixIcon: const Icon(Icons.search_rounded, color: _amberDark, size: 26),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.cancel_rounded, color: Colors.grey, size: 22),
                            tooltip: 'Xóa từ khóa tìm kiếm',
                            onPressed: () {
                              _searchController.clear();
                              _searchFocusNode.unfocus();
                              SemanticsService.announce('Đã xóa từ khóa tìm kiếm.', TextDirection.ltr);
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFF9FAFB),
                    contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: _amberDark, width: 2.0),
                    ),
                  ),
                ),
              ),
            ),

            // ─── Tier Filter Chips (Hỗ trợ nút lớn 48dp) ──────────────────
            Container(
              color: Colors.white,
              height: 52,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                itemCount: _tierFilters.length,
                itemBuilder: (context, index) {
                  final tier = _tierFilters[index];
                  final isSelected = _selectedTier == tier;

                  final tierIcons = <String, String>{
                    'Diamond': '💎 ',
                    'Platinum': '⚪ ',
                    'Gold': '🪙 ',
                    'Silver': '🥈 ',
                    'Bronze': '🥉 ',
                  };
                  final prefix = tierIcons[tier] ?? '';

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Semantics(
                      button: true,
                      selected: isSelected,
                      label: 'Lọc theo Hạng $tier',
                      child: FilterChip(
                        label: Text(
                          '$prefix$tier',
                          style: GoogleFonts.lexend(
                            fontSize: 13.5,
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
                        backgroundColor: const Color(0xFFF3F4F6),
                        checkmarkColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(
                            color: isSelected ? _amberDark : Colors.transparent,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            const Divider(height: 1, color: Color(0xFFE5E7EB)),

            // ─── Content Body ─────────────────────────────────────────────
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: _yellowPrimary),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadData,
                      color: _yellowPrimary,
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // ─── Phần 1: Cộng Đồng Đã Tham Gia ─────────────
                            _buildJoinedCommunitiesSection(),

                            const SizedBox(height: 20),

                            // ─── Phần 2: Bảng Xếp Hạng Top 10 Cộng Đồng ────
                            _buildTop10LeaderboardSection(),

                            const SizedBox(height: 20),

                            // ─── Phần 3: Khám Phá Tất Cả Cộng Đồng ───────────
                            Row(
                              children: [
                                const Icon(Icons.explore_rounded, color: _amberDark, size: 22),
                                const SizedBox(width: 8),
                                Text(
                                  'KHÁM PHÁ CỘNG ĐỒNG THI ĐUA',
                                  style: GoogleFonts.lexend(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: _textDark,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),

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
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// Phần Bảng Xếp Hạng Top 10 Cộng Đồng Thi Đua
  Widget _buildTop10LeaderboardSection() {
    final top10 = _communities.take(10).toList();
    if (top10.isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.4), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 10,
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
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.emoji_events_rounded, color: Color(0xFFFBBF24), size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BẢNG XẾP HẠNG TOP 10 CỘNG ĐỒNG',
                      style: GoogleFonts.lexend(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 0.5,
                      ),
                    ),
                    Text(
                      'Thứ hạng các Cộng đồng đua Top toàn mạng lưới ALS',
                      style: GoogleFonts.lexend(
                        fontSize: 11,
                        color: Colors.grey.shade400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          Column(
            children: List.generate(top10.length, (idx) {
              final comm = top10[idx];
              final rank = idx + 1;
              final rankBadge = rank == 1
                  ? '🥇 #1'
                  : rank == 2
                      ? '🥈 #2'
                      : rank == 3
                          ? '🥉 #3'
                          : '#$rank';

              final rankColor = rank == 1
                  ? const Color(0xFFFBBF24)
                  : rank == 2
                      ? const Color(0xFFE2E8F0)
                      : rank == 3
                          ? const Color(0xFFF97316)
                          : Colors.grey.shade400;

              final semanticsText =
                  'Hạng $rank: Cộng đồng ${comm.name}. Hạng Rank ${comm.tier}. Có ${comm.memberCount} hội viên. Tổng ${formatNumber(comm.seasonPoints)} XP. ${comm.isFrozen ? "Đã bị khóa." : "Đang hoạt động."}';

              return Semantics(
                container: true,
                label: semanticsText,
                hint: comm.isFrozen
                    ? 'Cộng đồng này đang bị khóa, không thể truy cập'
                    : 'Chạm hai lần để xem Kênh tác giả',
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
                        // Rank Badge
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
                            rankBadge,
                            style: GoogleFonts.lexend(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: rankColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),

                        // Community Name & Info
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      comm.name,
                                      style: GoogleFonts.lexend(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (comm.isFrozen)
                                    Container(
                                      margin: const EdgeInsets.only(left: 4),
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFDC2626),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        '🔒 KHÓA',
                                        style: GoogleFonts.lexend(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${comm.memberCount} hội viên • 🥇 ${comm.tier}',
                                style: GoogleFonts.lexend(
                                  fontSize: 11,
                                  color: Colors.grey.shade400,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Total XP
                        Text(
                          '${formatNumber(comm.seasonPoints)} XP',
                          style: GoogleFonts.lexend(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            color: const Color(0xFFFBBF24),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  /// Phần hiển thị các Cộng đồng Độc giả ĐÃ GIA NHẬP (kèm Tiến độ 15k XP hằng ngày)
  Widget _buildJoinedCommunitiesSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _tealAccent.withValues(alpha: 0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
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
                  style: GoogleFonts.lexend(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: _textDark,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (_joinedCommunities.isEmpty)
            Semantics(
              label: 'Bạn chưa gia nhập Cộng đồng nào. Hãy bấm Gia nhập danh sách bên dưới.',
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: _amberDark, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Bạn chưa gia nhập Cộng đồng nào. Hãy khám phá và gia nhập bên dưới để tích điểm thi đua nhé!',
                        style: GoogleFonts.lexend(
                          fontSize: 12.5,
                          color: Colors.grey.shade700,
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
              children: _joinedCommunities.map((item) {
                final comm = item.community;
                final status = item.memberStatus;
                final todayXp = status.todayXpContributed;
                final isLimitReached = todayXp >= 15000;
                final xpProgress = (todayXp / 15000.0).clamp(0.0, 1.0);

                final semanticsText = comm.isFrozen
                    ? 'Cộng đồng ${comm.name}. ĐÃ BỊ TẠM VÔ HIỆU HÓA HOẶC BỊ KHÓA. Lý do: ${comm.freezeReason ?? "Vi phạm quy chế"}. Không thể truy cập vào Kênh này.'
                    : 'Cộng đồng ${comm.name}, Đã gia nhập. Tiến độ cày XP hôm nay $todayXp trên 15000 XP tối đa.';

                return Semantics(
                  container: true,
                  label: semanticsText,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: comm.isFrozen ? const Color(0xFF1E0B13) : const Color(0xFF0C0A1C),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: comm.isFrozen ? const Color(0xFFDC2626) : _yellowPrimary.withValues(alpha: 0.3),
                        width: comm.isFrozen ? 2.0 : 1.0,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(comm.isFrozen ? '🔒' : '🏆', style: const TextStyle(fontSize: 20)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          comm.name,
                                          style: GoogleFonts.lexend(
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (comm.isFrozen)
                                        Container(
                                          margin: const EdgeInsets.only(left: 6),
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFDC2626),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            'ĐÃ KHÓA',
                                            style: GoogleFonts.lexend(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w900,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  if (comm.isFrozen && comm.freezeReason != null)
                                    Text(
                                      'Lý do: ${comm.freezeReason}',
                                      style: GoogleFonts.lexend(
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
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: _yellowPrimary, width: 1),
                              ),
                              child: Text(
                                '🥇 ${comm.tier}',
                                style: GoogleFonts.lexend(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: _yellowPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 10),
                        // Tiến độ XP Ngày
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '⚡ Hôm nay:',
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
                                color: isLimitReached ? const Color(0xFF4ADE80) : Colors.white,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: xpProgress,
                            minHeight: 6,
                            backgroundColor: Colors.white12,
                            color: isLimitReached ? const Color(0xFF4ADE80) : _yellowPrimary,
                          ),
                        ),

                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            SizedBox(
                              height: 40,
                              child: TextButton.icon(
                                onPressed: () => _handleJoinLeave(comm),
                                icon: const Icon(Icons.logout_rounded, size: 16, color: Colors.grey),
                                label: Text(
                                  'Rời khỏi',
                                  style: GoogleFonts.lexend(
                                    fontSize: 12,
                                    color: Colors.grey.shade400,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              height: 40,
                              child: ElevatedButton.icon(
                                onPressed: () => _openCommunityDetail(comm),
                                icon: const Icon(Icons.arrow_forward_rounded, size: 16, color: Colors.black),
                                label: Text(
                                  'Vào Kênh',
                                  style: GoogleFonts.lexend(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _yellowPrimary,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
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
              style: GoogleFonts.lexend(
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
                color: Colors.grey.shade600,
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
        ? 'Cộng đồng thứ ${index + 1}: ${comm.name}. ĐÃ BỊ TẠM VÔ HIỆU HÓA HOẶC BỊ KHÓA. Lý do: ${comm.freezeReason ?? "Vi phạm quy chế"}. Không thể truy cập vào Cộng đồng này.'
        : 'Cộng đồng thứ ${index + 1}: ${comm.name}. Hạng ${comm.tier}. Có ${comm.memberCount} hội viên. Tổng điểm ${formatNumber(comm.seasonPoints)} XP. ${isJoined ? "Đã gia nhập." : "Chưa gia nhập."}';

    return Semantics(
      container: true,
      label: semanticsText,
      hint: comm.isFrozen
          ? 'Cộng đồng này đang bị khóa, không thể truy cập'
          : (isJoined ? 'Chạm hai lần để xem chi tiết Kênh' : 'Chạm hai lần để xem chi tiết hoặc bấm nút Gia nhập bên dưới'),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: comm.isFrozen ? const Color(0xFF1E0B13) : const Color(0xFF0C0A1C),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: comm.isFrozen
                ? const Color(0xFFDC2626)
                : (isJoined ? _tealAccent : _yellowPrimary.withValues(alpha: 0.3)),
            width: comm.isFrozen ? 2.0 : 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: InkWell(
          onTap: () => _openCommunityDetail(comm),
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Card
                Row(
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
                        child: Text(comm.isFrozen ? '🔒' : '🏆', style: const TextStyle(fontSize: 24)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  comm.name,
                                  style: GoogleFonts.lexend(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (comm.isFrozen)
                                Container(
                                  margin: const EdgeInsets.only(left: 6),
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFDC2626),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '🔒 ĐÃ KHÓA',
                                    style: GoogleFonts.lexend(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          if (comm.isFrozen && comm.freezeReason != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                'Lý do khóa: ${comm.freezeReason}',
                                style: GoogleFonts.lexend(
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

                    // Badge Hạng Tier
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: tierColor.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: tierColor, width: 1),
                      ),
                      child: Text(
                        '🥇 ${comm.tier}',
                        style: GoogleFonts.lexend(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: tierColor,
                        ),
                      ),
                    ),
                  ],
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

                // Footer: Tổng điểm Mùa giải & Nút Gia nhập nút lớn 52dp
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'TỔNG ĐIỂM MÙA GIẢI',
                          style: GoogleFonts.lexend(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade400,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${formatNumber(comm.seasonPoints)} XP',
                          style: GoogleFonts.lexend(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: _yellowPrimary,
                          ),
                        ),
                      ],
                    ),

                    // Action Button (Chuẩn Trợ năng 52dp)
                    isLoadingAction
                        ? const SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(color: _yellowPrimary, strokeWidth: 2.5),
                          )
                        : SizedBox(
                            height: 48,
                            child: isJoined
                                ? OutlinedButton.icon(
                                    onPressed: () => _handleJoinLeave(comm),
                                    icon: const Icon(Icons.check_circle_rounded, size: 18, color: Color(0xFF4ADE80)),
                                    label: Text(
                                      'Đã gia nhập',
                                      style: GoogleFonts.lexend(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.bold,
                                        color: const Color(0xFF4ADE80),
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(color: Color(0xFF4ADE80), width: 1.5),
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                  )
                                : ElevatedButton.icon(
                                    onPressed: () => _handleJoinLeave(comm),
                                    icon: const Icon(Icons.group_add_rounded, size: 18, color: Colors.black),
                                    label: Text(
                                      'Gia nhập',
                                      style: GoogleFonts.lexend(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black,
                                      ),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: _yellowPrimary,
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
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
