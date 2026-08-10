import 'package:flutter/foundation.dart';
import '../core/services/voice_command_service.dart';
import 'app_context_collector.dart';

/// Bộ xử lý phân tích và khớp luật lệnh giọng nói ngoại tuyến siêu tốc (Edge / On-Device Rule Matcher).
///
/// Xử lý ngay lập tức trên máy các câu lệnh phổ biến (tìm kiếm, mở tab, điều khiển phát audio, phát lại bài cũ,
/// tua, tăng/giảm tốc độ, chọn đáp án trắc nghiệm, kênh theo dõi, bình luận, gợi ý, playlist) với độ trễ <1ms.
/// Nếu câu nói mang tính phức tạp, hỏi đáp (QA) hoặc cần hiểu ngữ cảnh sâu thì trả về `null` để gửi sang LLM.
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

  /// Khớp câu lệnh văn bản với các luật cứng trên máy.
  /// Trả về [VoiceAssistantResult] nếu khớp luật, hoặc `null` nếu cần gửi lên Gemini LLM.
  static VoiceAssistantResult? match(
    String rawText, {
    Map<String, dynamic>? contextPayload,
  }) {
    final norm = normalize(rawText);
    if (norm.isEmpty) return null;

    debugPrint('⚡ [LocalVoiceRuleMatcher] Evaluating: "$norm" (raw: "$rawText")');

    // ─────────────────────────────────────────────────────────────────────────
    // 0. TÌM KIẾM BÀI HỌC (SEARCH INTENT - ƯU TIÊN HÀNG ĐẦU ĐỂ KHÔNG BỊ TRÙNG TỪ CỦA LUẬT KHÁC)
    // ─────────────────────────────────────────────────────────────────────────

    final searchMatch = RegExp(
      r'^(toi muon tim kiem|toi muon tim|tim kiem cho toi|tim cho toi|tim kiem giup toi|tim giup toi|tim kiem bai hoc|tim kiem bai|tim kiem audio|tim kiem|tim bai hoc|tim bai|tim audio|tra cuu|search|tim)\s+(.+)$',
    ).firstMatch(norm);

    if (searchMatch != null) {
      final matchedPrefix = searchMatch.group(1)!;
      final normQuery = searchMatch.group(2)?.trim() ?? '';

      // Bóc tách query nguyên bản có dấu tiếng Việt từ câu nói gốc của người dùng
      final prefixWordCount = matchedPrefix.trim().split(RegExp(r'\s+')).length;
      final rawWords = rawText.trim().split(RegExp(r'\s+'));
      String rawQuery = '';
      if (rawWords.length > prefixWordCount) {
        rawQuery = rawWords.sublist(prefixWordCount).join(' ').trim();
      } else {
        rawQuery = normQuery;
      }

      // Loại trừ các trường hợp tìm kiếm từ khóa hệ thống tab (ví dụ: 'tìm kiếm chủ đề', 'tìm cài đặt')
      if (normQuery.isNotEmpty &&
          ![
            'chu de',
            'cong dong',
            'yeu thich',
            'lich su',
            'cai dat',
            'thong bao',
            'ho so',
            'tai khoan',
          ].contains(normQuery)) {
        final displayQuery = rawQuery.isNotEmpty ? rawQuery : normQuery;
        return _buildResult(
          intent: 'search',
          parameters: {'query': displayQuery},
          speechResponse: 'Đang tìm kiếm bài học "$displayQuery".',
          transcript: rawText,
        );
      }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 1. ĐIỀU HƯỚNG TAB CHÍNH VÀ MÀN HÌNH HỆ THỐNG
    // ─────────────────────────────────────────────────────────────────────────

    // 1.1 Về Trang chủ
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

    // 1.2 Mở Cộng đồng
    if (_matchesPhrase(norm, [
      'cong dong', 'mo cong dong', 'vao cong dong', 'chuyen den cong dong',
      'chuyen sang cong dong', 'tab cong dong', 'trang cong dong',
      'kham pha cong dong', 'hoi vien', 'mo hoi vien', 'vao hoi vien',
    ]) || _matchesExact(norm, ['mo cong', 'vao cong', 'sang cong', 'cong dong'])) {
      return _buildResult(
        intent: 'navigate',
        parameters: {'target': 'community_tab'},
        speechResponse: 'Đã chuyển đến trang cộng đồng.',
        transcript: rawText,
      );
    }

    // 1.3 Mở Danh sách Yêu thích
    if (_matchesPhrase(norm, [
      'yeu thich', 'mo yeu thich', 'vao yeu thich', 'danh sach yeu thich',
      'bai hoc yeu thich', 'tab yeu thich', 'bai da thich', 'mo danh sach yeu thich',
      'chuyen den yeu thich', 'xem yeu thich',
    ]) || _matchesExact(norm, ['mo yeu', 'vao yeu', 'danh sach yeu', 'yeu thich'])) {
      return _buildResult(
        intent: 'navigate',
        parameters: {'target': 'favorite_tab'},
        speechResponse: 'Đã chuyển đến danh sách yêu thích.',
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

    // 1.5 Mở Lịch sử nghe
    if (_matchesPhrase(norm, [
      'lich su', 'lich su nghe', 'mo lich su', 'xem lich su',
      'nhat ky nghe', 'mo nhat ky nghe', 'cac bai da nghe', 'bai da nghe',
      'chuyen den lich su',
    ]) || _matchesExact(norm, ['mo lich', 'xem lich', 'lich su'])) {
      return _buildResult(
        intent: 'navigate',
        parameters: {'target': 'history_tab'},
        speechResponse: 'Đã mở trang lịch sử nghe.',
        transcript: rawText,
      );
    }

    // 1.6 Mở Thông báo
    if (_matchesPhrase(norm, [
      'thong bao', 'mo thong bao', 'xem thong bao', 'hop thu thong bao',
      'danh sach thong bao',
    ])) {
      return _buildResult(
        intent: 'navigate',
        parameters: {'target': 'notification_tab'},
        speechResponse: 'Đã mở trang thông báo.',
        transcript: rawText,
      );
    }

    // 1.7 Mở Hồ sơ / Tài khoản cá nhân
    if (_matchesPhrase(norm, [
      'ho so', 'tai khoan', 'trang ca nhan', 'thong tin ca nhan',
      'mo ho so', 'mo tai khoan', 'xem tai khoan', 'xem ho so',
      'mo trang ca nhan',
    ])) {
      return _buildResult(
        intent: 'navigate',
        parameters: {'target': 'profile_tab'},
        speechResponse: 'Đã mở trang hồ sơ cá nhân.',
        transcript: rawText,
      );
    }

    // 1.8 Quay lại / Trở về trước / Đóng trang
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

    // 1.9 Mở Kênh theo dõi / Kênh nội dung / Kênh yêu thích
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

    // 1.10 Mở Danh sách phát (Playlist)
    if (_matchesPhrase(norm, [
      'danh sach phat', 'mo danh sach phat', 'vao danh sach phat', 'xem danh sach phat',
      'danh sach phat cua toi', 'cac danh sach phat', 'playlist', 'mo playlist',
      'xem playlist', 'vao playlist',
    ])) {
      return _buildResult(
        intent: 'navigate',
        parameters: {'target': 'playlist_tab'},
        speechResponse: 'Đã mở danh sách phát của bạn.',
        transcript: rawText,
      );
    }

    // 1.11 Mở Bình luận bài học (Comments Tab / Screen)
    if (_matchesPhrase(norm, [
      'mo binh luan', 'xem binh luan', 'doc binh luan', 'phan binh luan',
      'muc binh luan', 'viet binh luan', 'danh sach binh luan', 'tab binh luan',
    ])) {
      return _buildResult(
        intent: 'switch_audio_tab',
        parameters: {'tab': '0'},
        speechResponse: 'Đã chuyển sang tab bình luận bài học.',
        transcript: rawText,
      );
    }

    // 1.12 Mở Bài học liên quan / Gợi ý (Related Audios)
    if (_matchesPhrase(norm, [
      'mo bai hoc lien quan', 'bai hoc lien quan', 'cac bai lien quan', 'audio lien quan',
      'bai goi y', 'audio goi y', 'danh sach lien quan', 'danh sach goi y',
      'mo audio lien quan', 'tab lien quan', 'tab goi y',
    ])) {
      return _buildResult(
        intent: 'switch_audio_tab',
        parameters: {'tab': '1'},
        speechResponse: 'Đã chuyển sang tab audio gợi ý liên quan.',
        transcript: rawText,
      );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 2. ĐIỀU KHIỂN PHÁT AUDIO (PLAYBACK CONTROLS) & NGHE LẠI AUDIO CŨ
    // ─────────────────────────────────────────────────────────────────────────

    // 2.1 Phát bài học / bài hát / video tiếp theo / Mở audio tiếp theo / Chuyển bài sau (Ưu tiên kiểm tra trước Play thông thường)
    if (_matchesPhrase(norm, [
      'mo audio tiep theo', 'phat audio tiep theo', 'bat audio tiep theo', 'nghe audio tiep theo',
      'mo video tiep theo', 'phat video tiep theo', 'bat video tiep theo', 'nghe video tiep theo', 'xem video tiep theo',
      'mo bai hat tiep theo', 'phat bai hat tiep theo', 'bat bai hat tiep theo', 'nghe bai hat tiep theo',
      'mo audio ke tiep', 'phat audio ke tiep', 'bat audio ke tiep', 'nghe audio ke tiep',
      'mo video ke tiep', 'phat video ke tiep', 'bat video ke tiep', 'xem video ke tiep',
      'mo bai hat ke tiep', 'phat bai hat ke tiep', 'bat bai hat ke tiep',
      'mo audio sau', 'phat audio sau', 'bat audio sau', 'nghe audio sau',
      'mo video sau', 'phat video sau', 'xem video sau', 'mo bai hat sau', 'phat bai hat sau',
      'mo bai tiep theo', 'phat bai tiep theo', 'bat bai tiep theo', 'nghe bai tiep theo', 'chuyen bai tiep theo',
      'mo bai ke tiep', 'phat bai ke tiep', 'bat bai ke tiep', 'nghe bai ke tiep', 'chuyen bai ke tiep',
      'mo bai sau', 'phat bai sau', 'bat bai sau', 'nghe bai sau', 'chuyen bai sau',
      'mo bai hoc tiep theo', 'phat bai hoc tiep theo', 'bat bai hoc tiep theo', 'nghe bai hoc tiep theo',
      'chuyen sang bai tiep theo', 'chuyen sang bai ke tiep', 'chuyen sang bai sau',
      'chuyen bai hat tiep theo', 'chuyen video tiep theo', 'chuyen bai hat', 'chuyen video',
      'chuyen bai', 'doi bai', 'qua bai', 'sang bai tiep theo', 'sang bai sau', 'sang bai khac',
      'bai tiep theo', 'bai ke tiep', 'bai tiep', 'bai sau', 'bai ke', 'bai khac',
      'audio tiep theo', 'audio ke tiep', 'audio sau',
      'video tiep theo', 'video ke tiep', 'video sau',
      'bai hat tiep theo', 'bai hat ke tiep', 'bai hat sau',
    ]) || _matchesExact(norm, ['next', 'tiep', 'ke tiep', 'bai tiep', 'chuyen bai'])) {
      return _buildResult(
        intent: 'control_player',
        parameters: {'action': 'next'},
        speechResponse: 'Đang chuyển sang bài tiếp theo.',
        transcript: rawText,
      );
    }

    // 2.2 Phát bài trước / Quay lại bài trước (Bài học / Bài hát / Video)
    if (_matchesPhrase(norm, [
      'phat bai hoc truoc', 'bat bai hoc truoc', 'nghe bai hoc truoc', 'mo bai hoc truoc',
      'phat bai truoc', 'bat bai truoc', 'nghe bai truoc', 'mo bai truoc', 'chuyen ve bai truoc',
      'phat audio truoc', 'bat audio truoc', 'nghe audio truoc', 'mo audio truoc',
      'phat video truoc', 'bat video truoc', 'nghe video truoc', 'mo video truoc', 'xem video truoc',
      'phat bai hat truoc', 'bat bai hat truoc', 'nghe bai hat truoc', 'mo bai hat truoc',
      'quay lai bai truoc', 'nghe lai bai truoc', 'lui ve bai truoc', 'tro ve bai truoc',
      'quay lai video truoc', 'quay lai bai hat truoc',
      'chuyen sang bai truoc',
      'bai truoc do', 'nghe lai bai truoc do', 'bai o truoc', 'bai truoc day',
      'bai truoc', 'audio truoc', 'video truoc', 'bai hat truoc',
    ]) || _matchesExact(norm, ['previous', 'bai truoc', 'lui ve'])) {
      return _buildResult(
        intent: 'control_player',
        parameters: {'action': 'previous'},
        speechResponse: 'Đang quay lại bài học trước.',
        transcript: rawText,
      );
    }

    // 2.3 Mở lại / Phát lại bài audio, bài hát, video vừa nghe gần nhất (Lịch sử nghe)
    final historyRecentRegex = RegExp(
      r'^(toi muon |cho toi |giup toi |hay |vui long )?(mo lai|phat lai|nghe lai|bat lai|xem lai|mo|phat|nghe|xem)\s+(bai hoc|bai audio|audio|bai hat|video|bai|clip)\s+(toi da nghe|toi da xem|da nghe|da xem|cu|vua nghe|vua xem|vua phat|gan nhat|vua roi)$',
    );
    if (historyRecentRegex.hasMatch(norm) ||
        _matchesPhrase(norm, [
          // Mở bài hát tôi đã nghe / Video tôi đã nghe / Video đã xem
          'toi muon mo bai hat toi da nghe', 'toi muon nghe bai hat toi da nghe', 'toi muon phat bai hat toi da nghe',
          'toi muon mo video toi da nghe', 'toi muon nghe video toi da nghe', 'toi muon xem video toi da xem',
          'toi muon mo lai bai hat da nghe', 'toi muon nghe lai bai hat da nghe', 'toi muon phat lai bai hat da nghe',
          'toi muon mo lai video da xem', 'toi muon xem lai video da xem', 'toi muon mo lai video da nghe',
          'toi muon mo lai bai hoc da nghe', 'toi muon nghe lai bai hoc da nghe', 'toi muon phat lai bai hoc da nghe',
          'toi muon mo lai bai da nghe', 'toi muon nghe lai bai da nghe', 'toi muon phat lai bai da nghe',
          'toi muon nghe lai bai audio', 'toi muon nghe lai audio', 'toi muon nghe lai bai cu',
          'mo bai hat toi da nghe', 'nghe bai hat toi da nghe', 'phat bai hat toi da nghe', 'bat bai hat toi da nghe',
          'mo video toi da nghe', 'nghe video toi da nghe', 'phat video toi da nghe', 'xem video toi da xem', 'mo video toi da xem',
          'mo bai hat da nghe', 'nghe bai hat da nghe', 'phat bai hat da nghe', 'bat bai hat da nghe',
          'mo video da nghe', 'nghe video da nghe', 'phat video da nghe', 'xem video da xem', 'mo video da xem',
          'mo lai bai hat da nghe', 'nghe lai bai hat da nghe', 'phat lai bai hat da nghe', 'bat lai bai hat da nghe',
          'mo lai video da nghe', 'nghe lai video da nghe', 'phat lai video da nghe', 'xem lai video da xem',
          'mo lai bai hoc da nghe', 'nghe lai bai hoc da nghe', 'phat lai bai hoc da nghe', 'bat lai bai hoc da nghe',
          'mo lai bai da nghe', 'nghe lai bai da nghe', 'phat lai bai da nghe', 'bat lai bai da nghe',
          'mo lai audio da nghe', 'nghe lai audio da nghe', 'phat lai audio da nghe',
          'nghe lai bai audio', 'mo lai bai audio', 'phat lai bai audio', 'bat lai bai audio',
          'nghe lai audio', 'mo lai audio', 'phat lai audio', 'bat lai audio',
          'nghe lai bai hat', 'mo lai bai hat', 'phat lai bai hat', 'bat lai bai hat',
          'nghe lai video', 'mo lai video', 'phat lai video', 'xem lai video',
          'nghe lai bai vua phat', 'mo lai bai vua phat', 'phat lai bai vua phat', 'bat lai bai vua phat',
          'nghe lai bai vua nghe', 'mo lai bai vua nghe', 'phat lai bai vua nghe', 'bat lai bai vua nghe',
          'nghe lai audio vua phat', 'mo lai audio vua phat', 'phat lai audio vua phat',
          'nghe lai audio vua nghe', 'mo lai audio vua nghe', 'phat lai audio vua nghe',
          'nghe lai video vua xem', 'mo video vua xem', 'xem lai video vua xem',
          'nghe lai bai hat vua nghe', 'mo bai hat vua nghe', 'phat bai hat vua nghe',
          'nghe lai bai gan nhat', 'mo lai bai gan nhat', 'phat lai bai gan nhat',
          'nghe lai video gan nhat', 'mo lai video gan nhat', 'nghe lai bai hat gan nhat',
          'nghe lai bai cu', 'mo lai bai cu', 'phat lai bai cu', 'bat lai bai cu',
          'nghe lai audio cu', 'mo lai audio cu', 'phat lai audio cu',
          'nghe lai video cu', 'mo video cu', 'phat video cu', 'xem video cu',
          'nghe lai bai hat cu', 'mo bai hat cu', 'phat bai hat cu',
          'nghe lai bai vua roi', 'mo lai bai vua roi', 'phat lai bai vua roi',
          'mo bai vua nghe', 'phat bai vua nghe', 'nghe bai vua nghe',
          'phat bai hoc cu', 'bat bai hoc cu', 'nghe bai hoc cu', 'mo bai hoc cu',
          'phat bai cu', 'bat bai cu', 'nghe bai cu', 'mo bai cu',
          'quay lai bai cu', 'nghe lai bai cu', 'lui ve bai cu', 'tro ve bai cu',
          'bai cu', 'audio cu', 'video cu', 'bai hat cu',
          'bai da nghe', 'audio da nghe', 'video da nghe', 'video da xem', 'bai hat da nghe',
        ]) ||
        _matchesExact(norm, ['bai cu', 'audio cu', 'video cu', 'bai hat cu', 'bai da nghe', 'audio da nghe', 'video da nghe', 'video da xem', 'bai hat da nghe'])) {
      return _buildResult(
        intent: 'play_recent_history',
        parameters: {'index': 0},
        speechResponse: 'Đang mở lại bài audio bạn nghe gần nhất.',
        transcript: rawText,
      );
    }

    // 2.4 Phát lại từ đầu bài học / bài hát / video hiện tại (Seek to 0s)
    if (_matchesPhrase(norm, [
      'phat lai tu dau', 'nghe lai tu dau', 'bat lai tu dau', 'mo lai tu dau', 'xem lai tu dau',
      'phat lai video tu dau', 'xem lai video tu dau', 'phat lai bai hat tu dau', 'nghe lai bai hat tu dau',
      'tua ve dau', 'tua ve dau bai', 'quay ve dau bai', 'quay ve tu dau',
      'tu dau bai', 've dau bai', 'tua ve 0 giay', 'tu dau video', 'tu dau bai hat',
    ]) || _matchesExact(norm, ['tu dau', 've dau'])) {
      return _buildResult(
        intent: 'control_player',
        parameters: {'action': 'seek', 'value': 0},
        speechResponse: 'Đã tua về đầu bài học.',
        transcript: rawText,
      );
    }

    // 2.5 Phát / Bật / Mở bài học / bài hát / video
    if (_matchesPhrase(norm, [
      'phat bai hoc nay', 'bat bai hoc nay', 'nghe bai hoc nay', 'mo bai hoc nay',
      'phat bai nay', 'bat bai nay', 'nghe bai nay', 'mo bai nay',
      'phat video nay', 'bat video nay', 'xem video nay', 'mo video nay',
      'phat bai hat nay', 'bat bai hat nay', 'nghe bai hat nay', 'mo bai hat nay',
      'phat tiep', 'nghe tiep', 'tiep tuc phat', 'tiep tuc nghe', 'tiep tuc xem', 'tiep tuc',
      'bat audio', 'phat audio', 'mo audio', 'chay audio',
      'bat video', 'phat video', 'mo video', 'xem video', 'chay video',
      'bat bai hat', 'phat bai hat', 'mo bai hat', 'nghe bai hat', 'chay bai hat',
      'bat nhac', 'phat nhac', 'mo nhac', 'nghe nhac',
      'bat len', 'phat len', 'chay tiep',
    ]) || _matchesExact(norm, ['phat', 'bat', 'play', 'resume', 'nghe tiep', 'chay', 'mo video', 'phat video', 'xem video', 'mo bai hat', 'phat bai hat'])) {
      return _buildResult(
        intent: 'control_player',
        parameters: {'action': 'play'},
        speechResponse: 'Đang phát bài học.',
        transcript: rawText,
      );
    }

    // 2.6 Tạm dừng / Dừng phát bài học / video / bài hát
    if (_matchesPhrase(norm, [
      'tam dung bai hoc', 'dung bai hoc', 'ngung bai hoc', 'tat bai hoc',
      'tam dung bai nay', 'dung bai nay', 'ngung bai nay', 'tat bai nay',
      'tam dung audio', 'dung audio', 'ngung audio', 'tat audio',
      'tam dung video', 'dung video', 'ngung video', 'tat video',
      'tam dung bai hat', 'dung bai hat', 'ngung bai hat', 'tat bai hat',
      'tam dung', 'dung lai', 'dung phat', 'ngung phat',
      'dung nghe', 'nghi nghe', 'thoi nghe', 'tat nhac', 'dung video',
    ]) || _matchesExact(norm, ['dung', 'ngung', 'pause', 'stop', 'tat'])) {
      return _buildResult(
        intent: 'control_player',
        parameters: {'action': 'pause'},
        speechResponse: 'Đã tạm dừng bài học.',
        transcript: rawText,
      );
    }

    // 2.3.1 Mở bài cũ theo số thứ tự trong lịch sử (ví dụ: mở bài cũ số 2, mở bài hát cũ số 3, mở video cũ số 1)
    final historyIndexMatch = RegExp(
      r'^(nghe lai|mo lai|phat lai|xem lai|mo|xem)\s+(bai cu|bai lich su|audio cu|video cu|bai hat cu)\s*(so)?\s*([0-9]+)$',
    ).firstMatch(norm);
    if (historyIndexMatch != null) {
      final numStr = historyIndexMatch.group(4);
      final numVal = int.tryParse(numStr ?? '1') ?? 1;
      if (numVal >= 1) {
        return _buildResult(
          intent: 'play_history_index',
          parameters: {'index': numVal - 1},
          speechResponse: 'Đang mở lại bài học số $numVal trong lịch sử nghe.',
          transcript: rawText,
        );
      }
    }

    // 2.6 Tua tới (Seek Forward)
    final forwardMatch = RegExp(
      r'(tua toi|tua nhanh|tien len|tua qua|nhanh len)\s*([0-9]+)?\s*(giay|s)?',
    ).firstMatch(norm);
    if (forwardMatch != null) {
      final secsStr = forwardMatch.group(2);
      final secs = secsStr != null ? (int.tryParse(secsStr) ?? 10) : 10;
      return _buildResult(
        intent: 'control_player',
        parameters: {'action': 'forward', 'value': secs},
        speechResponse: 'Đã tua tới $secs giây.',
        transcript: rawText,
      );
    }

    // 2.7 Tua lùi (Seek Backward)
    final rewindMatch = RegExp(
      r'(tua lui|lui lai|tua lai|quay lai|lui ve)\s*([0-9]+)?\s*(giay|s)?',
    ).firstMatch(norm);
    if (rewindMatch != null) {
      final secsStr = rewindMatch.group(2);
      final secs = secsStr != null ? (int.tryParse(secsStr) ?? 10) : 10;
      return _buildResult(
        intent: 'control_player',
        parameters: {'action': 'rewind', 'value': secs},
        speechResponse: 'Đã tua lùi $secs giây.',
        transcript: rawText,
      );
    }

    // 2.8 Chỉnh tốc độ phát (Playback Speed)
    final speedMatch = RegExp(
      r'(toc do|phat toc do)\s*([0-9]+(\.[0-9]+)?)\s*x?',
    ).firstMatch(norm);
    if (speedMatch != null) {
      final spdStr = speedMatch.group(2);
      final spd = double.tryParse(spdStr ?? '1.0') ?? 1.0;
      const validSpeeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
      if (validSpeeds.contains(spd)) {
        return _buildResult(
          intent: 'control_player',
          parameters: {'action': 'speed', 'value': spd},
          speechResponse: 'Đã chỉnh tốc độ phát bài học sang ${spd}x.',
          transcript: rawText,
        );
      }
    }

    if (_matchesPhrase(norm, ['tang toc do', 'phat nhanh hon', 'tang toc'])) {
      return _buildResult(
        intent: 'control_player',
        parameters: {'action': 'speed', 'value': 1.25},
        speechResponse: 'Đã tăng tốc độ phát bài học sang 1.25x.',
        transcript: rawText,
      );
    }

    if (_matchesPhrase(norm, ['giam toc do', 'phat cham lai', 'giam toc'])) {
      return _buildResult(
        intent: 'control_player',
        parameters: {'action': 'speed', 'value': 0.75},
        speechResponse: 'Đã giảm tốc độ phát bài học sang 0.75x.',
        transcript: rawText,
      );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 3. YÊU THÍCH / BỎ THÍCH BÀI ĐANG PHÁT
    // ─────────────────────────────────────────────────────────────────────────

    if (_matchesPhrase(norm, [
      'yeu thich bai nay', 'thich bai nay', 'them vao yeu thich',
      'luu bai nay', 'tha tim', 'luu vao yeu thich', 'them yeu thich',
    ])) {
      return _buildResult(
        intent: 'add_favorite',
        parameters: {},
        speechResponse: 'Đã thêm bài học vào danh sách yêu thích.',
        transcript: rawText,
      );
    }

    if (_matchesPhrase(norm, [
      'bo thich', 'bo yeu thich', 'xoa khoi yeu thich',
      'khong thich nua', 'bo tim', 'bo luu', 'xoa yeu thich',
    ])) {
      return _buildResult(
        intent: 'remove_favorite',
        parameters: {},
        speechResponse: 'Đã xóa bài học khỏi danh sách yêu thích.',
        transcript: rawText,
      );
    }

    if (_matchesPhrase(norm, [
      'thich hay chua', 'kiem tra yeu thich', 'trang thai yeu thich',
    ])) {
      return _buildResult(
        intent: 'toggle_favorite',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 4. TRẮC NGHIỆM & CÂU HỎI KIỂM TRA (QUIZ)
    // ─────────────────────────────────────────────────────────────────────────

    // 4.0 Đối chiếu trực tiếp nguyên câu đáp án hoặc cụm từ khóa với các đáp án trên màn hình
    final activeQuiz = AppContextCollector.instance.activeQuiz;
    if (activeQuiz != null && activeQuiz['options'] is List) {
      final quizOptions = activeQuiz['options'] as List;
      String? matchedPrefix;
      String? matchedText;
      double bestScore = 0.0;

      // Loại bỏ các từ đệm mở đầu phổ biến
      String cleanUserNorm = norm;
      const leadingFillers = [
        'toi muon chon dap an la', 'toi muon chon dap an', 'toi chon dap an la', 'toi chon dap an',
        'chon dap an la', 'chon dap an', 'toi muon chon phuong an la', 'toi muon chon phuong an',
        'toi chon phuong an la', 'toi chon phuong an', 'chon phuong an la', 'chon phuong an',
        'toi muon chon cau la', 'toi muon chon cau', 'toi chon cau la', 'toi chon cau',
        'chon cau la', 'chon cau', 'toi muon chon la', 'toi muon chon', 'toi chon la',
        'toi chon', 'chon la', 'chon', 'dap an la', 'dap an', 'la',
      ];
      for (final filler in leadingFillers) {
        if (cleanUserNorm.startsWith('$filler ')) {
          cleanUserNorm = cleanUserNorm.substring(filler.length + 1).trim();
          break;
        }
      }

      final userTokens = cleanUserNorm.split(' ').where((w) => w.isNotEmpty).toSet();

      for (int i = 0; i < quizOptions.length; i++) {
        final optMap = quizOptions[i];
        if (optMap is Map) {
          final prefix = optMap['prefix']?.toString() ?? String.fromCharCode(65 + i);
          final text = optMap['text']?.toString() ?? '';
          final normOptText = normalize(text);

          if (normOptText.isEmpty) continue;

          // A. Khớp chính xác hoặc chứa trọn vẹn cụm từ
          if (normOptText == cleanUserNorm ||
              (cleanUserNorm.length >= 4 && normOptText.contains(cleanUserNorm)) ||
              (normOptText.length >= 4 && cleanUserNorm.contains(normOptText))) {
            matchedPrefix = prefix;
            matchedText = text;
            bestScore = 1.0;
            break;
          }

          // B. Khớp độ tương đồng từ khóa (Overlap Score)
          final optTokens = normOptText.split(' ').where((w) => w.isNotEmpty).toSet();
          if (optTokens.isNotEmpty && userTokens.isNotEmpty) {
            final intersection = userTokens.intersection(optTokens);
            final scoreUser = intersection.length / userTokens.length;
            final scoreOpt = intersection.length / optTokens.length;
            final combinedScore = (scoreUser * 0.6) + (scoreOpt * 0.4);

            if ((intersection.length >= 2 || combinedScore > 0.4) && combinedScore > bestScore) {
              bestScore = combinedScore;
              matchedPrefix = prefix;
              matchedText = text;
            }
          }
        }
      }

      if (matchedPrefix != null && bestScore >= 0.35) {
        return _buildResult(
          intent: 'select_quiz_option',
          parameters: {
            'option': matchedPrefix,
            'matched_text': matchedText,
          },
          speechResponse: 'Đã chọn đáp án $matchedPrefix: ${matchedText ?? ''}.',
          transcript: rawText,
        );
      }
    }

    // 4.1 Đọc lại câu hỏi / Đọc lại đáp án
    if (_matchesPhrase(norm, [
      'doc lai cau hoi', 'doc cau hoi', 'nghe lai cau hoi', 'nhac lai cau hoi',
      'doc lai dap an', 'nghe lai dap an', 'doc lai', 'nghe lai cau hoi nay',
      'cau hoi la gi', 'doc lai cau hoi kiem tra', 'doc noi dung cau hoi',
    ])) {
      return _buildResult(
        intent: 'read_question',
        parameters: {},
        speechResponse: 'Đang đọc lại câu hỏi kiểm tra.',
        transcript: rawText,
      );
    }

    // 4.2 Bỏ qua câu hỏi
    if (_matchesPhrase(norm, [
      'bo qua cau hoi', 'bo qua cau nay', 'bo qua trac nghiem',
      'qua cau tiep theo', 'bo qua', 'bo qua cau', 'qua cau', 'bo qua cau kiem tra',
    ])) {
      return _buildResult(
        intent: 'skip_quiz',
        parameters: {},
        speechResponse: 'Đã bỏ qua câu hỏi kiểm tra.',
        transcript: rawText,
      );
    }

    // 4.3 Chọn đáp án A / 1 / Một / Đầu tiên / Thứ nhất
    if (_matchesPhrase(norm, [
      'chon dap an a', 'dap an a', 'chon cau a', 'phuong an a', 'cau a', 'chon a', 'toi chon a', 'toi chon dap an a',
      'chon dap an 1', 'dap an 1', 'chon cau 1', 'phuong an 1', 'cau 1', 'chon 1', 'so 1', 'chon so 1',
      'chon dap an mot', 'dap an mot', 'chon cau mot', 'phuong an mot', 'cau mot', 'chon mot',
      'dap an dau tien', 'dap an dau', 'chon dap an dau tien', 'chon dap an dau',
      'cau dau tien', 'cau dau', 'chon cau dau tien', 'chon cau dau',
      'phuong an dau tien', 'phuong an dau', 'chon phuong an dau tien', 'chon phuong an dau',
      'cai dau tien', 'cai dau', 'chon cai dau tien', 'chon cai dau',
      'dap an thu nhat', 'chon dap an thu nhat', 'cau thu nhat', 'phuong an thu nhat',
      'dap an thu 1', 'chon dap an thu 1', 'cau thu 1',
    ]) || _matchesExact(norm, ['a', '1', 'mot', 'dau tien', 'thu nhat', 'dap an a', 'dap an 1', 'cau a', 'cau 1'])) {
      return _buildResult(
        intent: 'select_quiz_option',
        parameters: {'option': 'A'},
        speechResponse: 'Đã chọn đáp án A.',
        transcript: rawText,
      );
    }

    // 4.4 Chọn đáp án B / 2 / Hai / Nhì / Kế tiếp / Tiếp theo / Thứ hai
    if (_matchesPhrase(norm, [
      'chon dap an b', 'dap an b', 'chon cau b', 'phuong an b', 'cau b', 'chon b', 'toi chon b', 'toi chon dap an b',
      'chon dap an 2', 'dap an 2', 'chon cau 2', 'phuong an 2', 'cau 2', 'chon 2', 'so 2', 'chon so 2',
      'chon dap an hai', 'dap an hai', 'chon cau hai', 'phuong an hai', 'cau hai', 'chon hai',
      'dap an thu hai', 'dap an thu 2', 'chon dap an thu hai', 'chon dap an thu 2',
      'dap an thu nhi', 'chon dap an thu nhi', 'cau thu hai', 'cau thu 2', 'cau thu nhi',
      'phuong an thu hai', 'phuong an thu 2', 'cai thu hai', 'cai thu 2',
      'dap an ke', 'dap an ke tiep', 'chon dap an ke', 'chon dap an ke tiep',
      'dap an tiep theo', 'chon dap an tiep theo', 'cau ke', 'cau ke tiep', 'cau tiep theo',
      'cai ke', 'cai ke tiep', 'cai tiep theo', 'chon cai ke', 'chon cai tiep theo',
    ]) || _matchesExact(norm, ['b', '2', 'hai', 'nhi', 'thu hai', 'thu 2', 'ke tiep', 'dap an b', 'dap an 2', 'cau b', 'cau 2'])) {
      return _buildResult(
        intent: 'select_quiz_option',
        parameters: {'option': 'B'},
        speechResponse: 'Đã chọn đáp án B.',
        transcript: rawText,
      );
    }

    // 4.5 Chọn đáp án C / 3 / Ba / Thứ ba
    if (_matchesPhrase(norm, [
      'chon dap an c', 'dap an c', 'chon cau c', 'phuong an c', 'cau c', 'chon c', 'toi chon c', 'toi chon dap an c',
      'chon dap an 3', 'dap an 3', 'chon cau 3', 'phuong an 3', 'cau 3', 'chon 3', 'so 3', 'chon so 3',
      'chon dap an ba', 'dap an ba', 'chon cau ba', 'phuong an ba', 'cau ba', 'chon ba',
      'dap an thu ba', 'dap an thu 3', 'chon dap an thu ba', 'chon dap an thu 3',
      'cau thu ba', 'cau thu 3', 'phuong an thu ba', 'phuong an thu 3',
      'cai thu ba', 'cai thu 3', 'chon cai thu ba', 'chon cai thu 3',
    ]) || _matchesExact(norm, ['c', '3', 'ba', 'thu ba', 'thu 3', 'dap an c', 'dap an 3', 'cau c', 'cau 3'])) {
      return _buildResult(
        intent: 'select_quiz_option',
        parameters: {'option': 'C'},
        speechResponse: 'Đã chọn đáp án C.',
        transcript: rawText,
      );
    }

    // 4.6 Chọn đáp án D / 4 / Bốn / Tư / Thứ tư / Cuối cùng
    if (_matchesPhrase(norm, [
      'chon dap an d', 'dap an d', 'chon cau d', 'phuong an d', 'cau d', 'chon d', 'toi chon d', 'toi chon dap an d',
      'chon dap an 4', 'dap an 4', 'chon cau 4', 'phuong an 4', 'cau 4', 'chon 4', 'so 4', 'chon so 4',
      'chon dap an bon', 'dap an bon', 'chon cau bon', 'phuong an bon', 'cau bon', 'chon bon',
      'chon dap an tu', 'dap an tu', 'chon cau tu', 'phuong an tu', 'cau tu', 'chon tu',
      'dap an thu tu', 'dap an thu 4', 'dap an thu bon', 'chon dap an thu tu', 'chon dap an thu 4', 'chon dap an thu bon',
      'cau thu tu', 'cau thu 4', 'cau thu bon', 'phuong an thu tu', 'phuong an thu 4',
      'cai thu tu', 'cai thu 4', 'cai thu bon', 'chon cai thu tu', 'chon cai thu 4',
      'dap an cuoi cung', 'dap an cuoi', 'chon dap an cuoi cung', 'chon dap an cuoi',
      'cau cuoi cung', 'cau cuoi', 'phuong an cuoi cung', 'phuong an cuoi',
      'cai cuoi cung', 'cai cuoi', 'chon cai cuoi cung', 'chon cai cuoi',
    ]) || _matchesExact(norm, ['d', '4', 'bon', 'tu', 'thu tu', 'thu 4', 'cuoi cung', 'dap an d', 'dap an 4', 'cau d', 'cau 4'])) {
      return _buildResult(
        intent: 'select_quiz_option',
        parameters: {'option': 'D'},
        speechResponse: 'Đã chọn đáp án D.',
        transcript: rawText,
      );
    }

    // 4.7 Regex bắt các biến thể: "chọn đáp án [A-F|1-6]", "đáp án [A-F|1-6]", "câu [A-F|1-6]"
    final quizOptionMatch = RegExp(
      r'^(toi muon chon |toi chon |chon dap an |dap an |chon cau |cau |chon phuong an |phuong an |chon |so )\s*([abcdef123456])\b$',
    ).firstMatch(norm);
    if (quizOptionMatch != null) {
      final rawOpt = quizOptionMatch.group(2)!.toUpperCase();
      String opt = rawOpt;
      if (rawOpt == '1') opt = 'A';
      if (rawOpt == '2') opt = 'B';
      if (rawOpt == '3') opt = 'C';
      if (rawOpt == '4') opt = 'D';
      if (rawOpt == '5') opt = 'E';
      if (rawOpt == '6') opt = 'F';
      return _buildResult(
        intent: 'select_quiz_option',
        parameters: {'option': opt},
        speechResponse: 'Đã chọn đáp án $opt.',
        transcript: rawText,
      );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 5. XÓA TÌM KIẾM & QUẢN LÝ CHỦ ĐỀ
    // ─────────────────────────────────────────────────────────────────────────

    // 5.1 Xóa tìm kiếm / Về trang chủ
    if (_matchesPhrase(norm, [
      'xoa tim kiem', 'huy tim kiem', 'dong tim kiem', 'xoa tu khoa',
      'bo tim kiem', 'dong ket qua tim kiem',
    ])) {
      return _buildResult(
        intent: 'clear_search',
        parameters: {},
        speechResponse: 'Đã xóa từ khóa tìm kiếm bài học và quay về trang chủ.',
        transcript: rawText,
      );
    }

    // 5.2 Mở / Đóng danh sách chủ đề
    if (_matchesPhrase(norm, [
      'mo danh sach chu de', 'mo chu de', 'danh sach chu de',
      'chon chu de', 'xem chu de', 'tat ca chu de', 'bang chu de',
    ])) {
      return _buildResult(
        intent: 'open_topic_list',
        parameters: {},
        speechResponse: 'Đã mở danh sách chọn chủ đề.',
        transcript: rawText,
      );
    }

    if (_matchesPhrase(norm, [
      'dong danh sach chu de', 'dong chu de', 'tat chu de', 'thoat chu de',
    ])) {
      return _buildResult(
        intent: 'close_topic_list',
        parameters: {},
        speechResponse: 'Đã đóng danh sách chọn chủ đề.',
        transcript: rawText,
      );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 6. LỊCH SỬ NGHE & XÓA LỊCH SỬ
    // ─────────────────────────────────────────────────────────────────────────

    if (_matchesPhrase(norm, [
      'xoa lich su', 'xoa toan bo lich su', 'xoa het lich su', 'xoa lich su nghe',
    ])) {
      return _buildResult(
        intent: 'clear_history',
        parameters: {},
        speechResponse: 'Đã xóa toàn bộ lịch sử nghe.',
        transcript: rawText,
      );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 7. TRỢ NĂNG & THÔNG TIN VỊ TRÍ MÀN HÌNH
    // ─────────────────────────────────────────────────────────────────────────

    if (_matchesPhrase(norm, [
      'toi dang o dau', 'dang o dau', 'dang o trang nao',
      'vi tri hien tai', 'man hinh nao', 'day la dau', 'vi tri cua toi',
    ])) {
      return _buildResult(
        intent: 'get_screen_location',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }

    if (_matchesPhrase(norm, [
      'man hinh co gi', 'doc man hinh', 'doc thong tin man hinh',
      'hien thi gi', 'doc noi dung man hinh', 'thong tin man hinh',
    ])) {
      return _buildResult(
        intent: 'read_screen_info',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }

    if (_matchesPhrase(norm, [
      'trang nay dung de lam gi', 'cong dung trang nay',
      'muc dich trang nay', 'man hinh nay lam gi',
    ])) {
      return _buildResult(
        intent: 'describe_screen_purpose',
        parameters: {},
        speechResponse: '',
        transcript: rawText,
      );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 8. CHỌN BÀI THEO SỐ THỨ TỰ (BÀI SỐ 1, 2, 3...)
    // ─────────────────────────────────────────────────────────────────────────

    final indexMatch = RegExp(
      r'^(bai so|mo bai so|chon bai|phat bai|bai)\s*([0-9]+)$',
    ).firstMatch(norm);
    if (indexMatch != null) {
      final numStr = indexMatch.group(2);
      final numVal = int.tryParse(numStr ?? '1') ?? 1;
      if (numVal >= 1) {
        return _buildResult(
          intent: 'play_index',
          parameters: {'index': numVal - 1},
          speechResponse: 'Đang mở bài học số $numVal.',
          transcript: rawText,
        );
      }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // 9. THOÁT ỨNG DỤNG
    // ─────────────────────────────────────────────────────────────────────────

    if (_matchesPhrase(norm, [
      'thoat ung dung', 'dong ung dung', 'thoat app', 'tat app',
      'dong app', 'exit app',
    ])) {
      return _buildResult(
        intent: 'exit_app',
        parameters: {},
        speechResponse: 'Đang thoát ứng dụng.',
        transcript: rawText,
      );
    }

    // Không khớp bất kỳ luật cứng cơ bản nào -> Chuyển sang AI LLM (Gemini) để phân tích ngữ cảnh
    return null;
  }

  /// Khớp chính xác hoàn toàn chuỗi (Toàn bộ câu nói là một trong các từ khóa này)
  static bool _matchesExact(String normText, List<String> patterns) {
    for (final pattern in patterns) {
      if (normText == pattern) return true;
    }
    return false;
  }

  /// Khớp cụm từ lệnh độc lập (Cụm từ đứng ở đầu, cuối hoặc toàn bộ câu nói)
  static bool _matchesPhrase(String normText, List<String> patterns) {
    for (final pattern in patterns) {
      if (normText == pattern ||
          normText.startsWith('$pattern ') ||
          normText.endsWith(' $pattern') ||
          normText.contains(' $pattern ')) {
        return true;
      }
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
}
