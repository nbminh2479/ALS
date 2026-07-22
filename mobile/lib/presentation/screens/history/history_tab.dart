import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/services/supabase_service.dart';
import '../audio/audio_screen.dart';

class HistoryTab extends StatefulWidget {
  const HistoryTab({super.key});

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  static const Color _primaryBlue = Color(0xFFFACC15);
  static const int _historyPageSize = 80;

  List<_HistoryItem> _items = <_HistoryItem>[];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) {
      if (!mounted) return;
      setState(() {
        _items = <_HistoryItem>[];
        _isLoading = false;
        _error = 'Bạn chưa đăng nhập.';
      });
      return;
    }

    if (_items.isEmpty) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final response = await SupabaseService.client
          .from('listening_history')
          .select(
            'lesson_id, last_position_seconds, listened_at, '
            'lessons(id, title, description, profiles!lessons_creator_id_fkey(full_name))',
          )
          .eq('user_id', userId)
          .order('listened_at', ascending: false)
          .limit(_historyPageSize);

      final dedup = <String, _HistoryItem>{};
      for (final raw in List<Map<String, dynamic>>.from(response)) {
        final lesson = raw['lessons'];
        if (lesson is! Map) continue;

        final lessonId = (raw['lesson_id'] ?? lesson['id']).toString();
        if (lessonId.isEmpty || dedup.containsKey(lessonId)) continue;

        final profile = lesson['profiles'];
        String channelName = 'Kênh chưa rõ';
        if (profile is Map && profile['full_name'] != null) {
          channelName = profile['full_name'].toString();
        }

        final listenedAtStr = raw['listened_at']?.toString();
        DateTime listenedAt = DateTime.now();
        if (listenedAtStr != null) {
          listenedAt = DateTime.tryParse(listenedAtStr) ?? DateTime.now();
        }

        dedup[lessonId] = _HistoryItem(
          lessonId: lessonId,
          title: (lesson['title'] ?? 'Không có tiêu đề').toString(),
          channelName: channelName,
          description: (lesson['description'] ?? '').toString(),
          lastPositionSeconds: (raw['last_position_seconds'] as num?)?.toInt() ?? 0,
          listenedAt: listenedAt,
        );
      }

      if (!mounted) return;
      setState(() {
        _items = dedup.values.toList();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Không tải được lịch sử nghe: $error';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  String _formatAgo(DateTime at) {
    final diff = DateTime.now().difference(at);
    if (diff.inDays > 0) return '${diff.inDays} ngày trước';
    if (diff.inHours > 0) return '${diff.inHours} giờ trước';
    if (diff.inMinutes > 0) return '${diff.inMinutes} phút trước';
    return 'Vừa xong';
  }

  String _formatPosition(int seconds) {
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      container: true,
      label: 'Trang lịch sử nghe',
      child: RefreshIndicator(
        onRefresh: _loadHistory,
        color: _primaryBlue,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: _primaryBlue))
            : _error != null
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: textTheme.titleMedium,
                        ),
                      ),
                    ],
                  )
                : _items.isEmpty
                    ? _buildEmptyState(textTheme)
                    : Container(
                        color: const Color(0xFFF6F6FA), // Nền xám nhạt hiện đại đồng bộ
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: _items.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 4),
                          itemBuilder: (context, index) {
                            final item = _items[index];
                            return Container(
                              margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFEAEAEA),
                                  width: 1,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Material(
                                  color: Colors.transparent,
                                  child: Semantics(
                                    container: true,
                                    button: true,
                                    label: 'Bài học: ${item.title}. Kênh phát: ${item.channelName}. Nghe gần nhất: ${_formatAgo(item.listenedAt)}. Phát tiếp từ ${_formatPosition(item.lastPositionSeconds)}. Nhấn hai lần để phát tiếp.',
                                    child: InkWell(
                                      onTap: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) => AudioScreenWidget(lessonId: item.lessonId),
                                          ),
                                        );
                                      },
                                      borderRadius: BorderRadius.circular(12),
                                      child: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Row(
                                          children: [
                                            // Nội dung
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    item.title,
                                                    style: GoogleFonts.roboto(
                                                      fontSize: 16,
                                                      fontWeight: FontWeight.w700,
                                                      color: const Color(0xFF1E1E2C),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Row(
                                                    children: [
                                                       const Icon(
                                                         Icons.record_voice_over_rounded,
                                                         size: 13,
                                                         color: Color(0xFFD97706),
                                                       ),
                                                       const SizedBox(width: 4),
                                                       Text(
                                                         item.channelName,
                                                         style: GoogleFonts.inter(
                                                           fontSize: 12,
                                                           fontWeight: FontWeight.w600,
                                                           color: const Color(0xFFD97706),
                                                         ),
                                                       ),
                                                    ],
                                                  ),
                                                  if (item.description.isNotEmpty) ...[
                                                    const SizedBox(height: 8),
                                                    Text(
                                                      item.description,
                                                      maxLines: 2,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: GoogleFonts.inter(
                                                        fontSize: 12,
                                                        color: const Color(0xFF8E8E9E),
                                                        height: 1.3,
                                                      ),
                                                    ),
                                                  ],
                                                  const SizedBox(height: 10),
                                                  Row(
                                                    children: [
                                                      Icon(
                                                        Icons.access_time_rounded,
                                                        size: 13,
                                                        color: Colors.grey[500],
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        'Nghe lúc: ${_formatAgo(item.listenedAt)}',
                                                        style: GoogleFonts.inter(
                                                          fontSize: 12,
                                                          color: const Color(0xFF8E8E9E),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 12),

                                            // Bảng play và thời gian nghe gần nhất tối giản
                                            Column(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Container(
                                                  width: 42,
                                                  height: 42,
                                                  decoration: const BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    color: Color(0xFF00796B),
                                                  ),
                                                  child: const Icon(
                                                    Icons.play_arrow_rounded,
                                                    size: 24,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                                const SizedBox(height: 6),
                                                Text(
                                                  _formatPosition(item.lastPositionSeconds),
                                                  style: GoogleFonts.inter(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: const Color(0xFF00897B),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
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
    );
  }

  Widget _buildEmptyState(TextTheme textTheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFFE0F2F1),
              ),
              child: const Icon(
                Icons.history_toggle_off_rounded,
                size: 40,
                color: Colors.teal,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Lịch sử nghe trống',
              style: GoogleFonts.roboto(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E1E2C),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Các bài giảng hoặc audio bạn đã nghe sẽ hiển thị ở đây để bạn tiện phát tiếp.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: const Color(0xFF8E8E9E),
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryItem {
  const _HistoryItem({
    required this.lessonId,
    required this.title,
    required this.channelName,
    required this.description,
    required this.lastPositionSeconds,
    required this.listenedAt,
  });

  final String lessonId;
  final String title;
  final String channelName;
  final String description;
  final int lastPositionSeconds;
  final DateTime listenedAt;
}
