/* Hallmark · genre: utilitarian · theme: warm-amber */
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../accessibility/app_context_collector.dart';
import '../../../accessibility/system_settings_manager.dart';
import '../../../core/services/supabase_service.dart';
import '../../widgets/skeleton_loading.dart';
import '../audio/audio_screen.dart';

/// Màn hình Lịch sử Nghe độc lập với Top Bar Vàng thương hiệu & cử chỉ vuốt ngang đóng màn hình
class HistoryTabScreen extends StatelessWidget {
  const HistoryTabScreen({super.key});

  static const Color _amberAccent = Color(0xFFFACC15);
  static const Color _textDark = Color(0xFF111827);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onHorizontalDragEnd: (details) {
        if (details.primaryVelocity != null && details.primaryVelocity! > 250) {
          HapticFeedback.lightImpact();
          Navigator.of(context).maybePop();
        }
      },
      child: Scaffold(
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: AppBar(
            backgroundColor: _amberAccent,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: _textDark, size: 28),
              onPressed: () {
                HapticFeedback.lightImpact();
                Navigator.of(context).maybePop();
              },
            ),
            centerTitle: true,
            title: Semantics(
              header: true,
              label: 'Màn hình Lịch sử nghe',
              child: Text(
                'Lịch sử nghe',
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: _textDark,
                ),
              ),
            ),
          ),
        ),
        body: const HistoryTab(),
      ),
    );
  }
}

class HistoryTab extends StatefulWidget {
  const HistoryTab({super.key});

  static VoidCallback? activeClearHistoryHandler;
  static Function(String lessonId)? activeRemoveItemHandler;

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  static const Color _amberAccent = Color(0xFFFACC15);
  static const Color _amberDark = Color(0xFFD97706);
  static const Color _surfaceBg = Color(0xFFF6F5FA);
  static const Color _cardBorder = Color(0xFFE5E3ED);
  static const Color _textDark = Color(0xFF111827);
  static const Color _authorIndigo = Color(0xFF00897B); // Màu xanh chàm (Teal Blue) hiển thị tên tác giả ở trang chủ

  static const int _historyPageSize = 10;

  List<_HistoryItem> _items = <_HistoryItem>[];
  bool _isLoading = true;
  String? _error;

  final ScrollController _scrollController = ScrollController();
  bool _isLoadingMore = false;
  bool _hasMore = true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    AppContextCollector.instance.registerScrollController(_scrollController, screenKey: 'history_tab');
    HistoryTab.activeClearHistoryHandler = () {
      if (mounted) _clearAllHistory();
    };
    HistoryTab.activeRemoveItemHandler = (lessonId) {
      if (mounted) _deleteHistoryItem(lessonId);
    };

    AppContextCollector.instance.setCurrentScreen('history_tab');
    _loadHistory();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.offset;
    if (maxScroll - currentScroll <= 250 && !_isLoadingMore && _hasMore && !_isLoading) {
      _loadMoreHistory();
    }
  }

  @override
  void dispose() {
    HistoryTab.activeClearHistoryHandler = null;
    HistoryTab.activeRemoveItemHandler = null;
    _scrollController.removeListener(_onScroll);
    AppContextCollector.instance.unregisterScrollController(_scrollController, screenKey: 'history_tab');
    _scrollController.dispose();
    AppContextCollector.instance.resetToCurrentTabScreen();
    super.dispose();
  }

  Future<void> _deleteHistoryItem(String lessonId) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) return;
    try {
      await SupabaseService.client
          .from('listening_history')
          .delete()
          .eq('user_id', userId)
          .eq('lesson_id', lessonId);

      HapticFeedback.mediumImpact();
      if (!SystemSettingsManager.instance.isAiVoiceEnabled) {
        SemanticsService.announce('Đã xóa bài học khỏi lịch sử thành công.', TextDirection.ltr);
      }
      if (!mounted) return;
      setState(() {
        _items.removeWhere((item) => item.lessonId == lessonId);
      });
      _updateHistoryContext();
    } catch (e) {
      debugPrint('[HistoryTab] Error deleting history item: $e');
    }
  }

  Future<void> _clearAllHistory() async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) return;
    try {
      await SupabaseService.client
          .from('listening_history')
          .delete()
          .eq('user_id', userId);

      HapticFeedback.mediumImpact();
      if (!SystemSettingsManager.instance.isAiVoiceEnabled) {
        SemanticsService.announce('Đã xóa toàn bộ lịch sử nghe thành công.', TextDirection.ltr);
      }
      if (!mounted) return;
      setState(() {
        _items.clear();
      });
      _updateHistoryContext();
    } catch (e) {
      debugPrint('[HistoryTab] Error clearing history: $e');
    }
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
            'lessons(id, title, description, duration_seconds, profiles!lessons_creator_id_fkey(full_name))',
          )
          .eq('user_id', userId)
          .order('listened_at', ascending: false)
          .limit(_historyPageSize);

      final dedup = <String, _HistoryItem>{};
      for (final raw in List<Map<String, dynamic>>.from(response)) {
        final lesson = raw['lessons'];
        if (lesson is! Map) continue;

        final lessonId = (raw['lesson_id'] ?? lesson['id']).toString();
        if (lessonId.isEmpty) continue;

        final listenedAtStr = raw['listened_at']?.toString();
        DateTime listenedAt = DateTime.now();
        if (listenedAtStr != null) {
          listenedAt = DateTime.tryParse(listenedAtStr) ?? DateTime.now();
        }

        final localDate = listenedAt.toLocal();
        final dateKey = '${localDate.year}-${localDate.month}-${localDate.day}';
        final dedupKey = '$dateKey-$lessonId';

        if (dedup.containsKey(dedupKey)) continue;

        final profile = lesson['profiles'];
        String channelName = 'Kênh chưa rõ';
        if (profile is Map && profile['full_name'] != null) {
          channelName = profile['full_name'].toString();
        }

        dedup[dedupKey] = _HistoryItem(
          lessonId: lessonId,
          title: (lesson['title'] ?? 'Không có tiêu đề').toString(),
          channelName: channelName,
          description: (lesson['description'] ?? '').toString(),
          lastPositionSeconds: (raw['last_position_seconds'] as num?)?.toInt() ?? 0,
          durationSeconds: (lesson['duration_seconds'] as num?)?.toInt(),
          listenedAt: listenedAt,
        );
      }

      if (!mounted) return;
      setState(() {
        _items = dedup.values.toList();
        _hasMore = dedup.values.length >= _historyPageSize;
      });

      _updateHistoryContext();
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

  Future<void> _loadMoreHistory() async {
    final userId = SupabaseService.currentUserId;
    if (userId == null || _isLoadingMore || !_hasMore || _isLoading) return;

    setState(() {
      _isLoadingMore = true;
    });

    try {
      final from = _items.length;
      final to = from + _historyPageSize - 1;

      final response = await SupabaseService.client
          .from('listening_history')
          .select(
            'lesson_id, last_position_seconds, listened_at, '
            'lessons(id, title, description, duration_seconds, profiles!lessons_creator_id_fkey(full_name))',
          )
          .eq('user_id', userId)
          .order('listened_at', ascending: false)
          .range(from, to);

      final rawList = List<Map<String, dynamic>>.from(response);
      if (rawList.isEmpty || rawList.length < _historyPageSize) {
        _hasMore = false;
      }

      final existingKeys = <String>{};
      for (final item in _items) {
        final localDate = item.listenedAt.toLocal();
        final dateKey = '${localDate.year}-${localDate.month}-${localDate.day}';
        existingKeys.add('$dateKey-${item.lessonId}');
      }

      final newItems = <_HistoryItem>[];
      for (final raw in rawList) {
        final lesson = raw['lessons'];
        if (lesson is! Map) continue;

        final lessonId = (raw['lesson_id'] ?? lesson['id']).toString();
        if (lessonId.isEmpty) continue;

        final listenedAtStr = raw['listened_at']?.toString();
        DateTime listenedAt = DateTime.now();
        if (listenedAtStr != null) {
          listenedAt = DateTime.tryParse(listenedAtStr) ?? DateTime.now();
        }

        final localDate = listenedAt.toLocal();
        final dateKey = '${localDate.year}-${localDate.month}-${localDate.day}';
        final dedupKey = '$dateKey-$lessonId';

        if (existingKeys.contains(dedupKey)) continue;
        existingKeys.add(dedupKey);

        final profile = lesson['profiles'];
        String channelName = 'Kênh chưa rõ';
        if (profile is Map && profile['full_name'] != null) {
          channelName = profile['full_name'].toString();
        }

        newItems.add(_HistoryItem(
          lessonId: lessonId,
          title: (lesson['title'] ?? 'Không có tiêu đề').toString(),
          channelName: channelName,
          description: (lesson['description'] ?? '').toString(),
          lastPositionSeconds: (raw['last_position_seconds'] as num?)?.toInt() ?? 0,
          durationSeconds: (lesson['duration_seconds'] as num?)?.toInt(),
          listenedAt: listenedAt,
        ));
      }

      if (newItems.isNotEmpty && mounted) {
        setState(() {
          _items.addAll(newItems);
        });
        _updateHistoryContext();
      }
    } catch (e) {
      debugPrint('[HistoryTab] Error loading more history: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingMore = false;
        });
      }
    }
  }

  void _updateHistoryContext() {
    final grouped = _groupItemsByDate(_items);
    final historyPayload = grouped.map((dateLabel, items) => MapEntry(
      dateLabel,
      items.map((item) => {
        'lessonId': item.lessonId,
        'title': item.title,
        'channelName': item.channelName,
        'lastPositionSeconds': item.lastPositionSeconds,
        'durationSeconds': item.durationSeconds ?? 0,
        'durationText': (item.durationSeconds != null && item.durationSeconds! > 0)
            ? _formatPosition(item.durationSeconds!)
            : _formatPosition(item.lastPositionSeconds),
        'listenedAtHour': _formatExactTime(item.listenedAt),
      }).toList(),
    ));

    AppContextCollector.instance.setVisibleAudioItems(
      _items.map((item) => {
        'id': item.lessonId,
        'title': item.title,
        'creatorName': item.channelName,
      }).toList(),
    );
    AppContextCollector.instance.setRecentHistory(
      _items.map((item) => {
        'id': item.lessonId,
        'title': item.title,
        'creatorName': item.channelName,
        'lastPositionSeconds': item.lastPositionSeconds,
        'durationSeconds': item.durationSeconds ?? 0,
        'durationText': (item.durationSeconds != null && item.durationSeconds! > 0)
            ? _formatPosition(item.durationSeconds!)
            : _formatPosition(item.lastPositionSeconds),
      }).toList(),
    );
    AppContextCollector.instance.setHistoryGroupedContext(historyPayload);
  }

  /// Phân chia các bài học nghe theo ngày (Hôm nay, Hôm qua, Ngày dd/MM/yyyy)
  Map<String, List<_HistoryItem>> _groupItemsByDate(List<_HistoryItem> items) {
    final Map<String, List<_HistoryItem>> grouped = {};
    final now = DateTime.now();

    for (final item in items) {
      final date = item.listenedAt.toLocal();
      final isToday =
          date.year == now.year && date.month == now.month && date.day == now.day;

      final yesterday = now.subtract(const Duration(days: 1));
      final isYesterday = date.year == yesterday.year &&
          date.month == yesterday.month &&
          date.day == yesterday.day;

      String dateLabel;
      if (isToday) {
        dateLabel = 'Hôm nay';
      } else if (isYesterday) {
        dateLabel = 'Hôm qua';
      } else {
        final dayStr = date.day.toString().padLeft(2, '0');
        final monthStr = date.month.toString().padLeft(2, '0');
        dateLabel = 'Ngày $dayStr/$monthStr/${date.year}';
      }

      grouped.putIfAbsent(dateLabel, () => <_HistoryItem>[]).add(item);
    }

    return grouped;
  }

  /// Định dạng giờ cụ thể (HH:mm)
  String _formatExactTime(DateTime at) {
    final local = at.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String _formatPosition(int seconds) {
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    AppContextCollector.instance.setCurrentScreen('history_tab');
    if (_items.isNotEmpty) {
      _updateHistoryContext();
    }
    final textTheme = Theme.of(context).textTheme;

    final groupedItems = _groupItemsByDate(_items);

    return Semantics(
      container: true,
      label: 'Trang lịch sử nghe audio',
      child: RefreshIndicator(
        onRefresh: _loadHistory,
        color: _amberDark,
        child: _isLoading
            ? const HistoryTabSkeleton()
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
                        color: _surfaceBg,
                        child: ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          itemCount: _calculateTotalListLength(groupedItems) + 1, // +1 cho padding đáy 110px hoặc spinner
                          itemBuilder: (context, index) {
                            if (index == _calculateTotalListLength(groupedItems)) {
                              if (_isLoadingMore) {
                                return const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 20),
                                  child: Center(
                                    child: SizedBox(
                                      width: 26,
                                      height: 26,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        valueColor: AlwaysStoppedAnimation<Color>(_amberDark),
                                      ),
                                    ),
                                  ),
                                );
                              }
                              // Đệm khoảng trống đáy 110px để không bị nút AI Voice che khuất
                              return const SizedBox(height: 110);
                            }

                            final entry = _getItemAtFlatIndex(groupedItems, index);
                            if (entry.isHeader) {
                              return _buildDateHeader(entry.dateLabel!, textTheme);
                            }

                            return _buildHistoryCard(entry.item!, textTheme);
                          },
                        ),
                      ),
      ),
    );
  }

  int _calculateTotalListLength(Map<String, List<_HistoryItem>> grouped) {
    int count = 0;
    for (final items in grouped.values) {
      count += 1; // Header ngày
      count += items.length; // Danh sách bài học trong ngày
    }
    return count;
  }

  _FlatHistoryEntry _getItemAtFlatIndex(
      Map<String, List<_HistoryItem>> grouped, int targetIndex) {
    int current = 0;
    for (final entry in grouped.entries) {
      if (current == targetIndex) {
        return _FlatHistoryEntry.header(entry.key);
      }
      current++;

      final items = entry.value;
      if (targetIndex < current + items.length) {
        final itemIndex = targetIndex - current;
        return _FlatHistoryEntry.item(items[itemIndex]);
      }
      current += items.length;
    }

    return _FlatHistoryEntry.header('');
  }

  Widget _buildDateHeader(String label, TextTheme textTheme) {
    return Semantics(
      header: true,
      label: 'Mốc thời gian: $label',
      child: Container(
        margin: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.amber.shade100,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.amber.shade300, width: 1),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today_rounded, size: 16, color: _amberDark),
            const SizedBox(width: 8),
            Text(
              label,
              style: GoogleFonts.lexend(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: _textDark,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryCard(_HistoryItem item, TextTheme textTheme) {
    final String durationDisplay = (item.durationSeconds != null && item.durationSeconds! > 0)
        ? _formatPosition(item.durationSeconds!)
        : _formatPosition(item.lastPositionSeconds);

    final String listenPosText = item.lastPositionSeconds > 0
        ? 'Đã nghe đến ${_formatPosition(item.lastPositionSeconds)} / $durationDisplay'
        : 'Thời lượng: $durationDisplay';

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder, width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: Colors.transparent,
          child: Semantics(
            container: true,
            button: true,
            label:
                'Bài học: ${item.title}. Kênh phát: ${item.channelName}. Thời lượng audio: $durationDisplay. $listenPosText. Nghe lúc: ${_formatExactTime(item.listenedAt)}. Chạm đúp để phát tiếp.',
            child: InkWell(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AudioScreenWidget(lessonId: item.lessonId),
                  ),
                );
              },
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Row(
                  children: [
                    // Nội dung Bài học
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: _textDark,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(
                                Icons.record_voice_over_rounded,
                                size: 15,
                                color: _authorIndigo,
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  item.channelName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: _authorIndigo,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (item.description.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              item.description,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(
                                Icons.access_time_rounded,
                                size: 13,
                                color: Colors.grey.shade500,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  'Nghe lúc ${_formatExactTime(item.listenedAt)} • $listenPosText',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),

                    // Nút Play Hallmark màu Vàng & Thời gian nghe
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _amberAccent,
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x25FACC15),
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.play_arrow_rounded,
                            size: 30,
                            color: _textDark,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          durationDisplay,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: _amberDark,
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
  }

  Widget _buildEmptyState(TextTheme textTheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                color: Color(0xFFFEF3C7),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.history_toggle_off_rounded,
                size: 40,
                color: _amberDark,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Lịch sử nghe trống',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Các bài giảng hoặc audio bạn đã nghe sẽ hiển thị ở đây theo ngày để bạn tiện phát tiếp.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: Colors.grey.shade600,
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
    this.durationSeconds,
    required this.listenedAt,
  });

  final String lessonId;
  final String title;
  final String channelName;
  final String description;
  final int lastPositionSeconds;
  final int? durationSeconds;
  final DateTime listenedAt;
}

class _FlatHistoryEntry {
  const _FlatHistoryEntry._({this.isHeader = false, this.dateLabel, this.item});

  factory _FlatHistoryEntry.header(String label) =>
      _FlatHistoryEntry._(isHeader: true, dateLabel: label);

  factory _FlatHistoryEntry.item(_HistoryItem item) =>
      _FlatHistoryEntry._(isHeader: false, item: item);

  final bool isHeader;
  final String? dateLabel;
  final _HistoryItem? item;
}
