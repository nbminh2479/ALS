import 'package:flutter/foundation.dart';
import '../core/services/voice_command_service.dart';

/// Bộ xử lý phân tích và khớp luật lệnh giọng nói đơn giản (Mở các giao diện ứng dụng & Điều khiển cơ bản).
///
/// Chỉ xử lý cục bộ trên thiết bị các lệnh điều hướng/mở giao diện, điều khiển phát cơ bản và cuộn trang với độ trễ <1ms.
/// Tất cả các câu lệnh phức tạp, tua thời gian, đổi tốc độ, đọc nội dung, làm trắc nghiệm, tìm kiếm chi tiết hoặc hỏi đáp
/// sẽ trả về `null` để chuyển sang Gemini AI Agent Server xử lý linh hoạt và chính xác.
class LocalVoiceRuleMatcher {
  LocalVoiceRuleMatcher._();

  /// Chuẩn hóa chuỗi tiếng Việt: chuyển chữ thường, bỏ dấu và khoảng trắng thừa
  static String normalize(String text) {
    var str = text.toLowerCase().trim();
    if (str.isEmpty) return '';

    // Bảng thay thế ký tự tiếng Việt có dấu sang không dấu
    const vietnameseMap = {
      'a': ['à', 'á', 'ạ', 'ả', 'ã', 'â', 'ầ', 'ấ', 'ậ', 'ẩ', 'ẫ', 'ă', 'ằ', 'ắ', 'ặ', 'ẳ', 'ẵ'],
      'e': ['è', 'é', 'ẹ', 'ẻ', 'ẽ', 'ê', 'ề', 'ế', 'ệ', 'ể', 'ễ'],
      'i': ['ì', 'í', 'ị', 'ỉ', 'ĩ'],
      'o': ['ò', 'ó', 'ọ', 'ỏ', 'õ', 'ô', 'ồ', 'ố', 'ộ', 'ổ', 'ỗ', 'ơ', 'ờ', 'ớ', 'ợ', 'ở', 'ỡ'],
      'u': ['ù', 'ú', 'ụ', 'ủ', 'ũ', 'ư', 'ừ', 'ứ', 'ự', 'ử', 'ữ'],
      'y': ['ỳ', 'ý', 'ỵ', 'ỷ', 'ỹ'],
      'd': ['đ'],
    };

    vietnameseMap.forEach((nonAccent, accents) {
      for (final char in accents) {
        str = str.replaceAll(char, nonAccent);
      }
    });

    // Làm sạch ký tự đặc biệt, giữ lại chữ cái và số
    str = str.replaceAll(RegExp(r'[^a-z0-9\s]'), ' ');
    // Chuẩn hóa khoảng trắng
    return str.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Khớp câu lệnh đơn giản (Mở giao diện & Điều khiển cơ bản).
  /// Trả về [VoiceAssistantResult] nếu là lệnh hợp lệ, hoặc `null` để gửi sang Gemini LLM.
  static VoiceAssistantResult? match(
    String rawText, {
    Map<String, dynamic>? contextPayload,
  }) {
    final norm = normalize(rawText);
    if (norm.isEmpty) return null;

    debugPrint('⚡ [LocalVoiceRuleMatcher] Evaluating simple command: "$norm" (raw: "$rawText")');

    // ─────────────────────────────────────────────────────────────────────────
    // 0. TÌM KIẾM CỤC BỘ (LOCAL SEARCH - Xử lý trực tiếp trên máy <1ms không qua AI)
    // ─────────────────────────────────────────────────────────────────────────
    if (_matchesExact(norm, [
      'xoa tim kiem', 'huy tim kiem', 'bo tim kiem', 'xoa tim', 'huy tim',
      'dong tim kiem', 'thoat tim kiem', 'xoa bo loc', 'huy bo loc',
    ])) {
      return _buildResult(
        intent: 'clear_search',
        parameters: {},
        speechResponse: 'Đã xóa từ khóa tìm kiếm và quay về trang chủ.',
        transcript: rawText,
      );
    }

    if (norm.startsWith('tim kiem') ||
        norm.startsWith('tim bai') ||
        norm.startsWith('tim chu de') ||
        norm.startsWith('tim kenh') ||
        norm.startsWith('tim audio') ||
        norm.startsWith('toi muon tim') ||
        norm.startsWith('cho toi tim') ||
        norm.startsWith('hay tim') ||
        norm.startsWith('giup toi tim') ||
        norm.startsWith('search') ||
        norm.startsWith('tra cuu') ||
        (norm.startsWith('tim ') && !norm.startsWith('tim hieu') && !norm.startsWith('tim thay') && !norm.startsWith('tim toi'))) {
      final cleanNorm = norm
          .replaceFirst(RegExp(r'^(toi muon |cho toi |hay |giup toi )?'), '')
          .replaceFirst(RegExp(r'^(tim kiem |tim |search |tra cuu )'), '')
          .replaceFirst(RegExp(r'^(bai hoc |bai |chu de |kenh |audio |tac gia |ve )'), '')
          .trim();

      if (cleanNorm.isNotEmpty) {
        String finalQuery = cleanNorm;
        final rawMatch = RegExp(
          r'^(?:tôi muốn\s+|cho tôi\s+|hãy\s+|giúp tôi\s+)?(?:tìm kiếm\s+|tìm\s+|search\s+|tra cứu\s+)(?:bài học\s+|bài\s+|chủ đề\s+|kênh\s+|audio\s+|tác giả\s+|về\s+)?(.*)$',
          caseSensitive: false,
        ).firstMatch(rawText.trim());

        final extractedRaw = rawMatch?.group(1)?.trim();
        if (extractedRaw != null && extractedRaw.isNotEmpty) {
          finalQuery = extractedRaw;
        }

        return _buildResult(
          intent: 'search',
          parameters: {'query': finalQuery},
          speechResponse: 'Đang tìm kiếm bài học "$finalQuery".',
          transcript: rawText,
        );
      }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 1. MỞ CÁC TAB VÀ MÀN HÌNH CHÍNH (SCREEN NAVIGATION)
    // ─────────────────────────────────────────────────────────────────────────

    // 1.1 Mở Trang chủ
    if (_matchesPhrase(norm, [
      'trang chu', 've trang chu', 'mo trang chu', 'vao trang chu',
      'quay ve trang chu', 'chuyen den trang chu', 'chuyen sang trang chu',
      'man hinh chinh', 've man hinh chinh', 'mo man hinh chinh',
      'home', 've home', 'mo home', 'tab trang chu',
    ]) || _matchesExact(norm, ['ve trang', 'mo trang', 'trang chu'])) {
      return _buildResult(
        intent: 'navigate',
        parameters: {'target': 'home_tab'},
        speechResponse: 'Đã chuyển đến trang chủ.',
        transcript: rawText,
      );
    }

    // 1.2 Mở Bài học yêu thích (Chỉ khớp khi yêu cầu mở màn hình/tab Yêu thích)
    if (!norm.startsWith('an ') &&
        !norm.startsWith('bam ') &&
        !norm.startsWith('bo ') &&
        !norm.startsWith('huy ') &&
        !norm.startsWith('them ') &&
        !norm.startsWith('luu ') &&
        !norm.startsWith('xoa ') &&
        !norm.contains('bai nay') &&
        !norm.contains('bai hoc nay') &&
        !norm.contains('audio nay') &&
        !norm.contains('khoi yeu thich') &&
        !norm.contains('vao yeu thich') &&
        (_matchesPhrase(norm, [
          'mo trang yeu thich', 'vao trang yeu thich', 'chuyen sang yeu thich',
          'chuyen sang trang yeu thich', 'chuyen sang tab yeu thich',
          'chuyen den yeu thich', 'chuyen den trang yeu thich', 'chuyen den tab yeu thich',
          'mo tab yeu thich', 'vao tab yeu thich', 'xem trang yeu thich',
          'mo danh sach yeu thich', 'xem danh sach yeu thich', 'danh sach bai hoc yeu thich',
          'tab yeu thich', 'trang yeu thich', 'mo bai hoc yeu thich',
        ]) || _matchesExact(norm, ['mo yeu thich', 'vao yeu thich', 'xem yeu thich', 'mo yeu', 'vao yeu', 'danh sach yeu']))) {
      return _buildResult(
        intent: 'navigate',
        parameters: {'target': 'favorite_tab'},
        speechResponse: 'Đã chuyển đến danh sách yêu thích.',
        transcript: rawText,
      );
    }

    // 1.2.1 Thêm / Bật Yêu thích bài học đang phát (Thích bài học, Thả tim)
    if (_matchesPhrase(norm, [
      'an yeu thich', 'bam yeu thich', 'them vao yeu thich', 'them vao danh sach yeu thich',
      'them vao bai hoc yeu thich', 'them yeu thich', 'yeu thich bai nay', 'yeu thich bai hoc nay',
      'yeu thich audio nay', 'yeu thich bai', 'thich bai nay', 'thich bai hoc nay',
      'thich audio nay', 'thich bai', 'tha tim', 'an tim', 'bam tim', 'tim bai nay',
      'an nut yeu thich', 'bam nut yeu thich', 'cho vao yeu thich', 'yeu thich'
    ]) && !norm.startsWith('bo ') && !norm.startsWith('huy ') && !norm.startsWith('xoa ') &&
       !_matchesPhrase(norm, ['mo ', 'vao ', 'xem ', 'chuyen den', 'chuyen sang', 'trang yeu thich', 'tab yeu thich', 'danh sach yeu thich'])) {
      return _buildResult(
        intent: 'add_favorite',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.2.2 Bỏ / Hủy Yêu thích bài học đang phát (Bỏ thích, Bỏ tim)
    if (_matchesPhrase(norm, [
      'bo yeu thich', 'huy yeu thich', 'xoa khoi yeu thich', 'bo yeu thich bai nay',
      'bo yeu thich bai hoc nay', 'bo thich', 'huy thich', 'bo thich bai nay',
      'bo thich bai hoc nay', 'bo tim', 'huy tim', 'xoa tim', 'bo yeu thich audio',
      'khong thich', 'bo tim bai nay', 'an bo yeu thich', 'bam bo yeu thich'
    ])) {
      return _buildResult(
        intent: 'remove_favorite',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.3.1 Ấn / mở một cộng đồng cụ thể (ƯU TIÊN XỬ LÝ TRƯỚC LỆNH CHUYỂN TRANG CHUNG)
    if ((norm.startsWith('mo cong dong') || norm.startsWith('vao cong dong') || norm.startsWith('an vao cong dong') || norm.startsWith('an cong dong') || norm.startsWith('xem cong dong') || norm.startsWith('mo nhom') || norm.startsWith('vao nhom')) &&
        !norm.contains('cai dat') && !norm.contains('thiet lap') &&
        (RegExp(r'(\d+|nhat|hai|ba|tu|nam|sau|bay|tam|chin|muoi|dau tien|da tham gia|kham pha)').hasMatch(norm) || norm.split(' ').length > 3)) {
      final onlyJoined = norm.contains('da tham gia') || norm.contains('cua toi');
      final matchIndex = RegExp(r'(cong dong|nhom)?\s*(thu|so)?\s*(\d+|nhat|hai|ba|tu|nam|sau|bay|tam|chin|muoi|dau tien)').firstMatch(norm);
      int? idx;
      if (matchIndex != null) {
        idx = _parseIndexFromWord(matchIndex.group(3) ?? '1');
      }
      String commName = norm
          .replaceAll('mo cong dong da tham gia', '')
          .replaceAll('mo cong dong trong phan kham pha', '')
          .replaceAll('mo cong dong kham pha', '')
          .replaceAll('mo cong dong', '')
          .replaceAll('vao cong dong da tham gia', '')
          .replaceAll('vao cong dong kham pha', '')
          .replaceAll('vao cong dong', '')
          .replaceAll('an vao cong dong da tham gia', '')
          .replaceAll('an vao cong dong kham pha', '')
          .replaceAll('an vao cong dong', '')
          .replaceAll('an cong dong', '')
          .replaceAll('xem cong dong', '')
          .replaceAll('da tham gia', '')
          .replaceAll('kham pha', '')
          .trim();
      return _buildResult(
        intent: 'open_community',
        parameters: {
          if (idx != null && idx >= 0) 'index': idx,
          if (commName.isNotEmpty) 'name': commName,
          'only_joined': onlyJoined,
        },
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.3.2 Gia nhập cộng đồng thi đua
    if (norm.startsWith('gia nhap') || norm.startsWith('tham gia') || norm.contains('gia nhap cong dong') || norm.contains('tham gia cong dong')) {
      final matchIndex = RegExp(r'(cong dong|nhom)?\s*(thu|so)?\s*(\d+|nhat|hai|ba|tu|nam)').firstMatch(norm);
      int? idx;
      if (matchIndex != null) {
        idx = _parseIndexFromWord(matchIndex.group(3) ?? '1');
      }
      String commName = norm
          .replaceAll('gia nhap cong dong', '')
          .replaceAll('gia nhap nhom', '')
          .replaceAll('gia nhap', '')
          .replaceAll('tham gia cong dong', '')
          .replaceAll('tham gia nhom', '')
          .replaceAll('tham gia', '')
          .trim();
      return _buildResult(
        intent: 'join_community',
        parameters: {
          if (idx != null && idx >= 0) 'index': idx,
          if (commName.isNotEmpty) 'community_name': commName,
        },
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.3.3 Rời khỏi cộng đồng thi đua
    if (norm.startsWith('roi khoi') || norm.startsWith('roi cong dong') || norm.startsWith('thoat khoi cong dong') || norm.startsWith('roi nhom')) {
      final matchIndex = RegExp(r'(cong dong|nhom)?\s*(thu|so)?\s*(\d+|nhat|hai|ba|tu|nam)').firstMatch(norm);
      int? idx;
      if (matchIndex != null) {
        idx = _parseIndexFromWord(matchIndex.group(3) ?? '1');
      }
      String commName = norm
          .replaceAll('roi khoi cong dong', '')
          .replaceAll('roi khoi nhom', '')
          .replaceAll('roi khoi', '')
          .replaceAll('roi cong dong', '')
          .replaceAll('roi nhom', '')
          .replaceAll('roi', '')
          .trim();
      return _buildResult(
        intent: 'leave_community',
        parameters: {
          if (idx != null && idx >= 0) 'index': idx,
          if (commName.isNotEmpty) 'community_name': commName,
        },
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.3.4 Điểm danh cộng đồng
    if (norm.contains('diem danh trong cong dong') || norm.contains('diem danh cong dong nay') || norm.contains('an diem danh trong cong dong')) {
      return _buildResult(
        intent: 'check_in_current_community',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }
    if (norm.contains('diem danh') || norm.contains('diemdanh') || norm.contains('an diem') || norm.contains('bam diem') || norm.contains('nhan diem')) {
      return _buildResult(
        intent: 'check_in_community',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.3.4.1 Chuyển tab Lộ trình vs Đua top hội viên
    if (norm.contains('lo trinh') && (norm.contains('chuyen') || norm.contains('mo') || norm.contains('tab') || norm.contains('xem'))) {
      return _buildResult(
        intent: 'switch_community_tab',
        parameters: {'tab_index': 0},
        speechResponse: '',
        transcript: rawText,
      );
    }
    if ((norm.contains('dua top') || norm.contains('top hoi vien')) && (norm.contains('chuyen') || norm.contains('mo') || norm.contains('tab') || norm.contains('xem'))) {
      return _buildResult(
        intent: 'switch_community_tab',
        parameters: {'tab_index': 1},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.3.4.2 Đọc lộ trình / chặng đang học
    if (norm.contains('lo trinh') && (norm.contains('dang hoc') || norm.contains('toi dang hoc')) && (norm.contains('doc') || norm.contains('xem'))) {
      return _buildResult(
        intent: 'read_current_roadmap',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }
    if ((norm.contains('bai') || norm.contains('chang')) && (norm.contains('dang hoc') || norm.contains('toi dang hoc')) && (norm.contains('doc') || norm.contains('xem'))) {
      return _buildResult(
        intent: 'read_current_mission',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.3.4.3 Phát / Học tiếp chặng đang học trong cộng đồng
    if ((norm.contains('phat') || norm.contains('an vao') || norm.contains('tiep tuc') || norm.contains('hoc tiep')) &&
        (norm.contains('chang dang hoc') || norm.contains('bai dang hoc') || norm.contains('chang') || norm.contains('nhiem vu'))) {
      return _buildResult(
        intent: 'play_current_mission',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.3.4.4 Đọc BXH Đóng góp XP vs Chuỗi điểm danh trong chi tiết cộng đồng
    if (norm.contains('dong gop') || norm.contains('dong gop xp')) {
      return _buildResult(
        intent: 'read_community_leaderboard_points',
        parameters: {'sort_by': 'points'},
        speechResponse: '',
        transcript: rawText,
      );
    }
    if (norm.contains('chuoi diem danh') || norm.contains('chuoi ngay')) {
      return _buildResult(
        intent: 'read_community_leaderboard_streak',
        parameters: {'sort_by': 'streak'},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.3.4.5 Báo cáo bài học audio
    if (norm.contains('bao cao') && (norm.contains('bai hoc') || norm.contains('audio') || norm.contains('bai nghe'))) {
      final matchIndex = RegExp(r'\b(ly do|thu|so)\s*(\d+|nhat|hai|ba|tu|bon|nam|sau|bay)\b').firstMatch(norm);
      int? idx;
      if (matchIndex != null) {
        idx = _parse1BasedIndexFromWord(matchIndex.group(2) ?? '1');
      }
      return _buildResult(
        intent: 'report_audio',
        parameters: {
          if (idx != null && idx >= 1) 'index': idx,
        },
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.3.4.6 Báo cáo cộng đồng
    if (norm.contains('bao cao') && (norm.contains('cong dong') || norm.contains('nhom'))) {
      final matchIndex = RegExp(r'\b(ly do|thu|so)\s*(\d+|nhat|hai|ba|tu|bon|nam|sau|bay)\b').firstMatch(norm);
      int? idx;
      if (matchIndex != null) {
        idx = _parse1BasedIndexFromWord(matchIndex.group(2) ?? '1');
      }
      return _buildResult(
        intent: 'report_community',
        parameters: {
          if (idx != null && idx >= 1) 'index': idx,
        },
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.3.4.7 Chọn / gửi lý do báo cáo (Bài học, Cộng đồng, Bình luận)
    if (norm.startsWith('chon ly do') || norm.startsWith('ly do ') || norm.startsWith('bao cao ly do') || norm.contains('chon ly do thu')) {
      final matchIndex = RegExp(r'\b(ly do|thu|so)?\s*(\d+|nhat|hai|ba|tu|bon|nam|sau|bay)\b').firstMatch(norm);
      int? idx;
      if (matchIndex != null) {
        idx = _parse1BasedIndexFromWord(matchIndex.group(2) ?? '1');
      }
      String reasonText = norm
          .replaceAll('chon ly do thu', '')
          .replaceAll('chon ly do so', '')
          .replaceAll('chon ly do', '')
          .replaceAll('bao cao ly do', '')
          .replaceAll('ly do', '')
          .trim();
      return _buildResult(
        intent: 'select_report_reason',
        parameters: {
          if (idx != null && idx >= 1) 'index': idx,
          if (reasonText.isNotEmpty) 'reason': reasonText,
        },
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.3.5 Đọc danh sách cộng đồng phần khám phá
    if ((norm.contains('kham pha') || norm.contains('dang hien thi')) && (norm.contains('doc') || norm.contains('xem')) && norm.contains('cong dong')) {
      return _buildResult(
        intent: 'read_discovery_communities',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.3.6 Đọc BXH top cộng đồng
    if ((norm.contains('bxh') || norm.contains('bang xep hang') || norm.contains('top')) && norm.contains('cong dong')) {
      return _buildResult(
        intent: 'read_community_leaderboard',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.3.7 Đọc BXH chuỗi ngày (Streak)
    if ((norm.contains('bxh') || norm.contains('bang xep hang') || norm.contains('top')) && (norm.contains('chuoi') || norm.contains('streak') || norm.contains('diem danh'))) {
      return _buildResult(
        intent: 'read_streak_leaderboard',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.3 Mở Trang Cộng đồng (CHỈ KHỚP LỆNH MỞ TAB/CHUYỂN MÀN HÌNH TỔNG QUÁT)
    if (_matchesPhrase(norm, [
      'mo trang cong dong', 'chuyen den cong dong', 'chuyen sang cong dong',
      'mo tab cong dong', 'quay ve cong dong', 've trang cong dong',
    ]) || _matchesExact(norm, ['mo cong dong', 'vao cong dong', 'tab cong dong', 'trang cong dong', 'mo hoi vien', 'vao hoi vien', 'mo cong', 'vao cong', 'sang cong', 'cong dong'])) {
      return _buildResult(
        intent: 'navigate',
        parameters: {'target': 'community_tab'},
        speechResponse: 'Đã chuyển đến trang cộng đồng.',
        transcript: rawText,
      );
    }

    // 1.4 Mở Cài đặt
    if (_matchesPhrase(norm, [
      'cai dat', 'mo cai dat', 'vao cai dat', 'thiet lap', 'cau hinh',
      'tab cai dat', 'mo cau hinh', 'mo thiet lap', 'chuyen den cai dat',
    ]) || _matchesExact(norm, ['mo cai', 'vao cai', 'cai dat'])) {
      return _buildResult(
        intent: 'navigate',
        parameters: {'target': 'settings_tab'},
        speechResponse: 'Đã chuyển đến trang cài đặt.',
        transcript: rawText,
      );
    }

    // 1.4.1 Mở / Phát lại Hướng dẫn sử dụng tương tác (Interactive Onboarding)
    if (_matchesPhrase(norm, [
      'huong dan', 'huong dan su dung', 'phat huong dan', 'mo huong dan',
      'mo huong dan su dung', 'xem huong dan', 'xem huong dan su dung',
      'huong dan lan dau', 'phat lai huong dan', 'mo lai huong dan',
      'xem lai huong dan', 'bat huong dan', 'bat lai huong dan',
      'huong dan app', 'huong dan ung dung', 'cach dung app', 'cach su dung app',
      'cach su dung ung dung', 'tro giup su dung', 'onboarding', 'huong dan tuong tac',
    ]) || _matchesExact(norm, [
      'huong dan', 'mo huong dan', 'xem huong dan', 'huong dan su dung', 'cach dung app',
    ])) {
      return _buildResult(
        intent: 'open_onboarding',
        parameters: {'target': 'onboarding'},
        speechResponse: 'Đang mở lại hướng dẫn sử dụng ứng dụng.',
        transcript: rawText,
      );
    }

    // 1.5 Mở Lịch sử nghe (ƯU TIÊN LỆNH MỞ / CHUYỂN TRANG / XEM LỊCH SỬ)
    if (_matchesPhrase(norm, [
      'mo lich su', 'mo trang lich su', 'mo tab lich su', 'mo nhat ky', 'mo nhat ky nghe',
      'vao lich su', 'vao trang lich su', 'vao tab lich su', 'vao nhat ky', 'vao nhat ky nghe',
      'xem lich su', 'xem trang lich su', 'xem tab lich su', 'xem nhat ky', 'xem nhat ky nghe',
      'chuyen sang lich su', 'chuyen sang trang lich su', 'chuyen sang tab lich su',
      'chuyen den lich su', 'chuyen den trang lich su', 'chuyen den tab lich su',
      'chuyen toi lich su', 'chuyen toi trang lich su', 'chuyen toi tab lich su',
      've trang lich su', 've tab lich su', 'quay ve lich su',
      'trang lich su', 'tab lich su', 'trang lich su nghe', 'tab lich su nghe',
    ]) || _matchesExact(norm, [
      'mo lich', 'xem lich', 'vao lich', 'lich su', 'lich su nghe', 'nhat ky nghe', 'nhat ky',
    ])) {
      return _buildResult(
        intent: 'navigate',
        parameters: {'target': 'history_tab'},
        speechResponse: 'Đã mở trang lịch sử nghe.',
        transcript: rawText,
      );
    }

    // 1.5.0 Đọc thông tin bài học [tên / thứ tự] trong lịch sử nghe hoặc trên màn hình
    if ((norm.startsWith('doc thong tin') || norm.startsWith('xem thong tin') || norm.contains('thong tin bai')) &&
        !norm.contains('tai khoan') && !norm.contains('ca nhan')) {
      final matchIndex = RegExp(r'(bai|bai hoc|bai thu|bai so)?\s*(\d+|nhat|hai|ba|tu|nam|cuoi)').firstMatch(norm);
      int? idx;
      if (matchIndex != null) {
        idx = _parseIndexFromWord(matchIndex.group(2) ?? '1');
      }
      String lessonName = '';
      final nameMatch = RegExp(r'(?:bai|bai hoc|audio)\s*(.*)$').firstMatch(norm);
      if (nameMatch != null) {
        lessonName = nameMatch.group(1)?.replaceAll('trong lich su', '').replaceAll('nghe', '').trim() ?? '';
      }

      return _buildResult(
        intent: 'read_history_item_info',
        parameters: {
          if (idx != null) 'index': idx >= 0 ? idx : 0,
          if (lessonName.isNotEmpty) 'lesson_name': lessonName,
        },
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.5.1 Phát bài học Audio [tên bài / số thứ tự] (Ưu tiên phát bài học theo tên hoặc số thứ tự)
    if ((norm.startsWith('phat ') || norm.startsWith('bat ') || norm.startsWith('nghe bai ') || norm.startsWith('mo bai ') ||
        norm.startsWith('nghe ') || norm.startsWith('cho nghe ') ||
        (norm.contains('lich su') && (norm.contains('bai thu') || norm.contains('bai so') || norm.contains('bai dau') || norm.contains('bai cuoi') || norm.contains('bai vua nghe')))) &&
        !norm.startsWith('doc ') && !norm.startsWith('xoa ') &&
        !norm.contains('thong bao') &&
        !norm.contains('giong ai') &&
        !norm.contains('phan hoi') &&
        !norm.contains('mic') &&
        !norm.contains('cai dat') &&
        !norm.contains('lo trinh') &&
        !norm.contains('giong doc') &&
        !norm.contains('giong noi') &&
        !norm.contains('huong dan') &&
        !norm.contains('danh sach phat') &&
        !norm.contains('playlist') &&
        !norm.contains('kenh') &&
        !_matchesPhrase(norm, ['mo trang', 'mo tab', 'vao trang', 'vao tab', 'mo ung dung'])) {
      
      // Kiểm tra xem có phải lệnh chọn số thứ tự rõ ràng không (ví dụ: "mở bài số 1", "phát bài thứ 2", "nghe bài 3")
      final explicitIndexMatch = RegExp(r'^(?:phat|bat|nghe bai|mo bai|nghe|cho nghe)\s*(?:bai hoc|bai|audio)?\s*(?:so|thu)\s*(\d+|nhat|hai|ba|tu|bon|nam|sau|bay|tam|chin|muoi|dau|cuoi)$').firstMatch(norm) ??
          RegExp(r'^(?:phat|bat|nghe bai|mo bai|nghe|cho nghe)\s*(?:bai hoc|bai|audio)\s*(\d+)$').firstMatch(norm);

      int? idx;
      if (explicitIndexMatch != null) {
        idx = _parseIndexFromWord(explicitIndexMatch.group(1) ?? '1');
      }

      String lessonName = '';
      if (idx == null) {
        final nameMatch = RegExp(r'^(?:phat|bat|nghe bai|mo bai|nghe|cho nghe)\s*(?:bai hoc|bai|audio)?\s*(.*)$').firstMatch(norm);
        if (nameMatch != null) {
          lessonName = nameMatch.group(1)?.replaceAll('trong lich su', '').replaceAll('nghe', '').trim() ?? '';
        }
      }

      String rawLessonName = lessonName;
      if (idx == null && lessonName.isNotEmpty) {
        final rawNameMatch = RegExp(r'^(?:phát|bật|nghe bài|mở bài|nghe|cho nghe)\s*(?:bài học|bài|audio)?\s*(.*)$', caseSensitive: false).firstMatch(rawText.trim());
        if (rawNameMatch != null) {
          final extracted = rawNameMatch.group(1)?.trim();
          if (extracted != null && extracted.isNotEmpty) {
            rawLessonName = extracted;
          }
        }
      }

      // Nếu không có tên bài và không có index (ví dụ chỉ nói "phát", "nghe"), bỏ qua để các rule khác xử lý
      if (idx == null && rawLessonName.isEmpty) {
        return null;
      }

      return _buildResult(
        intent: 'play_lesson',
        parameters: {
          if (idx != null) 'index': idx >= 0 ? idx : 0,
          if (rawLessonName.isNotEmpty) 'lesson_name': rawLessonName,
        },
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.5.2 Đọc danh sách lịch sử nghe theo mốc ngày / gần đây
    if ((norm.startsWith('doc lich su') || norm.startsWith('doc danh sach lich su') || norm.contains('da nghe gi') || norm.contains('da nghe nhung gi') ||
        ((norm.contains('lich su') || norm.contains('da nghe') || norm.contains('nhat ky')) && (norm.contains('hom nay') || norm.contains('hom qua') || norm.contains('ngay')))) &&
        !norm.contains('thong tin bai') && !norm.contains('bai thu') && !norm.contains('bai so') &&
        !norm.startsWith('phat ') && !norm.startsWith('bat ') && !norm.startsWith('xoa ')) {
      String dateQuery = '';
      if (norm.contains('hom nay')) {
        dateQuery = 'hôm nay';
      } else if (norm.contains('hom qua')) {
        dateQuery = 'hôm qua';
      } else {
        final dateMatch = RegExp(r'(\d{1,2}\s*(thang|\/|\-)\s*\d{1,2}(\s*(nam|\/|\-)\s*\d{2,4})?|\d{1,2}\s*thang\s*\d{1,2})').firstMatch(norm);
        if (dateMatch != null) {
          dateQuery = dateMatch.group(0) ?? '';
        } else {
          final singleNumMatch = RegExp(r'ngay\s*(\d{1,2})').firstMatch(norm);
          if (singleNumMatch != null) {
            dateQuery = singleNumMatch.group(0) ?? '';
          }
        }
      }

      return _buildResult(
        intent: 'read_history_by_date',
        parameters: {'date_query': dateQuery},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.6 Mở Kênh theo dõi / Kênh nội dung
    if (_matchesPhrase(norm, [
      'kenh theo doi', 'mo kenh theo doi', 'vao kenh theo doi', 'xem kenh theo doi',
      'danh sach kenh theo doi', 'cac kenh theo doi', 'kenh yeu thich', 'mo kenh yeu thich',
      'vao kenh yeu thich', 'xem kenh yeu thich', 'kenh noi dung', 'mo kenh noi dung',
      'vao kenh noi dung', 'tab kenh noi dung', 'trang kenh noi dung', 'xem kenh noi dung',
      'kenh da theo doi', 'mo kenh da theo doi', 'cac kenh da theo doi',
      'danh sach kenh', 'mo danh sach kenh', 'xem danh sach kenh',
      'cac tac gia da theo doi', 'tac gia theo doi', 'mo tac gia theo doi',
    ])) {
      return _buildResult(
        intent: 'navigate',
        parameters: {'target': 'channel_tab'},
        speechResponse: 'Đã mở danh sách kênh nội dung theo dõi.',
        transcript: rawText,
      );
    }

    // 1.7 Mở Hồ sơ / Cài đặt / Trang cá nhân (CHỈ KHỚP LỆNH MỞ/CHUYỂN TRANG)
    if (_matchesExact(norm, [
      'mo ho so', 'mo tai khoan', 'xem tai khoan', 'xem ho so',
      'mo trang ca nhan', 'den trang ca nhan', 'mo cai dat', 'chuyen sang cai dat',
      'trang ca nhan', 'tab ca nhan', 'mo tab ca nhan',
    ])) {
      return _buildResult(
        intent: 'navigate',
        parameters: {'target': 'profile_tab'},
        speechResponse: 'Đã mở trang hồ sơ cá nhân.',
        transcript: rawText,
      );
    }

    // 1.7.1 Đọc thông tin tài khoản
    if (_matchesPhrase(norm, [
      'doc thong tin tai khoan', 'doc thong tin ca nhan', 'thong tin tai khoan',
      'thong tin ca nhan', 'doc ho so', 'thong tin tai khoan cua toi',
      'ho so cua toi', 'doc ten tai khoan', 'doc email tai khoan',
    ])) {
      return _buildResult(
        intent: 'read_account_info',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.7.2 Đổi tên tài khoản
    if (norm.startsWith('doi ten') || norm.startsWith('doi ten tai khoan') || norm.startsWith('doi ten nguoi dung')) {
      final match = RegExp(r'^(doi ten|doi ten tai khoan|doi ten nguoi dung)\s*(thanh)?\s*(.*)$').firstMatch(norm);
      if (match != null) {
        final normName = match.group(3)?.trim() ?? '';
        String rawName = '';
        if (normName.isNotEmpty) {
          final rawWords = rawText.trim().split(RegExp(r'\s+'));
          final thanhIdx = rawWords.indexWhere((w) => normalize(w) == 'thanh');
          if (thanhIdx >= 0 && thanhIdx < rawWords.length - 1) {
            rawName = rawWords.sublist(thanhIdx + 1).join(' ').trim();
          } else {
            final tenIdx = rawWords.indexWhere((w) => normalize(w) == 'ten');
            if (tenIdx >= 0 && tenIdx < rawWords.length - 1) {
              rawName = rawWords.sublist(tenIdx + 1).join(' ').trim();
            } else {
              rawName = normName;
            }
          }
        }
        return _buildResult(
          intent: 'rename_account',
          parameters: {'name': rawName.isNotEmpty ? rawName : normName},
          speechResponse: '',
          transcript: rawText,
        );
      }
    }

    // 1.7.3 Đăng xuất tài khoản
    if (_matchesPhrase(norm, [
      'dang xuat tai khoan', 'dang xuat', 'thoat tai khoan',
      'dang xuat khoi ung dung', 'thoat khoi ung dung', 'dang xuat nick',
    ])) {
      return _buildResult(
        intent: 'logout',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.8 Cài đặt ứng dụng: Bật / Tắt thông báo bài học & lộ trình, Giọng AI, Mic AI
    if (_matchesPhrase(norm, [
      'bat thong bao bai hoc va lo trinh', 'bat thong bao va lo trinh', 'bat phan hoi thong bao va lo trinh',
      'bat phan hoi thong bao', 'bat hoi thong bao va lo trinh', 'bat hoi thong bao',
      'bat thong bao bai hoc', 'bat thong bao lo trinh', 'bat thong bao',
      'mo thong bao va lo trinh', 'mo thong bao bai hoc va lo trinh', 'mo thong bao bai hoc',
      'mo thong bao lo trinh', 'mo thong bao ung dung', 'bat thong bao ung dung',
    ])) {
      return _buildResult(
        intent: 'adjust_setting',
        parameters: {'setting': 'notifications', 'value': true},
        speechResponse: 'Đã bật thông báo bài học và lộ trình.',
        transcript: rawText,
      );
    }
    if (_matchesPhrase(norm, [
      'tat thong bao bai hoc va lo trinh', 'tat thong bao va lo trinh', 'tat phan hoi thong bao va lo trinh',
      'tat phan hoi thong bao', 'tat hoi thong bao va lo trinh', 'tat hoi thong bao',
      'tat thong bao bai hoc', 'tat thong bao lo trinh', 'tat thong bao',
      'dong thong bao va lo trinh', 'dong thong bao bai hoc va lo trinh', 'dong thong bao bai hoc',
      'dong thong bao lo trinh', 'dong thong bao', 'dong thong bao ung dung', 'tat thong bao ung dung',
    ])) {
      return _buildResult(
        intent: 'adjust_setting',
        parameters: {'setting': 'notifications', 'value': false},
        speechResponse: 'Đã tắt thông báo bài học và lộ trình.',
        transcript: rawText,
      );
    }

    if (_matchesPhrase(norm, [
      'bat giong ai phan hoi', 'bat phan hoi bang giong ai', 'bat phan hoi giong ai', 'bat phan hoi giong',
      'bat giong ai', 'bat phan hoi ai', 'bat giong doc ai', 'bat giong noi ai',
      'mo phan hoi giong ai', 'mo phan hoi ai', 'mo giong ai', 'bat am thanh ai',
      'mo giong doc ai', 'mo giong noi ai', 'bat giong doc', 'bat giong noi',
    ])) {
      return _buildResult(
        intent: 'adjust_setting',
        parameters: {'setting': 'ai_voice', 'value': true},
        speechResponse: 'Đã bật phản hồi bằng giọng AI.',
        transcript: rawText,
      );
    }
    if (_matchesPhrase(norm, [
      'tat giong ai phan hoi', 'tat phan hoi bang giong ai', 'tat phan hoi giong ai', 'tat phan hoi giong',
      'tat giong ai', 'tat phan hoi ai', 'tat giong doc ai', 'tat giong noi ai',
      'dong phan hoi giong ai', 'dong phan hoi ai', 'dong giong ai', 'tat am thanh ai',
      'dong giong doc ai', 'dong giong noi ai', 'tat giong doc', 'tat giong noi',
    ])) {
      return _buildResult(
        intent: 'adjust_setting',
        parameters: {'setting': 'ai_voice', 'value': false},
        speechResponse: 'Đã tắt phản hồi bằng giọng AI.',
        transcript: rawText,
      );
    }

    if (_matchesPhrase(norm, [
      'bat nut mic ai', 'bat nut mic', 'bat mic noi', 'bat mic ai', 'bat mic',
      'mo nut mic ai', 'mo nut mic', 'mo mic ai', 'mo mic', 'mo mic noi',
    ])) {
      return _buildResult(
        intent: 'adjust_setting',
        parameters: {'setting': 'floating_mic', 'value': true},
        speechResponse: 'Đã bật nút Mic AI trên thanh điều hướng.',
        transcript: rawText,
      );
    }
    if (_matchesPhrase(norm, [
      'tat nut mic ai', 'tat nut mic', 'tat mic noi', 'tat mic ai', 'tat mic',
      'dong nut mic ai', 'dong nut mic', 'dong mic ai', 'dong mic', 'an nut mic', 'an mic',
    ])) {
      return _buildResult(
        intent: 'adjust_setting',
        parameters: {'setting': 'floating_mic', 'value': false},
        speechResponse: 'Đã tắt nút Mic AI trên thanh điều hướng.',
        transcript: rawText,
      );
    }

    // 1.8.1 Đọc tất cả thông báo chưa đọc
    if ((norm.contains('thong bao') || norm.contains('doc ')) && norm.contains('chua doc')) {
      return _buildResult(
        intent: 'read_unread_notifications',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.8.2 Đánh dấu tất cả thông báo thành đã đọc
    if (norm.contains('danh dau') && (norm.contains('da doc') || norm.contains('thong bao'))) {
      return _buildResult(
        intent: 'mark_all_notifications_read',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.8.3 Xóa tất cả thông báo
    if ((norm.startsWith('xoa ') || norm.contains('xoa tat ca') || norm.contains('xoa het') || norm.contains('xoa sach')) && norm.contains('thong bao')) {
      return _buildResult(
        intent: 'clear_all_notifications',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.8.4 Đọc thông báo thứ N / đầu tiên / thứ hai / thứ ba
    if (norm.contains('thong bao') &&
        (norm.startsWith('doc ') || norm.startsWith('xem ') || norm.contains('dau tien') || norm.contains('thu ') || norm.contains('so ')) &&
        RegExp(r'(dau tien|thu nhat|thu hai|thu ba|thu tu|thu nam|thu \d+|so \d+|\d+)').hasMatch(norm)) {
      final matchIndex = RegExp(r'(thong bao thu|thong bao so|thong bao)?\s*(\d+|dau tien|nhat|hai|ba|tu|nam)').firstMatch(norm);
      int idx = 0;
      if (matchIndex != null) {
        idx = _parseIndexFromWord(matchIndex.group(2) ?? '1');
      }
      return _buildResult(
        intent: 'read_notification_index',
        parameters: {'index': idx >= 0 ? idx : 0},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.8.5 Đọc danh sách thông báo
    if ((norm.startsWith('doc tat ca thong bao') || norm.startsWith('doc danh sach thong bao') || norm.startsWith('doc thong bao') || norm.contains('danh sach thong bao')) &&
        !norm.startsWith('bat ') && !norm.startsWith('tat ') && !norm.startsWith('mo ')) {
      return _buildResult(
        intent: 'read_notifications',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.9 Mở Trang Thông báo (CHỈ KHỚP KHI MỞ TRANG THÔNG BÁO, KHÔNG KHỚP BẬT/TẮT THÔNG BÁO HOẶC LỆNH ĐỌC/XÓA)
    if (!norm.startsWith('bat ') &&
        !norm.startsWith('tat ') &&
        !norm.startsWith('doc ') &&
        !norm.startsWith('xoa ') &&
        !norm.contains('danh dau') &&
        !norm.contains('lo trinh') &&
        !norm.contains('bai hoc') &&
        !norm.contains('va lo trinh') &&
        !norm.contains('phan hoi') &&
        !norm.contains('cai dat') &&
        (_matchesPhrase(norm, [
          'mo trang thong bao', 'vao trang thong bao', 'xem trang thong bao',
          'hop thu thong bao', 'mo hop thu', 'xem hop thu', 'danh sach thong bao',
          'mo danh sach thong bao', 'chuyen sang thong bao', 'chuyen den thong bao',
        ]) || _matchesExact(norm, ['mo thong bao', 'xem thong bao', 'hop thu', 'thong bao']))) {
      return _buildResult(
        intent: 'navigate',
        parameters: {'target': 'notification_tab'},
        speechResponse: 'Đã mở trang thông báo.',
        transcript: rawText,
      );
    }

    // 1.9 Mở Tìm kiếm
    if (_matchesExact(norm, ['mo tim kiem', 'tim kiem', 'trang tim kiem', 'tab tim kiem', 'mo search'])) {
      return _buildResult(
        intent: 'navigate',
        parameters: {'target': 'search_tab'},
        speechResponse: 'Đã mở trang tìm kiếm.',
        transcript: rawText,
      );
    }

    // =========================================================================
    // 1.10 QUẢN LÝ DANH SÁCH PHÁT (PLAYLIST)
    // =========================================================================

    // 1.10.1 Xóa 1 bài học khỏi danh sách phát (delete_playlist_item)
    if (norm.startsWith('xoa bai') ||
        norm.startsWith('xoa 1 bai') ||
        norm.startsWith('xoa mot bai') ||
        norm.startsWith('xoa audio') ||
        norm.startsWith('bo bai') ||
        norm.startsWith('bo 1 bai') ||
        norm.startsWith('bo audio') ||
        ((norm.startsWith('xoa ') || norm.startsWith('bo ')) && (norm.contains('khoi danh sach phat') || norm.contains('khoi playlist') || norm.contains('trong danh sach phat') || norm.contains('trong playlist')))) {
      
      final matchIndex = RegExp(r'(?:bai|audio)?\s*(?:thu|so)?\s*(\d+|nhat|hai|ba|tu|nam|cuoi|dau tien)').firstMatch(norm);
      int? idx;
      if (matchIndex != null) {
        idx = _parseIndexFromWord(matchIndex.group(1) ?? '1');
      }

      String lessonName = '';
      String playlistName = '';

      final itemMatch = RegExp(r'(?:xoa|bo)\s*(?:1 bai|mot bai|bai hoc|bai|audio)?\s*(.*?)(?:\s+(?:khoi|trong|o)\s+(?:danh sach phat|playlist)\s*(.*))?$').firstMatch(norm);
      if (itemMatch != null) {
        final rawItem = itemMatch.group(1)?.trim() ?? '';
        final rawPl = itemMatch.group(2)?.trim() ?? '';
        if (rawItem.isNotEmpty && !rawItem.startsWith('thu') && !rawItem.startsWith('so') && !RegExp(r'^\d+$').hasMatch(rawItem)) {
          lessonName = rawItem;
        }
        if (rawPl.isNotEmpty) {
          playlistName = rawPl;
        }
      }

      return _buildResult(
        intent: 'delete_playlist_item',
        parameters: {
          if (idx != null && idx >= 0) 'index': idx,
          if (lessonName.isNotEmpty) 'lesson_name': lessonName,
          if (playlistName.isNotEmpty) 'playlist_name': playlistName,
        },
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.10.2 Xóa cả Danh sách phát (delete_playlist)
    if (norm.startsWith('xoa danh sach phat') ||
        norm.startsWith('xoa playlist') ||
        norm.startsWith('huy danh sach phat') ||
        norm.startsWith('huy playlist') ||
        norm == 'xoa danh sach phat nay' ||
        norm == 'xoa playlist nay' ||
        norm == 'xoa danh sach phat hien tai' ||
        norm == 'xoa playlist hien tai' ||
        norm == 'xoa danh sach phat' ||
        norm == 'xoa playlist') {
      
      final matchIndex = RegExp(r'(?:danh sach phat|playlist)?\s*(?:thu|so)?\s*(\d+|nhat|hai|ba|tu|nam|cuoi|dau tien)').firstMatch(norm);
      int? idx;
      if (matchIndex != null) {
        idx = _parseIndexFromWord(matchIndex.group(1) ?? '1');
      }

      String playlistName = '';
      final plMatch = RegExp(r'^(?:xoa|huy)\s*(?:danh sach phat|playlist)\s*(.*)$').firstMatch(norm);
      if (plMatch != null) {
        final rawPl = plMatch.group(1)?.trim() ?? '';
        if (rawPl.isNotEmpty &&
            rawPl != 'nay' &&
            rawPl != 'hien tai' &&
            !rawPl.startsWith('thu') &&
            !rawPl.startsWith('so') &&
            !RegExp(r'^\d+$').hasMatch(rawPl)) {
          playlistName = rawPl;
        }
      }

      return _buildResult(
        intent: 'delete_playlist',
        parameters: {
          if (idx != null && idx >= 0) 'index': idx,
          if (playlistName.isNotEmpty) 'playlist_name': playlistName,
        },
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.10.3 Đọc tên các danh sách phát / Liệt kê danh sách phát (read_playlists)
    if (_matchesPhrase(norm, [
      'doc ten cac danh sach phat', 'doc cac danh sach phat', 'doc danh sach phat cua toi',
      'doc danh sach phat', 'doc ten danh sach phat', 'doc danh sach cac playlist',
      'doc cac playlist', 'doc ten playlist', 'doc playlist', 'liet ke danh sach phat',
      'liet ke cac danh sach phat', 'danh sach phat co nhung gi', 'co nhung danh sach phat nao',
      'toi co nhung danh sach phat nao', 'danh sach phat cua toi gom nhung gi', 'doc danh sach cac danh sach phat',
    ])) {
      return _buildResult(
        intent: 'read_playlists',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.10.4 Đọc các bài học trong danh sách phát (read_playlist_items)
    if (_matchesPhrase(norm, [
      'doc cac bai trong danh sach phat nay', 'doc cac bai co trong danh sach phat nay',
      'danh sach phat nay co nhung bai nao', 'doc bai hoc trong danh sach phat nay',
      'doc cac bai trong playlist nay', 'playlist nay co nhung bai nao',
      'doc danh sach bai hoc trong danh sach phat', 'doc cac bai trong playlist',
      'playlist nay co nhung bai gi', 'danh sach phat nay co nhung bai gi',
      'doc thong tin danh sach phat nay', 'doc thong tin playlist nay',
      'doc thong tin danh sach phat', 'doc thong tin playlist',
    ])) {
      String playlistName = '';
      final plMatch = RegExp(r'(?:trong|cua)\s*(?:danh sach phat|playlist)\s*(.*)$').firstMatch(norm);
      if (plMatch != null) {
        playlistName = plMatch.group(1)?.trim() ?? '';
      }
      return _buildResult(
        intent: 'read_playlist_items',
        parameters: {'playlist_name': playlistName},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.10.5 Tạo Danh sách phát mới (create_playlist)
    if (norm.startsWith('tao danh sach phat') ||
        norm.startsWith('tao playlist') ||
        norm.startsWith('them danh sach phat moi') ||
        norm.startsWith('tao danh sach phat moi') ||
        norm.startsWith('tao playlist moi')) {
      
      String plName = norm
          .replaceAll('tao danh sach phat moi', '')
          .replaceAll('tao danh sach phat', '')
          .replaceAll('them danh sach phat moi', '')
          .replaceAll('tao playlist moi', '')
          .replaceAll('tao playlist', '')
          .replaceAll('ten la', '')
          .replaceAll('co ten la', '')
          .replaceAll('co ten', '')
          .trim();

      return _buildResult(
        intent: 'create_playlist',
        parameters: {'name': plName},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.10.6 Mở Danh sách phát cụ thể theo Tên hoặc Số thứ tự (open_playlist)
    if ((norm.startsWith('mo danh sach phat') ||
         norm.startsWith('vao danh sach phat') ||
         norm.startsWith('xem danh sach phat') ||
         norm.startsWith('mo playlist') ||
         norm.startsWith('vao playlist') ||
         norm.startsWith('xem playlist')) &&
        (RegExp(r'(\d+|nhat|hai|ba|tu|nam|sau|bay|tam|chin|muoi|dau tien|yeu thich)').hasMatch(norm) || norm.split(' ').length > 4)) {
      
      final matchIndex = RegExp(r'(?:danh sach phat|playlist)?\s*(?:thu|so)?\s*(\d+|nhat|hai|ba|tu|nam|sau|bay|tam|chin|muoi|dau tien)').firstMatch(norm);
      int? idx;
      if (matchIndex != null) {
        idx = _parseIndexFromWord(matchIndex.group(1) ?? '1');
      }

      String plName = norm
          .replaceAll('mo danh sach phat', '')
          .replaceAll('vao danh sach phat', '')
          .replaceAll('xem danh sach phat', '')
          .replaceAll('mo playlist', '')
          .replaceAll('vao playlist', '')
          .replaceAll('xem playlist', '')
          .trim();

      return _buildResult(
        intent: 'open_playlist',
        parameters: {
          if (idx != null && idx >= 0) 'index': idx,
          if (plName.isNotEmpty) 'playlist_name': plName,
        },
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 1.10.7 Mở Tab / Màn hình Danh sách phát chung (navigate -> playlist_tab)
    if ((_matchesPhrase(norm, [
          'mo trang danh sach phat', 'vao trang danh sach phat', 'xem trang danh sach phat',
          'mo tab danh sach phat', 'vao tab danh sach phat', 'trang danh sach phat', 'tab danh sach phat',
          'mo trang playlist', 'vao trang playlist', 'trang playlist', 'tab playlist',
          'danh sach phat cua toi', 'cac danh sach phat',
        ]) ||
        _matchesExact(norm, ['mo danh sach phat', 'vao danh sach phat', 'xem danh sach phat', 'mo playlist', 'vao playlist', 'xem playlist', 'danh sach phat', 'playlist'])) &&
        !norm.contains('them') &&
        !norm.contains('luu') &&
        !norm.contains('tao') &&
        !norm.contains('xoa') &&
        !norm.contains('huy') &&
        !norm.contains('doc') &&
        !norm.contains('khoi')) {
      return _buildResult(
        intent: 'navigate',
        parameters: {'target': 'playlist_tab'},
        speechResponse: 'Đã mở danh sách phát của bạn.',
        transcript: rawText,
      );
    }

    // 1.10.8 Thêm / Lưu bài học vào danh sách phát (add_playlist)
    if (norm.startsWith('them ') ||
        norm.startsWith('luu ') ||
        norm.startsWith('an them') ||
        norm.startsWith('an luu') ||
        norm.startsWith('bam them') ||
        norm.startsWith('bam luu') ||
        norm == 'them' ||
        norm == 'luu' ||
        norm == 'an them' ||
        norm == 'an luu' ||
        norm == 'bam them' ||
        norm == 'bam luu' ||
        norm == 'them bai' ||
        norm == 'luu bai' ||
        norm == 'them bai nay' ||
        norm == 'luu bai nay' ||
        norm == 'them bai hoc' ||
        norm == 'luu bai hoc' ||
        norm == 'them audio' ||
        norm == 'luu audio' ||
        norm == 'them vao danh sach phat' ||
        norm == 'luu vao danh sach phat' ||
        norm == 'them vao playlist' ||
        norm == 'luu vao playlist' ||
        norm == 'them vao danh sach' ||
        norm == 'luu vao danh sach') {
      if (!norm.contains('tai khoan') && !norm.contains('ban be') && !norm.contains('thanh vien') && !norm.contains('yeu thich')) {
        String playlistName = '';
        final match = RegExp(r'^(?:them|luu|an them|an luu|bam them|bam luu)\s*(?:bai nay|bai hoc nay|bai|audio)?\s*(?:vao)?\s*(?:danh sach phat|playlist|danh sach)?\s*(.*)$').firstMatch(norm);
        if (match != null) {
          final normName = match.group(1)?.trim() ?? '';
          if (normName.isNotEmpty &&
              !normName.startsWith('bai') &&
              !normName.startsWith('audio') &&
              !normName.startsWith('vao') &&
              !normName.startsWith('nay')) {
            playlistName = normName;
          }
        }
        return _buildResult(
          intent: 'add_playlist',
          parameters: {'playlist_name': playlistName},
          speechResponse: '',
          transcript: rawText,
        );
      }
    }

    // 1.11 Mở Hướng dẫn sử dụng / Onboarding
    if (_matchesPhrase(norm, [
      'huong dan', 'mo huong dan', 'huong dan su dung', 'huong dan dung mic',
      'huong dan mic', 'huong dan giong noi', 'huong dan nguoi khiem thi',
      'xem huong dan', 'mo trang huong dan', 'huong dan app', 'cach dung app',
      'cach su dung', 'chi cach dung', 'huong dan thao tac', 'tro giup',
      'huong dan tap', 'mo huong dan su dung',
    ]) || _matchesExact(norm, ['huong dan', 'tro giup', 'cach dung', 'mo huong dan'])) {
      return _buildResult(
        intent: 'navigate',
        parameters: {'target': 'onboarding'},
        speechResponse: 'Đang mở giao diện hướng dẫn sử dụng ứng dụng.',
        transcript: rawText,
      );
    }

    // 1.12 Quay lại / Trở về trước / Đóng trang
    if (_matchesPhrase(norm, [
      'quay lai', 'tro ve', 'quay ra', 'tro lai', 'dong lai',
      'dong man hinh', 'dong trang', 'thoat trang', 'quay ve truoc',
      'lui lai', 'quay lai trang truoc', 'tro ve truoc', 'quay ve',
      'dong tab',
    ]) || _matchesExact(norm, ['quay lai', 'tro ve', 'dong', 'quay ra', 'lui'])) {
      return _buildResult(
        intent: 'go_back',
        parameters: {'target': 'back'},
        speechResponse: 'Đã quay về giao diện trước.',
        transcript: rawText,
      );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 2. ĐIỀU KHIỂN PHÁT AUDIO / VIDEO BÀI HỌC (PLAYBACK CONTROLS)
    // ─────────────────────────────────────────────────────────────────────────

    // 2.0 Phát tiếp bài học / video gần nhất (Tiếp tục nghe / Continue Listening)
    if (_matchesPhrase(norm, [
      'mo video gan nhat', 'nghe video gan nhat', 'phat video gan nhat',
      'mo video vua nghe', 'mo video dang nghe do', 'mo video dang nghe',
      'nghe tiep video', 'phat tiep video', 'tiep tuc phat video', 'tiep tuc nghe video',
      'mo bai gan nhat', 'nghe bai gan nhat', 'phat bai gan nhat',
      'mo audio gan nhat', 'nghe audio gan nhat', 'phat audio gan nhat',
      'mo bai vua nghe', 'nghe bai vua nghe', 'phat bai vua nghe',
      'mo bai dang nghe do', 'mo bai nghe do', 'nghe tiep bai nghe do',
      'mo audio vua nghe', 'mo audio dang nghe do', 'nghe tiep audio',
      'bai vua nghe', 'video vua nghe', 'audio vua nghe', 'bai gan nhat', 'video gan nhat',
      'mo gan nhat', 'nghe gan nhat', 'phat gan nhat',
      'tiep tuc nghe', 'tiep tuc phat',
    ]) || _matchesExact(norm, [
      'nghe tiep', 'phat tiep', 'tiep tuc', 'bai gan nhat', 'video gan nhat',
      'mo gan nhat', 'nghe gan nhat', 'phat gan nhat', 'mo video gan nhat',
    ])) {
      return _buildResult(
        intent: 'play_continue_listening',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // 2.0.1 Mở bài học / video theo số thứ tự (ví dụ: "mở bài số 1", "mở video 2")
    final playIndexMatch = RegExp(
      r'^(?:mo|nghe|phat|bat)\s*(?:bai|bai hoc|video|audio|clip|tap)?\s*(?:so|thu)?\s*(\d+|nhat|hai|ba|tu|bon|nam|sau|bay|tam|chin|muoi|dau tien)$',
    ).firstMatch(norm);
    if (playIndexMatch != null) {
      final indexWord = playIndexMatch.group(1) ?? '1';
      final idx = _parseIndexFromWord(indexWord);
      return _buildResult(
        intent: 'play_index',
        parameters: {'index': idx},
        speechResponse: 'Đang mở phát bài số ${idx + 1}.',
        transcript: rawText,
      );
    }

    // 2.1 Tạm dừng phát
    if (_matchesPhrase(norm, [
      'tam dung', 'dung lai', 'tat nhac', 'ngung phat', 'dung phat', 'tam ngung',
    ]) || _matchesExact(norm, ['pause', 'dung', 'tat', 'ngung'])) {
      return _buildResult(
        intent: 'control_player',
        parameters: {'action': 'pause'},
        speechResponse: 'Đã tạm dừng bài học.',
        transcript: rawText,
      );
    }

    // 2.2 Tiếp tục phát / Bật nhạc
    if (_matchesPhrase(norm, [
      'tiep tuc', 'phat tiep', 'tiep tuc phat', 'bat nhac', 'mo tiep', 'nghe tiep',
      'phat lai', 'mo lai', 'nghe lai',
    ]) || _matchesExact(norm, ['play', 'bat', 'mo', 'tiep'])) {
      return _buildResult(
        intent: 'control_player',
        parameters: {'action': 'play'},
        speechResponse: 'Đang phát tiếp bài học.',
        transcript: rawText,
      );
    }

    // 2.3 Bài tiếp theo / Chuyển bài
    if (_matchesPhrase(norm, [
      'bai tiep theo', 'bai sau', 'chuyen bai', 'bai ke tiep', 'mo bai tiep theo',
      'mo bai sau', 'sang bai sau', 'qua bai', 'doi bai', 'sang bai khac',
    ]) || _matchesExact(norm, ['next', 'chuyen bai', 'bai sau', 'tiep theo'])) {
      return _buildResult(
        intent: 'control_player',
        parameters: {'action': 'next'},
        speechResponse: 'Đang chuyển sang bài tiếp theo.',
        transcript: rawText,
      );
    }

    // 2.4 Quay lại bài trước
    if (_matchesPhrase(norm, [
      'bai truoc', 'bai truoc do', 'quay lai bai truoc', 'tro ve bai truoc',
      'mo bai truoc', 'lui ve bai truoc', 'quay ve bai truoc',
    ]) || _matchesExact(norm, ['previous', 'bai truoc', 'lui ve'])) {
      return _buildResult(
        intent: 'control_player',
        parameters: {'action': 'previous'},
        speechResponse: 'Đang quay lại bài học trước.',
        transcript: rawText,
      );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 3. CUỘN TRANG & XÓA TÌM KIẾM CƠ BẢN
    // ─────────────────────────────────────────────────────────────────────────

    // 3.1 Cuộn xuống
    if (_matchesPhrase(norm, [
      'cuon xuong', 'keo xuong', 'luot xuong', 'truot xuong', 'cuon xuong duoi',
    ]) || _matchesExact(norm, ['cuon xuong', 'keo xuong', 'xuong duoi'])) {
      return _buildResult(
        intent: 'scroll_down',
        parameters: {},
        speechResponse: 'Đã cuộn xuống dưới.',
        transcript: rawText,
      );
    }

    // 3.2 Cuộn lên
    if (_matchesPhrase(norm, [
      'cuon len', 'keo len', 'luot len', 'truot len', 'cuon len tren',
    ]) || _matchesExact(norm, ['cuon len', 'keo len', 'len tren'])) {
      return _buildResult(
        intent: 'scroll_up',
        parameters: {},
        speechResponse: 'Đã cuộn lên trên.',
        transcript: rawText,
      );
    }

    // 3.3 Về đầu trang
    if (_matchesPhrase(norm, [
      've dau trang', 'len dau trang', 'dau trang', 'cuon len dau trang',
    ])) {
      return _buildResult(
        intent: 'scroll_top',
        parameters: {},
        speechResponse: 'Đã cuộn về đầu trang.',
        transcript: rawText,
      );
    }

    // 3.4 Xóa từ khóa tìm kiếm
    if (_matchesPhrase(norm, [
      'xoa tim kiem', 'huy tim kiem', 'xoa tu khoa', 'bo tim kiem',
    ])) {
      return _buildResult(
        intent: 'clear_search',
        parameters: {},
        speechResponse: 'Đã xóa từ khóa tìm kiếm.',
        transcript: rawText,
      );
    }

    // Tất cả các lệnh khác (tua thời gian, đổi tốc độ, tìm kiếm chi tiết, soạn/quản lý bình luận, trắc nghiệm, hỏi đáp, v.v.)
    // sẽ trả về null để chuyển sang Gemini AI Agent Server xử lý.
    return null;
  }

  static bool _matchesPhrase(String text, List<String> phrases) {
    for (final phrase in phrases) {
      if (text.contains(phrase)) return true;
    }
    return false;
  }

  static bool _matchesExact(String text, List<String> exacts) {
    for (final exact in exacts) {
      if (text == exact) return true;
    }
    return false;
  }

  static VoiceAssistantResult _buildResult({
    required String intent,
    required Map<String, dynamic> parameters,
    required String speechResponse,
    required String transcript,
  }) {
    return VoiceAssistantResult(
      intent: intent,
      parameters: parameters,
      speechResponse: speechResponse,
      userTranscript: transcript,
    );
  }

  static int _parseIndexFromWord(String word) {
    final w = word.trim().toLowerCase();
    final n = int.tryParse(w);
    if (n != null) return n - 1;
    switch (w) {
      case 'nhat':
      case 'dau':
      case 'dau tien':
        return 0;
      case 'hai':
      case 'nhi':
        return 1;
      case 'ba':
        return 2;
      case 'tu':
      case 'bon':
        return 3;
      case 'nam':
        return 4;
      default:
        return 0;
    }
  }

  static int _parse1BasedIndexFromWord(String word) {
    final w = word.trim().toLowerCase();
    final n = int.tryParse(w);
    if (n != null) return n;
    switch (w) {
      case 'nhat':
      case 'dau':
      case 'dau tien':
        return 1;
      case 'hai':
      case 'nhi':
        return 2;
      case 'ba':
        return 3;
      case 'tu':
      case 'bon':
        return 4;
      case 'nam':
        return 5;
      case 'sau':
        return 6;
      case 'bay':
        return 7;
      default:
        return 1;
    }
  }
}
