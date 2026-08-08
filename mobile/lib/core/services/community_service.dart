import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'supabase_service.dart';

/// Model thông tin trạng thái Hội viên trong Cộng đồng
class CommunityMemberStatus {
  CommunityMemberStatus({
    required this.isMember,
    this.role,
    this.pointsContributed = 0,
    this.todayXpContributed = 0,
    this.streakCount = 0,
    this.joinedAt,
  });

  final bool isMember;
  final String? role; // 'owner' | 'admin' | 'member'
  final int pointsContributed;
  final int todayXpContributed;
  final int streakCount;
  final DateTime? joinedAt;
}

/// Model chi tiết Cộng đồng đã gia nhập kèm tiến độ XP
class JoinedCommunityDetail {
  JoinedCommunityDetail({
    required this.community,
    required this.memberStatus,
  });

  final CommunityInfo community;
  final CommunityMemberStatus memberStatus;
}

/// Model Bảng Xếp Hạng Hội Viên trong Cộng đồng
class CommunityTopMember {
  CommunityTopMember({
    required this.userId,
    required this.fullName,
    this.avatarUrl,
    required this.pointsContributed,
    required this.streakCount,
  });

  final String userId;
  final String fullName;
  final String? avatarUrl;
  final int pointsContributed;
  final int streakCount;
}

/// Model Thông Tin Cộng Đồng
class CommunityInfo {
  CommunityInfo({
    required this.id,
    required this.creatorId,
    required this.name,
    this.description,
    this.logoUrl,
    this.bannerUrl,
    required this.totalPoints,
    required this.seasonPoints,
    required this.tier,
    required this.level,
    required this.memberCount,
    this.isFrozen = false,
    this.freezeReason,
  });

  final String id;
  final String creatorId;
  final String name;
  final String? description;
  final String? logoUrl;
  final String? bannerUrl;
  final int totalPoints;
  final int seasonPoints;
  final String tier;
  final int level;
  final int memberCount;
  final bool isFrozen;
  final String? freezeReason;
}

/// Result kết quả tích lũy XP khi nghe bài học
class AudioXpRecordResult {
  AudioXpRecordResult({
    required this.success,
    required this.xpEarned,
    required this.todayTotalXp,
    required this.isDailyLimitReached,
    this.message,
    this.communityName,
  });

  final bool success;
  final int xpEarned;
  final int todayTotalXp;
  final bool isDailyLimitReached;
  final String? message;
  final String? communityName;
}

/// Service quản lý toàn bộ logic Gia Nhập Cộng Đồng, Tích Lũy XP Bài Học,
/// và Giới Hạn 15,000 XP/Ngày theo đúng quy chế thi đua ALS.
class CommunityService {
  CommunityService._();
  static final CommunityService instance = CommunityService._();

  static const int maxDailyXpLimit = 15000; // Tối đa 15,000 XP / ngày / Cộng đồng

  /// Lấy thông tin Cộng đồng của Tác giả (Creator)
  Future<CommunityInfo?> getCommunityByCreator(String creatorId) async {
    try {
      final res = await SupabaseService.client
          .from('communities')
          .select('*, community_members(count)')
          .eq('creator_id', creatorId)
          .maybeSingle();

      if (res == null) return null;

      final memberCount = (res['community_members'] as List?)?.isNotEmpty == true
          ? (res['community_members'][0]['count'] as int? ?? 0)
          : 0;

      return CommunityInfo(
        id: res['id'].toString(),
        creatorId: res['creator_id'].toString(),
        name: res['name']?.toString() ?? 'Cộng đồng',
        description: res['description']?.toString(),
        logoUrl: res['logo_url']?.toString(),
        bannerUrl: res['banner_url']?.toString(),
        totalPoints: res['total_points'] as int? ?? 0,
        seasonPoints: res['season_points'] as int? ?? 0,
        tier: res['tier']?.toString() ?? 'Bronze',
        level: res['level'] as int? ?? 1,
        memberCount: memberCount,
        isFrozen: res['is_frozen'] == true,
        freezeReason: res['freeze_reason']?.toString(),
      );
    } catch (e) {
      debugPrint('[CommunityService] Error getting community: $e');
      return null;
    }
  }

  /// Lấy danh sách tất cả các Cộng đồng thi đua (hỗ trợ tìm kiếm & lọc theo Hạng)
  Future<List<CommunityInfo>> getAllCommunities({
    String? searchQuery,
    String? tierFilter,
  }) async {
    try {
      var query = SupabaseService.client
          .from('communities')
          .select('*, community_members(count), profiles!communities_creator_id_fkey(full_name, avatar_url)');

      if (tierFilter != null && tierFilter.isNotEmpty && tierFilter != 'Tất cả') {
        query = query.eq('tier', tierFilter);
      }

      final res = await query.order('season_points', ascending: false);
      final list = <CommunityInfo>[];

      for (final item in (res as List)) {
        final name = item['name']?.toString() ?? 'Cộng đồng';
        final desc = item['description']?.toString() ?? '';
        final profile = item['profiles'] as Map<String, dynamic>?;
        final creatorName = profile?['full_name']?.toString() ?? '';

        if (searchQuery != null && searchQuery.trim().isNotEmpty) {
          final q = searchQuery.trim().toLowerCase();
          final matchesName = name.toLowerCase().contains(q);
          final matchesDesc = desc.toLowerCase().contains(q);
          final matchesCreator = creatorName.toLowerCase().contains(q);
          if (!matchesName && !matchesDesc && !matchesCreator) {
            continue;
          }
        }

        final memberCount = (item['community_members'] as List?)?.isNotEmpty == true
            ? (item['community_members'][0]['count'] as int? ?? 0)
            : 0;

        list.add(CommunityInfo(
          id: item['id'].toString(),
          creatorId: item['creator_id'].toString(),
          name: name,
          description: desc.isNotEmpty ? desc : null,
          logoUrl: item['logo_url']?.toString(),
          bannerUrl: item['banner_url']?.toString(),
          totalPoints: item['total_points'] as int? ?? 0,
          seasonPoints: item['season_points'] as int? ?? 0,
          tier: item['tier']?.toString() ?? 'Bronze',
          level: item['level'] as int? ?? 1,
          memberCount: memberCount,
          isFrozen: item['is_frozen'] == true,
          freezeReason: item['freeze_reason']?.toString(),
        ));
      }
      return list;
    } catch (e) {
      debugPrint('[CommunityService] Error getting all communities: $e');
      return <CommunityInfo>[];
    }
  }

  /// Lấy danh sách ID các Cộng đồng mà người dùng hiện tại đã gia nhập
  Future<Set<String>> getUserJoinedCommunityIds() async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) return <String>{};

    try {
      final res = await SupabaseService.client
          .from('community_members')
          .select('community_id')
          .eq('user_id', userId);

      final set = <String>{};
      for (final item in (res as List)) {
        set.add(item['community_id'].toString());
      }
      return set;
    } catch (e) {
      debugPrint('[CommunityService] Error getting user joined communities: $e');
      return <String>{};
    }
  }

  /// Lấy danh sách thông tin chi tiết các Cộng đồng mà người dùng đã gia nhập (kèm tiến độ XP hằng ngày)
  Future<List<JoinedCommunityDetail>> getJoinedCommunitiesWithStatus() async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) return [];

    try {
      final membersRes = await SupabaseService.client
          .from('community_members')
          .select('*, communities(*, community_members(count))')
          .eq('user_id', userId);

      final list = <JoinedCommunityDetail>[];
      for (final item in (membersRes as List)) {
        final commMap = item['communities'] as Map<String, dynamic>?;
        if (commMap == null) continue;

        final memberCount = (commMap['community_members'] as List?)?.isNotEmpty == true
            ? (commMap['community_members'][0]['count'] as int? ?? 0)
            : 0;

        final comm = CommunityInfo(
          id: commMap['id'].toString(),
          creatorId: commMap['creator_id'].toString(),
          name: commMap['name']?.toString() ?? 'Cộng đồng',
          description: commMap['description']?.toString(),
          logoUrl: commMap['logo_url']?.toString(),
          bannerUrl: commMap['banner_url']?.toString(),
          totalPoints: commMap['total_points'] as int? ?? 0,
          seasonPoints: commMap['season_points'] as int? ?? 0,
          tier: commMap['tier']?.toString() ?? 'Bronze',
          level: commMap['level'] as int? ?? 1,
          memberCount: memberCount,
          isFrozen: commMap['is_frozen'] == true,
          freezeReason: commMap['freeze_reason']?.toString(),
        );

        int todayXp = item['today_xp_contributed'] as int? ?? 0;
        final lastResetStr = item['last_xp_reset_at']?.toString();

        if (lastResetStr != null) {
          final lastReset = DateTime.tryParse(lastResetStr)?.toUtc();
          final nowUtc = DateTime.now().toUtc();
          if (lastReset != null &&
              (lastReset.year != nowUtc.year ||
                  lastReset.month != nowUtc.month ||
                  lastReset.day != nowUtc.day)) {
            todayXp = 0;
          }
        }

        final status = CommunityMemberStatus(
          isMember: true,
          role: item['role']?.toString(),
          pointsContributed: item['points_contributed'] as int? ?? 0,
          todayXpContributed: todayXp,
          streakCount: item['streak_count'] as int? ?? 0,
          joinedAt: DateTime.tryParse(item['joined_at']?.toString() ?? ''),
        );

        list.add(JoinedCommunityDetail(community: comm, memberStatus: status));
      }
      return list;
    } catch (e) {
      debugPrint('[CommunityService] Error getting joined communities: $e');
      return [];
    }
  }

  /// Lấy trạng thái Hội viên của User hiện tại trong Cộng đồng
  Future<CommunityMemberStatus> getMemberStatus(String communityId) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) {
      return CommunityMemberStatus(isMember: false);
    }

    try {
      final res = await SupabaseService.client
          .from('community_members')
          .select('*')
          .eq('community_id', communityId)
          .eq('user_id', userId)
          .maybeSingle();

      if (res == null) {
        return CommunityMemberStatus(isMember: false);
      }

      int todayXp = res['today_xp_contributed'] as int? ?? 0;
      final lastResetStr = res['last_xp_reset_at']?.toString();

      // Tự động kiểm tra reset XP nếu đã sang ngày mới (UTC)
      if (lastResetStr != null) {
        final lastReset = DateTime.tryParse(lastResetStr)?.toUtc();
        final nowUtc = DateTime.now().toUtc();
        if (lastReset != null &&
            (lastReset.year != nowUtc.year ||
                lastReset.month != nowUtc.month ||
                lastReset.day != nowUtc.day)) {
          todayXp = 0; // Đã sang ngày mới
        }
      }

      return CommunityMemberStatus(
        isMember: true,
        role: res['role']?.toString(),
        pointsContributed: res['points_contributed'] as int? ?? 0,
        todayXpContributed: todayXp,
        streakCount: res['streak_count'] as int? ?? 0,
        joinedAt: DateTime.tryParse(res['joined_at']?.toString() ?? ''),
      );
    } catch (e) {
      debugPrint('[CommunityService] Error getting member status: $e');
      return CommunityMemberStatus(isMember: false);
    }
  }

  /// Kiểm tra xem bài học Audio này người dùng đã nhận XP trước đây chưa
  Future<bool> isLessonXpAlreadyClaimed(String lessonId) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) return false;

    try {
      final res = await SupabaseService.client
          .from('listening_history')
          .select('completed')
          .eq('user_id', userId)
          .eq('lesson_id', lessonId)
          .eq('completed', true)
          .maybeSingle();
      return res != null;
    } catch (e) {
      debugPrint('[CommunityService] Error checking claimed XP: $e');
      return false;
    }
  }

  /// Gia nhập Cộng đồng (Chủ Kênh bị chặn không được gia nhập Kênh khác)
  Future<Map<String, dynamic>> joinCommunity(String communityId) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) {
      return {'success': false, 'error': 'Vui lòng đăng nhập để gia nhập Cộng đồng.'};
    }

    try {
      // 0. Kiểm tra xem Cộng đồng có đang bị khóa / tạm vô hiệu hóa không
      final targetCommData = await SupabaseService.client
          .from('communities')
          .select('is_frozen, freeze_reason, name')
          .eq('id', communityId)
          .maybeSingle();

      if (targetCommData != null && targetCommData['is_frozen'] == true) {
        final reason = targetCommData['freeze_reason']?.toString() ?? 'Vi phạm quy chế thi đua';
        return {
          'success': false,
          'error': '🔒 Cộng đồng "${targetCommData['name']}" hiện đang bị tạm vô hiệu hóa (khóa). Lý do: $reason',
        };
      }

      // 1. Kiểm tra xem người dùng có phải là Chủ Kênh sở hữu 1 Cộng đồng nào không
      final ownComm = await SupabaseService.client
          .from('communities')
          .select('id, name')
          .eq('creator_id', userId)
          .maybeSingle();

      if (ownComm != null) {
        if (ownComm['id'].toString() == communityId) {
          return {'success': true, 'message': 'Bạn là Chủ Kênh của Cộng đồng này!'};
        }
        return {
          'success': false,
          'error': '🚫 Bạn là Chủ Kênh! Chủ Kênh không được phép gia nhập Cộng đồng của Kênh khác nhằm đảm bảo thi đua công bằng.',
        };
      }

      // 2. Kiểm tra vai trò profile
      final profile = await SupabaseService.client
          .from('profiles')
          .select('role')
          .eq('id', userId)
          .maybeSingle();

      if (profile != null &&
          (profile['role'] == 'creator' || profile['role'] == 'content_creator')) {
        final targetComm = await SupabaseService.client
            .from('communities')
            .select('creator_id')
            .eq('id', communityId)
            .maybeSingle();

        if (targetComm != null && targetComm['creator_id'].toString() != userId) {
          return {
            'success': false,
            'error': '🚫 Bạn là Chủ Kênh! Chủ Kênh không được phép gia nhập Cộng đồng của Kênh khác nhằm đảm bảo thi đua công bằng.',
          };
        }
      }

      // 3. Thực hiện Upsert tham gia
      await SupabaseService.client.from('community_members').upsert({
        'community_id': communityId,
        'user_id': userId,
        'role': 'member',
      });

      return {'success': true, 'message': '🎉 Gia nhập Cộng đồng thành công!'};
    } catch (e) {
      debugPrint('[CommunityService] Join error: $e');
      return {'success': false, 'error': 'Không thể gia nhập Cộng đồng: $e'};
    }
  }

  /// Rời khỏi Cộng đồng
  Future<Map<String, dynamic>> leaveCommunity(String communityId) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) {
      return {'success': false, 'error': 'Chưa đăng nhập.'};
    }

    try {
      await SupabaseService.client
          .from('community_members')
          .delete()
          .eq('community_id', communityId)
          .eq('user_id', userId);

      return {'success': true, 'message': 'Đã rời khỏi Cộng đồng.'};
    } catch (e) {
      debugPrint('[CommunityService] Leave error: $e');
      return {'success': false, 'error': 'Lỗi khi rời khỏi Cộng đồng: $e'};
    }
  }

  /// Lấy Top 3 Hội Viên Đóng Góp XP Nhiều Nhất Trong Cộng Đồng
  Future<List<CommunityTopMember>> getTopMembers(String communityId) async {
    try {
      final res = await SupabaseService.client
          .from('community_members')
          .select('user_id, points_contributed, streak_count, profiles!community_members_user_id_fkey(full_name, avatar_url)')
          .eq('community_id', communityId)
          .order('points_contributed', ascending: false)
          .limit(3);

      final list = <CommunityTopMember>[];
      for (final item in (res as List)) {
        final profile = item['profiles'] as Map<String, dynamic>?;
        list.add(CommunityTopMember(
          userId: item['user_id'].toString(),
          fullName: profile?['full_name']?.toString() ?? 'Hội viên',
          avatarUrl: profile?['avatar_url']?.toString(),
          pointsContributed: item['points_contributed'] as int? ?? 0,
          streakCount: item['streak_count'] as int? ?? 0,
        ));
      }
      return list;
    } catch (e) {
      debugPrint('[CommunityService] Error getting top members: $e');
      return <CommunityTopMember>[];
    }
  }

  /// Kiểm tra xem bài học Audio có thuộc Lộ trình / Nhiệm vụ của Cộng đồng hay không.
  /// Quy tắc: Chỉ khi bài học nằm trong `community_missions` của Cộng đồng đó thì mới được xem là bài học của Cộng đồng.
  Future<bool> isLessonPartOfCommunity({
    required String lessonId,
    required String communityId,
  }) async {
    try {
      final res = await SupabaseService.client
          .from('community_missions')
          .select('id, community_id, roadmap_id')
          .eq('lesson_id', lessonId);

      if (res.isEmpty) {
        return false;
      }

      for (final m in res) {
        final cId = m['community_id']?.toString();
        if (cId == communityId) {
          return true;
        }
        final rId = m['roadmap_id']?.toString();
        if (rId != null && rId.isNotEmpty) {
          final roadmapCheck = await SupabaseService.client
              .from('community_roadmaps')
              .select('id')
              .eq('id', rId)
              .eq('community_id', communityId)
              .maybeSingle();
          if (roadmapCheck != null) {
            return true;
          }
        }
      }
      return false;
    } catch (e) {
      debugPrint('[CommunityService] Error checking lesson in community: $e');
      return false;
    }
  }

  /// Ghi nhận điểm XP khi hoàn thành bài học Audio
  /// Công thức: XP = Math.round(durationSeconds * 1.9)
  /// Giới hạn: Tối đa 15,000 XP / ngày / người dùng / Cộng đồng
  /// Quy tắc: 1 bài audio chỉ được nhận điểm XP 1 LẦN DUY NHẤT.
  Future<AudioXpRecordResult> recordAudioLessonXp({
    required String lessonId,
    required String creatorId,
    required int durationSeconds,
  }) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null || durationSeconds <= 0) {
      return AudioXpRecordResult(
        success: false,
        xpEarned: 0,
        todayTotalXp: 0,
        isDailyLimitReached: false,
      );
    }

    try {
      // 1. Kiểm tra xem bài học này người dùng đã hoàn thành và nhận XP từ trước chưa
      final existingHistory = await SupabaseService.client
          .from('listening_history')
          .select('completed')
          .eq('user_id', userId)
          .eq('lesson_id', lessonId)
          .eq('completed', true)
          .maybeSingle();

      // 2. Lấy thông tin Cộng đồng của Tác giả bài học này
      final community = await getCommunityByCreator(creatorId);
      if (community == null) {
        return AudioXpRecordResult(
          success: false,
          xpEarned: 0,
          todayTotalXp: 0,
          isDailyLimitReached: false,
        );
      }

      // 3. Kiểm tra xem người dùng có phải là Hội viên của Cộng đồng này không
      final memberStatus = await getMemberStatus(community.id);
      if (!memberStatus.isMember) {
        return AudioXpRecordResult(
          success: false,
          xpEarned: 0,
          todayTotalXp: 0,
          isDailyLimitReached: false,
          message: 'Gia nhập Cộng đồng ${community.name} để tích điểm XP!',
          communityName: community.name,
        );
      }

      // 4. KIỂM TRA BÀI HỌC CÓ THUỘC LỘ TRÌNH / CỘNG ĐỒNG NÀY KHÔNG
      // Theo cơ chế: Chỉ cộng EXP khi xem audio thuộc cộng đồng đó (tức là xem audio có trong lộ trình của cộng đồng mới được cộng EXP đóng góp).
      // Nếu là audio bình thường của chủ kênh (không nằm trong lộ trình/nhiệm vụ cộng đồng) thì tuyệt đối KHÔNG cộng EXP.
      final isPartOfCommunity = await isLessonPartOfCommunity(
        lessonId: lessonId,
        communityId: community.id,
      );

      if (!isPartOfCommunity) {
        return AudioXpRecordResult(
          success: false,
          xpEarned: 0,
          todayTotalXp: memberStatus.todayXpContributed,
          isDailyLimitReached: false,
        );
      }

      if (existingHistory != null) {
        return AudioXpRecordResult(
          success: true,
          xpEarned: 0,
          todayTotalXp: memberStatus.todayXpContributed,
          isDailyLimitReached: false,
          message: 'ℹ️ Bài học này bạn đã hoàn thành và nhận XP trước đây.',
          communityName: community.name,
        );
      }

      // 3. Tính điểm XP tiêu chuẩn: Math.round(durationSeconds * 1.9)
      final rawXpEarned = (durationSeconds * 1.9).round();
      if (rawXpEarned <= 0) {
        return AudioXpRecordResult(
          success: false,
          xpEarned: 0,
          todayTotalXp: memberStatus.todayXpContributed,
          isDailyLimitReached: memberStatus.todayXpContributed >= maxDailyXpLimit,
        );
      }

      // 4. Kiểm tra giới hạn 15,000 XP / ngày
      final currentTodayXp = memberStatus.todayXpContributed;

      if (currentTodayXp >= maxDailyXpLimit) {
        return AudioXpRecordResult(
          success: true,
          xpEarned: 0,
          todayTotalXp: currentTodayXp,
          isDailyLimitReached: true,
          message: '⚡ Bạn đã đạt giới hạn tối đa 15,000 XP hôm nay cho ${community.name}!',
          communityName: community.name,
        );
      }

      // Tối đa XP có thể nhận thêm hôm nay
      final allowedAddXp = math.min(rawXpEarned, maxDailyXpLimit - currentTodayXp);
      final newTodayXp = currentTodayXp + allowedAddXp;
      final newTotalMemberXp = memberStatus.pointsContributed + allowedAddXp;

      // 5. Cập nhật vào CSDL bảng community_members
      final nowIso = DateTime.now().toUtc().toIso8601String();
      await SupabaseService.client
          .from('community_members')
          .update({
            'points_contributed': newTotalMemberXp,
            'today_xp_contributed': newTodayXp,
            'last_xp_reset_at': nowIso,
          })
          .eq('community_id', community.id)
          .eq('user_id', userId);

      // 6. Cập nhật dồn điểm vào Tổng Điểm Thi Đua của Cộng đồng (`communities.total_points` & `season_points`)
      final newCommTotalPoints = community.totalPoints + allowedAddXp;
      final newCommSeasonPoints = community.seasonPoints + allowedAddXp;

      await SupabaseService.client
          .from('communities')
          .update({
            'total_points': newCommTotalPoints,
            'season_points': newCommSeasonPoints,
            'updated_at': nowIso,
          })
          .eq('id', community.id);

      final isLimitReachedNow = newTodayXp >= maxDailyXpLimit;
      final msg = isLimitReachedNow
          ? '🎉 +$allowedAddXp XP! Đã đạt giới hạn 15,000 XP hôm nay!'
          : '🎉 +$allowedAddXp XP đóng góp cho ${community.name}!';

      return AudioXpRecordResult(
        success: true,
        xpEarned: allowedAddXp,
        todayTotalXp: newTodayXp,
        isDailyLimitReached: isLimitReachedNow,
        message: msg,
        communityName: community.name,
      );
    } catch (e) {
      debugPrint('[CommunityService] Record Audio XP error: $e');
      return AudioXpRecordResult(
        success: false,
        xpEarned: 0,
        todayTotalXp: 0,
        isDailyLimitReached: false,
      );
    }
  }

  /// Lấy danh sách Lộ trình & Nhiệm vụ Chặng do Chủ Cộng đồng giao (Hỗ trợ Thứ tự bắt buộc & Lộ trình phụ thuộc)
  Future<List<CommunityRoadmap>> getCommunityRoadmapsWithMissions(String communityId) async {
    try {
      final userId = SupabaseService.currentUserId;
      final completedLessonIds = <String>{};

      if (userId != null) {
        final historyRes = await SupabaseService.client
            .from('listening_history')
            .select('lesson_id')
            .eq('user_id', userId)
            .eq('completed', true);

        for (final item in (historyRes as List)) {
          final id = item['lesson_id']?.toString();
          if (id != null && id.isNotEmpty) {
            completedLessonIds.add(id);
          }
        }
      }

      final roadmapsRes = await SupabaseService.client
          .from('community_roadmaps')
          .select('*, community_missions(*, lessons(id, title, duration_seconds))')
          .eq('community_id', communityId)
          .order('order_index', ascending: true);

      final roadmapsList = <CommunityRoadmap>[];
      bool previousRoadmapCompleted = true; // Lộ trình đầu tiên mở mặc định
      String previousRoadmapTitle = '';

      for (int rIdx = 0; rIdx < (roadmapsRes as List).length; rIdx++) {
        final r = roadmapsRes[rIdx];
        final roadmapId = r['id'].toString();
        final title = r['title']?.toString() ?? 'Lộ trình thi đua';

        final rawMissions = List<Map<String, dynamic>>.from(r['community_missions'] as List? ?? []);
        rawMissions.sort((a, b) => ((a['order_index'] as int? ?? 0).compareTo(b['order_index'] as int? ?? 0)));

        // Lộ trình B phụ thuộc Lộ trình A: Chỉ mở khi Lộ trình A hoàn thành 100% các chặng
        bool isRoadmapLocked = false;
        String? roadmapLockReason;

        if (rIdx > 0 && !previousRoadmapCompleted) {
          isRoadmapLocked = true;
          roadmapLockReason = '🔒 Cần hoàn thành tất cả các chặng của Lộ trình "$previousRoadmapTitle" để mở khóa Lộ trình này.';
        }

        final missionsList = <CommunityMission>[];
        bool currentRoadmapAllMissionsCompleted = rawMissions.isNotEmpty;
        bool previousMissionCompleted = true; // Chặng 1 của lộ trình được mở nếu Lộ trình không bị khóa

        for (int mIdx = 0; mIdx < rawMissions.length; mIdx++) {
          final m = rawMissions[mIdx];
          final lessonMap = m['lessons'] as Map<String, dynamic>?;
          final lessonId = m['lesson_id']?.toString();

          final isMissionCompleted = lessonId != null && completedLessonIds.contains(lessonId);
          final isMissionLocked = isRoadmapLocked || !previousMissionCompleted;

          if (!isMissionCompleted) {
            currentRoadmapAllMissionsCompleted = false;
          }

          missionsList.add(CommunityMission(
            id: m['id'].toString(),
            roadmapId: roadmapId,
            title: m['title']?.toString() ?? 'Chặng nhiệm vụ',
            description: m['description']?.toString(),
            lessonId: lessonId,
            xpReward: m['xp_reward'] as int? ?? 0,
            orderIndex: m['order_index'] as int? ?? 0,
            isSeekDisabled: m['is_seek_disabled'] as bool? ?? true,
            lessonTitle: lessonMap?['title']?.toString(),
            durationSeconds: lessonMap?['duration_seconds'] as int?,
            isCompleted: isMissionCompleted,
            isLocked: isMissionLocked,
          ));

          previousMissionCompleted = isMissionCompleted;
        }

        roadmapsList.add(CommunityRoadmap(
          id: roadmapId,
          communityId: r['community_id'].toString(),
          title: title,
          description: r['description']?.toString(),
          orderIndex: r['order_index'] as int? ?? 0,
          missions: missionsList,
          isCompleted: currentRoadmapAllMissionsCompleted,
          isLocked: isRoadmapLocked,
          lockReason: roadmapLockReason,
        ));

        previousRoadmapCompleted = currentRoadmapAllMissionsCompleted;
        previousRoadmapTitle = title;
      }

      return roadmapsList;
    } catch (e) {
      debugPrint('[CommunityService] Error getting roadmaps with missions: $e');
      return [];
    }
  }
}

/// Model Lộ Trình Thi Đua Cộng Đồng
class CommunityRoadmap {
  CommunityRoadmap({
    required this.id,
    required this.communityId,
    required this.title,
    this.description,
    this.orderIndex = 0,
    this.missions = const [],
    this.isCompleted = false,
    this.isLocked = false,
    this.lockReason,
  });

  final String id;
  final String communityId;
  final String title;
  final String? description;
  final int orderIndex;
  final List<CommunityMission> missions;
  final bool isCompleted;
  final bool isLocked;
  final String? lockReason;
}

/// Model Chặng Nhiệm Vụ Trong Lộ Trình
class CommunityMission {
  CommunityMission({
    required this.id,
    required this.roadmapId,
    required this.title,
    this.description,
    this.lessonId,
    this.xpReward = 0,
    this.orderIndex = 0,
    this.isSeekDisabled = true,
    this.lessonTitle,
    this.durationSeconds,
    this.isCompleted = false,
    this.isLocked = false,
  });

  final String id;
  final String roadmapId;
  final String title;
  final String? description;
  final String? lessonId;
  final int xpReward;
  final int orderIndex;
  final bool isSeekDisabled;
  final String? lessonTitle;
  final int? durationSeconds;
  final bool isCompleted;
  final bool isLocked;
}
