/// Class hỗ trợ làm sạch khoảng trắng và ký tự đặc biệt từ kết quả STT
/// (Không tự ý thay đổi hay đoán chữ của người dùng).
class SttPhoneticRepair {
  SttPhoneticRepair._();

  /// Đảm bảo giữ nguyên 100% từ ngữ người dùng nói, chỉ làm sạch khoảng trắng thừa
  static String repair(String rawTranscript) {
    if (rawTranscript.trim().isEmpty) return rawTranscript;

    // Chuẩn hóa khoảng trắng trùng lặp mà không sửa đổi bất kỳ từ nào của người dùng
    return rawTranscript.trim().replaceAll(RegExp(r'\s+'), ' ');
  }
}
