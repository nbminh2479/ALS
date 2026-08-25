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
    this.lastCheckInAt,
    this.joinedAt,
  });

  final bool isMember;
  final String? role; // 'owner' | 'admin' | 'member'
  final int pointsContributed;
  final int todayXpContributed;
  final int streakCount;
  final DateTime? lastCheckInAt;
  final DateTime? joinedAt;

  /// Kiểm tra xem người dùng đã điểm danh trong ngày hôm nay chưa (UTC hoặc ngày hiện tại)
  bool get hasCheckedInToday {
    if (lastCheckInAt == null) return false;
    final nowUtc = DateTime.now().toUtc();
    final checkInUtc = lastCheckInAt!.toUtc();
    return nowUtc.year == checkInUtc.year &&
        nowUtc.month == checkInUtc.month &&
        nowUtc.day == checkInUtc.day;
  }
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
    this.communityId,
    this.communityName,
    this.lastCheckInAt,
  });

  final String userId;
  final String fullName;
  final String? avatarUrl;
  final int pointsContributed;
  final int streakCount;
  final String? communityId;
  final String? communityName;
  final DateTime? lastCheckInAt;
}

/// Kết quả Thực hiện Điểm Danh Cộng Đồng Hằng Ngày
class CommunityCheckInResult {
  CommunityCheckInResult({
    required this.success,
    this.xpEarned = 0,
    this.streakCount = 0,
    this.alreadyCheckedIn = false,
    this.isStreakBonus = false,
    this.message,
    this.communityName,
  });

  final bool success;
  final int xpEarned;
  final int streakCount;
  final bool alreadyCheckedIn;
  final bool isStreakBonus;
  final String? message;
  final String? communityName;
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

/// Model Thông Tin Mùa Giải Thi Đua
class CommunitySeasonInfo {
  CommunitySeasonInfo({
    required this.id,
    required this.seasonNumber,
    required this.name,
    required this.status,
    this.startDate,
    this.endDate,
  });

  final String id;
  final int seasonNumber;
  final String name;
  final String status;
  final DateTime? startDate;
  final DateTime? endDate;

  factory CommunitySeasonInfo.fromJson(Map<String, dynamic> json) {
    return CommunitySeasonInfo(
      id: json['id']?.toString() ?? '',
      seasonNumber: json['season_number'] is int ? json['season_number'] as int : 1,
      name: json['name']?.toString() ?? 'Mùa Giải',
      status: json['status']?.toString() ?? 'active',
      startDate: json['start_date'] != null ? DateTime.tryParse(json['start_date'].toString()) : null,
      endDate: json['end_date'] != null ? DateTime.tryParse(json['end_date'].toString()) : null,
    );
  }
}

/// Service quản lý toàn bộ logic Gia Nhập Cộng Đồng, Tích Lũy XP Bài Học,
/// và Giới Hạn 15,000 XP/Ngày theo đúng quy chế thi đua ALS.
class CommunityService {
  CommunityService._();
  static final CommunityService instance = CommunityService._();

  static const int maxDailyXpLimit = 15000; // Tối đa 15,000 XP / ngày / Cộng đồng

  /// Lấy Mùa Giải đang diễn ra trực tiếp (Active Season)
  Future<CommunitySeasonInfo?> getActiveSeason() async {
    try {
      final res = await SupabaseService.client
          .from('community_seasons')
          .select('*')
          .eq('status', 'active')
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (res != null) {
        return CommunitySeasonInfo.fromJson(res);
      }
    } catch (e) {
      debugPrint('[CommunityService] Error getting active season: $e');
    }
    return null;
  }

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

  /// Lấy thông tin Cộng đồng theo Community ID
  Future<CommunityInfo?> getCommunityById(String communityId) async {
    try {
      final res = await SupabaseService.client
          .from('communities')
          .select('*, community_members(count)')
          .eq('id', communityId)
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
      debugPrint('[CommunityService] Error getting community by ID: $e');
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
        final nowUtc = DateTime.now().toUtc();

        if (lastResetStr != null) {
          final lastReset = DateTime.tryParse(lastResetStr)?.toUtc();
          if (lastReset != null &&
              (lastReset.year != nowUtc.year ||
                  lastReset.month != nowUtc.month ||
                  lastReset.day != nowUtc.day)) {
            todayXp = 0;
          }
        }

        // Tự động đảm bảo todayXp phản ánh điểm thưởng nếu đã điểm danh trong ngày hôm nay
        final lastCheckInStr = item['last_check_in_at']?.toString();
        if (lastCheckInStr != null) {
          final lastCheckIn = DateTime.tryParse(lastCheckInStr)?.toUtc();
          if (lastCheckIn != null &&
              lastCheckIn.year == nowUtc.year &&
              lastCheckIn.month == nowUtc.month &&
              lastCheckIn.day == nowUtc.day) {
            final streakCount = item['streak_count'] as int? ?? 1;
            final minCheckInXp = (streakCount >= 7 && streakCount % 7 == 0) ? 2000 : 1000;
            if (todayXp < minCheckInXp) {
              todayXp = minCheckInXp;
            }
          }
        }

        final status = CommunityMemberStatus(
          isMember: true,
          role: item['role']?.toString(),
          pointsContributed: item['points_contributed'] as int? ?? 0,
          todayXpContributed: todayXp,
          streakCount: item['streak_count'] as int? ?? 0,
          lastCheckInAt: DateTime.tryParse(item['last_check_in_at']?.toString() ?? ''),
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
      final nowUtc = DateTime.now().toUtc();

      // Tự động kiểm tra reset XP nếu đã sang ngày mới (UTC)
      if (lastResetStr != null) {
        final lastReset = DateTime.tryParse(lastResetStr)?.toUtc();
        if (lastReset != null &&
            (lastReset.year != nowUtc.year ||
                lastReset.month != nowUtc.month ||
                lastReset.day != nowUtc.day)) {
          todayXp = 0; // Đã sang ngày mới
        }
      }

      // Tự động đảm bảo todayXp phản ánh điểm thưởng nếu đã điểm danh trong ngày hôm nay
      final lastCheckInStr = res['last_check_in_at']?.toString();
      if (lastCheckInStr != null) {
        final lastCheckIn = DateTime.tryParse(lastCheckInStr)?.toUtc();
        if (lastCheckIn != null &&
            lastCheckIn.year == nowUtc.year &&
            lastCheckIn.month == nowUtc.month &&
            lastCheckIn.day == nowUtc.day) {
          final streakCount = res['streak_count'] as int? ?? 1;
          final minCheckInXp = (streakCount >= 7 && streakCount % 7 == 0) ? 2000 : 1000;
          if (todayXp < minCheckInXp) {
            todayXp = minCheckInXp;
          }
        }
      }

      return CommunityMemberStatus(
        isMember: true,
        role: res['role']?.toString(),
        pointsContributed: res['points_contributed'] as int? ?? 0,
        todayXpContributed: todayXp,
        streakCount: res['streak_count'] as int? ?? 0,
        lastCheckInAt: DateTime.tryParse(res['last_check_in_at']?.toString() ?? ''),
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
      final missionRes = await SupabaseService.client
          .from('community_missions')
          .select('id')
          .eq('lesson_id', lessonId);

      if ((missionRes as List).isNotEmpty) {
        final missionIds = (missionRes).map((e) => e['id'].toString()).toList();
        final comp = await SupabaseService.client
            .from('community_mission_completions')
            .select('id')
            .eq('user_id', userId)
            .filter('mission_id', 'in', missionIds)
            .limit(1);

        if ((comp as List).isNotEmpty) {
          return true;
        }
      }
      return false;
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
      final nowUtc = DateTime.now().toUtc();
      final todayStr = nowUtc.toIso8601String().substring(0, 10);

      // Chạy song song tất cả các bước kiểm tra (Target comm, Own comm, Profile, Checkin Log) trong 1 round-trip
      final checkResults = await Future.wait([
        SupabaseService.client
            .from('communities')
            .select('is_frozen, freeze_reason, name, creator_id')
            .eq('id', communityId)
            .maybeSingle(),
        SupabaseService.client
            .from('communities')
            .select('id, name')
            .eq('creator_id', userId)
            .maybeSingle(),
        SupabaseService.client
            .from('profiles')
            .select('role')
            .eq('id', userId)
            .maybeSingle(),
        SupabaseService.client
            .from('community_checkin_logs')
            .select('created_at')
            .eq('user_id', userId)
            .eq('community_id', communityId)
            .eq('check_in_date', todayStr)
            .maybeSingle(),
      ]);

      final targetCommData = checkResults[0];
      final ownComm = checkResults[1];
      final profile = checkResults[2];
      final existingLog = checkResults[3];

      if (targetCommData != null && targetCommData['is_frozen'] == true) {
        final reason = targetCommData['freeze_reason']?.toString() ?? 'Vi phạm quy chế thi đua';
        return {
          'success': false,
          'error': '🔒 Cộng đồng "${targetCommData['name']}" hiện đang bị tạm vô hiệu hóa (khóa). Lý do: $reason',
        };
      }

      // 1. Kiểm tra xem người dùng có phải là Chủ Kênh sở hữu 1 Cộng đồng nào không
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
      if (profile != null &&
          (profile['role'] == 'creator' || profile['role'] == 'content_creator')) {
        if (targetCommData != null && targetCommData['creator_id']?.toString() != userId) {
          return {
            'success': false,
            'error': '🚫 Bạn là Chủ Kênh! Chủ Kênh không được phép gia nhập Cộng đồng của Kênh khác nhằm đảm bảo thi đua công bằng.',
          };
        }
      }

      // 3. Thực hiện Upsert tham gia (Bảo tồn last_check_in_at nếu đã điểm danh hôm nay trước khi out)
      String? preservedLastCheckIn;
      if (existingLog != null) {
        preservedLastCheckIn = existingLog['created_at']?.toString() ?? nowUtc.toIso8601String();
      }

      final upsertPayload = <String, dynamic>{
        'community_id': communityId,
        'user_id': userId,
        'role': 'member',
      };
      if (preservedLastCheckIn != null) {
        upsertPayload['last_check_in_at'] = preservedLastCheckIn;
      }

      await SupabaseService.client.from('community_members').upsert(upsertPayload);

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

  /// Thực hiện Điểm Danh Cộng Đồng Hằng Ngày:
  /// - Mỗi ngày nhận 1,000 XP
  /// - Tích đủ chuỗi 7 ngày liên tục x2 XP (nhận 2,000 XP)
  /// - Tự động phát hiện duy trì chuỗi hoặc đứt chuỗi chuẩn xác.
  Future<CommunityCheckInResult> checkIn(String communityId) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) {
      return CommunityCheckInResult(
        success: false,
        message: 'Vui lòng đăng nhập để thực hiện điểm danh.',
      );
    }

    try {
      // 1. Ưu tiên gọi Stored Procedure Atomic trên Supabase
      final res = await SupabaseService.client.rpc(
        'check_in_community',
        params: {'p_community_id': communityId},
      );

      if (res is Map<String, dynamic> || res is Map) {
        final map = Map<String, dynamic>.from(res as Map);
        final bool isSuccess = map['success'] == true;
        final bool alreadyCheckedIn = map['already_checked_in'] == true;
        final int xpEarned = map['xp_earned'] as int? ?? 0;
        final int streakCount = map['streak_count'] as int? ?? 0;
        final bool isStreakBonus = map['is_streak_bonus'] == true;
        final String? msg = map['message']?.toString();
        final String? commName = map['community_name']?.toString();

        return CommunityCheckInResult(
          success: isSuccess,
          xpEarned: xpEarned,
          streakCount: streakCount,
          alreadyCheckedIn: alreadyCheckedIn,
          isStreakBonus: isStreakBonus,
          message: msg,
          communityName: commName,
        );
      }
    } catch (rpcErr) {
      debugPrint('[CommunityService] RPC check_in_community fallback to client query: $rpcErr');
    }

    // 2. Dự phòng Client query an toàn nếu RPC chưa triển khai trên database
    try {
      final comm = await SupabaseService.client
          .from('communities')
          .select('id, name, total_points, season_points, is_frozen, freeze_reason')
          .eq('id', communityId)
          .maybeSingle();

      if (comm == null) {
        return CommunityCheckInResult(
          success: false,
          message: 'Không tìm thấy thông tin Cộng đồng.',
        );
      }

      if (comm['is_frozen'] == true) {
        return CommunityCheckInResult(
          success: false,
          message: '🔒 Cộng đồng "${comm['name']}" hiện đang bị tạm khóa.',
        );
      }

      final memberRes = await SupabaseService.client
          .from('community_members')
          .select('*')
          .eq('community_id', communityId)
          .eq('user_id', userId)
          .maybeSingle();

      final nowUtc = DateTime.now().toUtc();
      final todayDate = DateTime.utc(nowUtc.year, nowUtc.month, nowUtc.day);
      final todayStr = nowUtc.toIso8601String().substring(0, 10);
      int currentStreak = memberRes != null ? (memberRes['streak_count'] as int? ?? 0) : 0;

      // 2.1 Kiểm tra bảo mật trong bảng community_checkin_logs (chống tái điểm danh khi Out/Re-join)
      try {
        final existingLog = await SupabaseService.client
            .from('community_checkin_logs')
            .select('id')
            .eq('user_id', userId)
            .eq('community_id', communityId)
            .eq('check_in_date', todayStr)
            .maybeSingle();

        if (existingLog != null) {
          return CommunityCheckInResult(
            success: false,
            alreadyCheckedIn: true,
            streakCount: currentStreak > 0 ? currentStreak : 1,
            message: '✅ Bạn đã điểm danh cộng đồng này trong hôm nay rồi! Ngăn chặn hành vi tái điểm danh.',
            communityName: comm['name']?.toString(),
          );
        }
      } catch (logErr) {
        debugPrint('[CommunityService] Log check error: $logErr');
      }

      final lastCheckInStr = memberRes?['last_check_in_at']?.toString();

      if (lastCheckInStr != null) {
        final lastCheckIn = DateTime.tryParse(lastCheckInStr)?.toUtc();
        if (lastCheckIn != null) {
          final lastDate = DateTime.utc(lastCheckIn.year, lastCheckIn.month, lastCheckIn.day);
          if (lastDate == todayDate) {
            return CommunityCheckInResult(
              success: false,
              alreadyCheckedIn: true,
              streakCount: currentStreak > 0 ? currentStreak : 1,
              message: '✅ Bạn đã điểm danh hôm nay rồi! Hãy quay lại vào ngày mai để duy trì chuỗi ${currentStreak > 0 ? currentStreak : 1} ngày nhé.',
              communityName: comm['name']?.toString(),
            );
          }

          if (todayDate.difference(lastDate).inDays == 1) {
            currentStreak += 1;
          } else {
            currentStreak = 1;
          }
        } else {
          currentStreak = 1;
        }
      } else {
        currentStreak = 1;
      }

      final bool isStreakBonus = currentStreak >= 7 && (currentStreak % 7 == 0);
      final int rewardXp = isStreakBonus ? 2000 : 1000;
      final int currentPoints = memberRes?['points_contributed'] as int? ?? 0;

      // Tính toán today_xp_contributed mới (tối đa 15,000 XP)
      int currentTodayXp = memberRes?['today_xp_contributed'] as int? ?? 0;
      final lastResetStr = memberRes?['last_xp_reset_at']?.toString();
      if (lastResetStr != null) {
        final lastReset = DateTime.tryParse(lastResetStr)?.toUtc();
        if (lastReset != null &&
            (lastReset.year != nowUtc.year ||
                lastReset.month != nowUtc.month ||
                lastReset.day != nowUtc.day)) {
          currentTodayXp = 0;
        }
      } else {
        currentTodayXp = 0;
      }
      final int newTodayXp = (currentTodayXp + rewardXp).clamp(0, 15000);

      // Cập nhật bảng community_members
      await SupabaseService.client.from('community_members').upsert({
        'community_id': communityId,
        'user_id': userId,
        'role': memberRes?['role']?.toString() ?? 'member',
        'streak_count': currentStreak,
        'last_check_in_at': nowUtc.toIso8601String(),
        'last_xp_reset_at': nowUtc.toIso8601String(),
        'today_xp_contributed': newTodayXp,
        'points_contributed': currentPoints + rewardXp,
      });

      // Ghi log bảo mật vào community_checkin_logs
      try {
        await SupabaseService.client.from('community_checkin_logs').upsert({
          'user_id': userId,
          'community_id': communityId,
          'check_in_date': todayStr,
          'xp_earned': rewardXp,
        }, onConflict: 'user_id,community_id,check_in_date');
      } catch (logErr) {
        debugPrint('[CommunityService] Error logging checkin fallback: $logErr');
      }

      // Cập nhật dồn điểm mùa giải vào communities
      await SupabaseService.client.from('communities').update({
        'total_points': (comm['total_points'] as int? ?? 0) + rewardXp,
        'season_points': (comm['season_points'] as int? ?? 0) + rewardXp,
        'updated_at': nowUtc.toIso8601String(),
      }).eq('id', communityId);

      return CommunityCheckInResult(
        success: true,
        xpEarned: rewardXp,
        streakCount: currentStreak,
        alreadyCheckedIn: false,
        isStreakBonus: isStreakBonus,
        message: isStreakBonus
            ? '🔥 XUẤT SẮC! Đạt chuỗi $currentStreak ngày điểm danh! Bạn nhận được x2 điểm thưởng: +$rewardXp XP!'
            : '🎉 Điểm danh thành công! Bạn nhận được +$rewardXp XP. Chuỗi hiện tại: $currentStreak ngày!',
        communityName: comm['name']?.toString(),
      );
    } catch (e) {
      debugPrint('[CommunityService] Check-in error: $e');
      return CommunityCheckInResult(
        success: false,
        message: 'Lỗi khi điểm danh: $e',
      );
    }
  }

  /// Lấy Danh Sách Hội Viên Xếp Hạng Trong Cộng Đồng (Hỗ trợ xếp theo XP hoặc Chuỗi Điểm Danh)
  Future<List<CommunityTopMember>> getTopMembers(
    String communityId, {
    String sortBy = 'points', // 'points' | 'streak'
    int limit = 20,
  }) async {
    try {
      final baseQuery = SupabaseService.client
          .from('community_members')
          .select('user_id, points_contributed, streak_count, last_check_in_at, profiles!community_members_user_id_fkey(full_name, avatar_url)')
          .eq('community_id', communityId);

      final dynamic res = sortBy == 'streak'
          ? await baseQuery
              .order('streak_count', ascending: false)
              .order('points_contributed', ascending: false)
              .limit(limit)
          : await baseQuery
              .order('points_contributed', ascending: false)
              .order('streak_count', ascending: false)
              .limit(limit);

      final list = <CommunityTopMember>[];
      for (final item in (res as List)) {
        final profile = item['profiles'] as Map<String, dynamic>?;
        list.add(CommunityTopMember(
          userId: item['user_id'].toString(),
          fullName: profile?['full_name']?.toString() ?? 'Hội viên',
          avatarUrl: profile?['avatar_url']?.toString(),
          pointsContributed: item['points_contributed'] as int? ?? 0,
          streakCount: item['streak_count'] as int? ?? 0,
          lastCheckInAt: DateTime.tryParse(item['last_check_in_at']?.toString() ?? ''),
          communityId: communityId,
        ));
      }
      return list;
    } catch (e) {
      debugPrint('[CommunityService] Error getting top members ($sortBy): $e');
      return <CommunityTopMember>[];
    }
  }

  /// Lấy Top Chiến Thần Chuỗi Điểm Danh Toàn Hệ Thống
  Future<List<CommunityTopMember>> getGlobalStreakLeaderboard({int limit = 10}) async {
    try {
      final res = await SupabaseService.client
          .from('community_members')
          .select('user_id, points_contributed, streak_count, last_check_in_at, community_id, communities(name, is_frozen), profiles!community_members_user_id_fkey(full_name, avatar_url)')
          .gt('streak_count', 0)
          .order('streak_count', ascending: false)
          .order('points_contributed', ascending: false)
          .limit(limit);

      final list = <CommunityTopMember>[];
      for (final item in (res as List)) {
        final commMap = item['communities'] as Map<String, dynamic>?;
        if (commMap?['is_frozen'] == true) continue;

        final profile = item['profiles'] as Map<String, dynamic>?;
        list.add(CommunityTopMember(
          userId: item['user_id'].toString(),
          fullName: profile?['full_name']?.toString() ?? 'Hội viên',
          avatarUrl: profile?['avatar_url']?.toString(),
          pointsContributed: item['points_contributed'] as int? ?? 0,
          streakCount: item['streak_count'] as int? ?? 0,
          communityId: item['community_id']?.toString(),
          communityName: commMap?['name']?.toString() ?? 'Cộng đồng',
          lastCheckInAt: DateTime.tryParse(item['last_check_in_at']?.toString() ?? ''),
        ));
      }
      return list;
    } catch (e) {
      debugPrint('[CommunityService] Error getting global streak leaderboard: $e');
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

  /// Ghi nhận điểm XP khi hoàn thành bài học Audio qua PostgreSQL RPC Atomic.
  /// Gọi Stored Procedure `claim_audio_lesson_xp` trên Supabase:
  /// - Công thức: XP = Math.round(durationSeconds * 1.9)
  /// - Giới hạn: Tối đa 15,000 XP / ngày / người dùng / Cộng đồng
  /// - Quy tắc: 1 bài audio chỉ được nhận điểm XP 1 LẦN DUY NHẤT.
  /// - Đảm bảo Atomic Update, chống Cheat và chống Race Condition tuyệt đối.
  Future<AudioXpRecordResult> recordAudioLessonXp({
    required String lessonId,
    String? creatorId,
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
      final res = await SupabaseService.client.rpc(
        'claim_audio_lesson_xp',
        params: {
          'p_lesson_id': lessonId,
          'p_duration_seconds': durationSeconds,
        },
      );

      if (res is Map<String, dynamic> || res is Map) {
        final map = Map<String, dynamic>.from(res as Map);
        final bool isSuccess = map['success'] == true;
        final int xpEarned = map['xp_earned'] as int? ?? 0;
        final int todayTotalXp = map['today_total_xp'] as int? ?? 0;
        final bool isDailyLimitReached = map['is_daily_limit_reached'] == true;
        final String? msg = map['message']?.toString();
        final String? commName = map['community_name']?.toString();

        return AudioXpRecordResult(
          success: isSuccess,
          xpEarned: xpEarned,
          todayTotalXp: todayTotalXp,
          isDailyLimitReached: isDailyLimitReached,
          message: msg,
          communityName: commName,
        );
      }

      return AudioXpRecordResult(
        success: false,
        xpEarned: 0,
        todayTotalXp: 0,
        isDailyLimitReached: false,
        message: 'Phản hồi từ máy chủ không hợp lệ.',
      );
    } catch (e) {
      debugPrint('[CommunityService] RPC claim_audio_lesson_xp error: $e');
      return AudioXpRecordResult(
        success: false,
        xpEarned: 0,
        todayTotalXp: 0,
        isDailyLimitReached: false,
        message: 'Lỗi ghi nhận XP: $e',
      );
    }
  }

  /// Lấy danh sách Lộ trình & Nhiệm vụ Chặng do Chủ Cộng đồng giao (Hỗ trợ Thứ tự bắt buộc & Lộ trình phụ thuộc)
  Future<List<CommunityRoadmap>> getCommunityRoadmapsWithMissions(String communityId) async {
    try {
      final userId = SupabaseService.currentUserId;
      final completedMissionIds = <String>{};
      final completedLessonIds = <String>{};

      final dynamic roadmapsRes;
      if (userId != null) {
        final queryResults = await Future.wait([
          SupabaseService.client
              .from('community_mission_completions')
              .select('mission_id')
              .eq('user_id', userId),
          SupabaseService.client
              .from('listening_history')
              .select('lesson_id')
              .eq('user_id', userId)
              .eq('completed', true),
          SupabaseService.client
              .from('community_roadmaps')
              .select('*, community_missions(*, lessons(id, title, duration_seconds))')
              .eq('community_id', communityId)
              .order('order_index', ascending: true),
        ]);

        final compRes = queryResults[0] as List;
        final historyRes = queryResults[1] as List;
        roadmapsRes = queryResults[2];

        for (final item in compRes) {
          final mId = item['mission_id']?.toString();
          if (mId != null && mId.isNotEmpty) {
            completedMissionIds.add(mId);
          }
        }

        for (final item in historyRes) {
          final id = item['lesson_id']?.toString();
          if (id != null && id.isNotEmpty) {
            completedLessonIds.add(id);
          }
        }
      } else {
        roadmapsRes = await SupabaseService.client
            .from('community_roadmaps')
            .select('*, community_missions(*, lessons(id, title, duration_seconds))')
            .eq('community_id', communityId)
            .order('order_index', ascending: true);
      }

      final roadmapsList = <CommunityRoadmap>[];
      bool previousRoadmapCompleted = true; // Lộ trình đầu tiên mở mặc định
      String previousRoadmapTitle = '';

      for (int rIdx = 0; rIdx < (roadmapsRes as List).length; rIdx++) {
        final r = roadmapsRes[rIdx];
        final roadmapId = r['id'].toString();
        final title = r['title']?.toString() ?? 'Lộ trình thi đua';

        final rawMissions = List<Map<String, dynamic>>.from(r['community_missions'] as List? ?? []);
        rawMissions.sort((a, b) {
          final orderA = (a['step_order'] as int?) ?? (a['order_index'] as int?) ?? 0;
          final orderB = (b['step_order'] as int?) ?? (b['order_index'] as int?) ?? 0;
          return orderA.compareTo(orderB);
        });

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
          final missionId = m['id'].toString();
          final lessonMap = m['lessons'] as Map<String, dynamic>?;
          final lessonId = m['lesson_id']?.toString();

          final isMissionCompleted = completedMissionIds.contains(missionId) ||
              (lessonId != null && completedLessonIds.contains(lessonId));
          final isMissionLocked = isRoadmapLocked || !previousMissionCompleted;

          if (!isMissionCompleted) {
            currentRoadmapAllMissionsCompleted = false;
          }

          // Tính toán XP chuẩn xác: Ưu tiên duration_seconds * 1.9 của bài học
          final durSec = lessonMap?['duration_seconds'] as int?;
          final int effectiveXp;
          if (durSec != null && durSec > 0) {
            if (durSec < 15) {
              effectiveXp = 0;
            } else if (durSec < 60) {
              effectiveXp = 10;
            } else {
              effectiveXp = (durSec * 1.9).round();
            }
          } else {
            final rawReward = m['points_reward'] as int? ?? (m['xp_reward'] as int? ?? 0);
            effectiveXp = rawReward > 0 ? rawReward : 50;
          }

          missionsList.add(CommunityMission(
            id: missionId,
            roadmapId: roadmapId,
            title: m['title']?.toString() ?? 'Chặng nhiệm vụ',
            description: m['description']?.toString(),
            lessonId: lessonId,
            xpReward: effectiveXp,
            orderIndex: (m['step_order'] as int?) ?? (m['order_index'] as int?) ?? 0,
            isSeekDisabled: m['is_seek_disabled'] as bool? ?? true,
            lessonTitle: lessonMap?['title']?.toString(),
            durationSeconds: durSec,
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
