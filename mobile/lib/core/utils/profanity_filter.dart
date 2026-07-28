/// Bộ lọc Từ Cấm (Profanity Filter) kiểm duyệt nội dung bình luận tiền đăng công khai
class ProfanityFilter {
  // 1. Nhóm từ ngữ xúc phạm người khiếm thị / mỉa mai khuyết tật thị giác (Đặc thù ứng dụng ALS)
  static const List<String> _visuallyImpairedInsults = [
    'mù',
    'mù dở',
    'mù lòa',
    'đồ mù',
    'mù tịt',
    'thằng mù',
    'con mù',
    'mù dơ',
    'đồ chột',
    'khiếm thị dởm',
    'phế vật thị giác',
    'mù đòi',
    'mù mà đòi',
    'mù mắt',
    'mù câm',
  ];

  // 2. Nhóm từ thô tục, chửi thề (Tiếng Việt & Tiếng Anh)
  static const List<String> _profanities = [
    'đm',
    'dkm',
    'đkm',
    'đcm',
    'vcl',
    'vkl',
    'cặc',
    'lồn',
    'buồi',
    'địt',
    'đụ',
    'chịch',
    'bố láo',
    'mẹ kiếp',
    'đồ chó',
    'súc vật',
    'ngu học',
    'óc chó',
    'fuck',
    'bitch',
    'shit',
    'dick',
    'pussy',
    'bastard',
  ];

  // 3. Nhóm từ quảng cáo cờ bạc, lừa đảo, spam
  static const List<String> _spamWords = [
    'nhà cái',
    'kubet',
    'thienhabet',
    '88bet',
    'fun88',
    'w88',
    'shbet',
    'hi88',
    'jun88',
    'kèo bóng',
    'cho vay nóng',
    'tài xỉu',
    'lô đề',
  ];

  /// Kiểm tra xem văn bản nhập vào có chứa từ cấm nào không.
  /// Trả về từ cấm đầu tiên bị phát hiện, hoặc `null` nếu sạch.
  static String? findBannedWord(String text) {
    if (text.isEmpty) return null;

    final normalizedText = _normalizeText(text);

    // 1. Kiểm tra nhóm xúc phạm khiếm thị
    for (final word in _visuallyImpairedInsults) {
      if (normalizedText.contains(word)) return word;
    }

    // 2. Kiểm tra nhóm từ thô tục
    for (final word in _profanities) {
      if (_containsWord(normalizedText, word)) return word;
    }

    // 3. Kiểm tra nhóm cờ bạc spam
    for (final word in _spamWords) {
      if (normalizedText.contains(word)) return word;
    }

    return null;
  }

  static String _normalizeText(String input) {
    return input
        .toLowerCase()
        .replaceAll(
          RegExp(
            r'[^\w\sàáảãạăắằẳẵặânấầnẩẫậnèéẻẽẹêếềểễệìíỉĩịòóỏõọôốồổỗộơớờởỡợùúủũụưứừửữựỳýỷỹỵđ]',
          ),
          ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  static bool _containsWord(String text, String target) {
    // Tìm khớp từ chính xác hoặc nằm trong câu
    final regex = RegExp(r'(^|\s)' + RegExp.escape(target) + r'(\s|$)');
    return regex.hasMatch(text) || text.contains(target);
  }
}
