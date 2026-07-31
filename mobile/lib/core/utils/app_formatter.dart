/// Utility helper chuyển đổi thời lượng audio thành câu đọc tiếng Việt chuẩn cho TalkBack/VoiceOver.
String formatDurationSpoken(dynamic seconds) {
  if (seconds == null) return '0 giây';
  final totalSecs = (seconds is num) ? seconds.toInt() : (int.tryParse(seconds.toString()) ?? 0);
  if (totalSecs <= 0) return '0 giây';

  final hours = totalSecs ~/ 3600;
  final mins = (totalSecs % 3600) ~/ 60;
  final secs = totalSecs % 60;

  final List<String> parts = [];
  if (hours > 0) parts.add('$hours giờ');
  if (mins > 0) parts.add('$mins phút');
  if (secs > 0 || parts.isEmpty) parts.add('$secs giây');
  return parts.join(' ');
}

/// Dynamic format cho hiển thị giao diện visual (VD: 03:21)
String formatDurationShort(dynamic seconds) {
  if (seconds == null) return '00:00';
  final totalSecs = (seconds is num) ? seconds.toInt() : (int.tryParse(seconds.toString()) ?? 0);
  if (totalSecs <= 0) return '00:00';

  final hours = totalSecs ~/ 3600;
  final mins = (totalSecs % 3600) ~/ 60;
  final secs = totalSecs % 60;

  final minsStr = mins.toString().padLeft(2, '0');
  final secsStr = secs.toString().padLeft(2, '0');

  if (hours > 0) {
    final hoursStr = hours.toString().padLeft(2, '0');
    return '$hoursStr:$minsStr:$secsStr';
  }
  return '$minsStr:$secsStr';
}
