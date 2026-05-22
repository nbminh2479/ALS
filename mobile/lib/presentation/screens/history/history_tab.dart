import 'package:flutter/material.dart';

import '../../../core/services/supabase_service.dart';
import '../audio/audio_screen.dart';

class HistoryTab extends StatefulWidget {
  const HistoryTab({super.key});

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  static const Color _primaryBlue = Color(0xFF392ACA);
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

    setState(() {
      _isLoading = true;
      _error = null;
    });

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
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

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
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'Bạn chưa có lịch sử nghe audio.',
                              textAlign: TextAlign.center,
                              style: textTheme.titleMedium,
                            ),
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        itemCount: _items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final item = _items[index];
                          return Material(
                            color: Colors.transparent,
                            child: Semantics(
                              container: true,
                              button: true,
                              label:
                                  '${item.title}. Kênh ${item.channelName}. '
                                  'Nghe gần nhất ${_formatAgo(item.listenedAt)}. '
                                  'Tiếp tục từ ${_formatPosition(item.lastPositionSeconds)}',
                              child: ListTile(
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => AudioScreenWidget(lessonId: item.lessonId),
                                    ),
                                  );
                                },
                                title: Text(item.title, style: textTheme.titleMedium),
                                subtitle: Text(
                                  'Kênh: ${item.channelName}\n'
                                  '${item.description.isNotEmpty ? item.description : "Không có mô tả"}',
                                  maxLines: 3,
                                ),
                                trailing: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      _formatAgo(item.listenedAt),
                                      style: textTheme.bodySmall?.copyWith(
                                        color: colorScheme.onSurface.withValues(alpha: 0.75),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _formatPosition(item.lastPositionSeconds),
                                      style: textTheme.bodySmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                tileColor: colorScheme.surface,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          );
                        },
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
