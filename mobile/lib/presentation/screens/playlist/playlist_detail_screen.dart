import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/services/supabase_service.dart';
import '../../../core/utils/app_navigator.dart';
import '../../widgets/accessible_action_button.dart';
import '../audio/audio_screen.dart';

/// Item bài học trong Danh sách phát
class _PlaylistItem {
  const _PlaylistItem({
    required this.playlistItemId,
    required this.lessonId,
    required this.title,
    this.creatorName,
    this.durationSeconds,
    this.listenCount,
  });

  final String playlistItemId;
  final String lessonId;
  final String title;
  final String? creatorName;
  final int? durationSeconds;
  final int? listenCount;
}

/// Màn hình Chi tiết Danh sách phát — Hiển thị các bài audio có trong danh sách phát.
class PlaylistDetailScreen extends StatefulWidget {
  const PlaylistDetailScreen({
    super.key,
    required this.playlistId,
    required this.playlistName,
    this.isDefaultFavorite = false,
  });

  final String playlistId;
  final String playlistName;
  final bool isDefaultFavorite;

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  static const Color _primaryBlue = Color(0xFF392ACA);
  static const Color _dangerRed = Color(0xFFDF1519);

  bool _isLoading = true;
  String? _error;
  List<_PlaylistItem> _items = <_PlaylistItem>[];

  @override
  void initState() {
    super.initState();
    _loadPlaylistItems();
  }

  Future<void> _loadPlaylistItems() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // Step 1: Lấy danh sách item từ playlist_items
      final playlistItemsResponse = await SupabaseService.client
          .from('playlist_items')
          .select('id, lesson_id, added_at')
          .eq('playlist_id', widget.playlistId)
          .order('added_at', ascending: false);

      final rawItems = List<Map<String, dynamic>>.from(playlistItemsResponse as List);
      if (rawItems.isEmpty) {
        if (!mounted) return;
        setState(() {
          _items = [];
          _isLoading = false;
        });
        SemanticsService.announce(
          'Danh sách phát ${widget.playlistName} chưa có bài audio nào.',
          TextDirection.ltr,
        );
        return;
      }

      final lessonIds = rawItems
          .map((e) => e['lesson_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();

      if (lessonIds.isEmpty) {
        if (!mounted) return;
        setState(() {
          _items = [];
          _isLoading = false;
        });
        return;
      }

      // Step 2: Lấy thông tin lessons bằng .inFilter()
      final lessonsResponse = await SupabaseService.client
          .from('lessons')
          .select('id, title, duration_seconds, listen_count, creator_id')
          .inFilter('id', lessonIds);

      final rawLessons = List<Map<String, dynamic>>.from(lessonsResponse as List);
      final lessonMap = <String, Map<String, dynamic>>{};
      for (final l in rawLessons) {
        final id = l['id']?.toString() ?? '';
        if (id.isNotEmpty) lessonMap[id] = l;
      }

      // Step 3: Lấy thông tin tác giả profiles
      final creatorIds = rawLessons
          .map((e) => e['creator_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();

      final creatorNames = <String, String>{};
      if (creatorIds.isNotEmpty) {
        final profilesResponse = await SupabaseService.client
            .from('profiles')
            .select('id, full_name')
            .inFilter('id', creatorIds);

        for (final p in List<Map<String, dynamic>>.from(profilesResponse as List)) {
          final pId = p['id']?.toString() ?? '';
          final name = (p['full_name'] as String?)?.trim();
          if (pId.isNotEmpty && name != null) creatorNames[pId] = name;
        }
      }

      final items = <_PlaylistItem>[];
      for (final raw in rawItems) {
        final itemId = raw['id']?.toString() ?? '';
        final lessonId = raw['lesson_id']?.toString() ?? '';
        final lesson = lessonMap[lessonId];

        if (lesson != null) {
          final title = (lesson['title'] as String?)?.trim() ?? 'Bài audio không tên';
          final duration = lesson['duration_seconds'] as int?;
          final listenCount = lesson['listen_count'] as int?;
          final creatorId = lesson['creator_id']?.toString() ?? '';
          final creatorName = creatorNames[creatorId];

          items.add(
            _PlaylistItem(
              playlistItemId: itemId,
              lessonId: lessonId,
              title: title,
              creatorName: creatorName,
              durationSeconds: duration,
              listenCount: listenCount,
            ),
          );
        }
      }

      if (!mounted) return;
      setState(() {
        _items = items;
        _isLoading = false;
      });

      SemanticsService.announce(
        'Danh sách phát ${widget.playlistName} có ${_items.length} bài audio.',
        TextDirection.ltr,
      );
    } catch (e) {
      debugPrint('[PlaylistDetailScreen] Lỗi tải bài học danh sách phát: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Có lỗi xảy ra khi tải bài học trong danh sách phát.';
      });
      HapticFeedback.vibrate();
    }
  }

  Future<void> _removeLessonFromPlaylist(_PlaylistItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa bài học'),
        content: Text('Bạn có muốn xóa bài "${item.title}" khỏi danh sách phát "${widget.playlistName}"?'),
        actions: [
          TextButton(
            onPressed: () {
              HapticFeedback.lightImpact();
              Navigator.of(dialogContext).pop(false);
            },
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _dangerRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              HapticFeedback.mediumImpact();
              Navigator.of(dialogContext).pop(true);
            },
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await SupabaseService.client
          .from('playlist_items')
          .delete()
          .eq('id', item.playlistItemId);

      HapticFeedback.mediumImpact();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã xóa bài "${item.title}" khỏi danh sách phát.')),
      );

      SemanticsService.announce(
        'Đã xóa bài ${item.title} khỏi danh sách phát thành công.',
        TextDirection.ltr,
      );

      _loadPlaylistItems();
    } catch (e) {
      debugPrint('[PlaylistDetailScreen] Lỗi xóa bài: $e');
      HapticFeedback.vibrate();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Xóa thất bại, vui lòng thử lại.')),
      );
    }
  }

  Future<void> _deletePlaylist() async {
    if (widget.isDefaultFavorite) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa danh sách phát'),
        content: Text('Bạn có chắc chắn muốn xóa danh sách phát "${widget.playlistName}"? Tất cả bài học trong danh sách này sẽ bị bỏ.'),
        actions: [
          TextButton(
            onPressed: () {
              HapticFeedback.lightImpact();
              Navigator.of(dialogContext).pop(false);
            },
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _dangerRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              HapticFeedback.mediumImpact();
              Navigator.of(dialogContext).pop(true);
            },
            child: const Text('Xóa hẳn'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await SupabaseService.client
          .from('playlists')
          .delete()
          .eq('id', widget.playlistId);

      HapticFeedback.mediumImpact();
      if (!mounted) return;

      SemanticsService.announce(
        'Đã xóa danh sách phát ${widget.playlistName} thành công.',
        TextDirection.ltr,
      );

      Navigator.of(context).pop(true);
    } catch (e) {
      debugPrint('[PlaylistDetailScreen] Lỗi xóa danh sách phát: $e');
      HapticFeedback.vibrate();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Xóa danh sách phát thất bại, vui lòng thử lại.')),
      );
    }
  }

  void _playLesson(_PlaylistItem item) {
    HapticFeedback.lightImpact();
    SemanticsService.announce(
      'Mở phát bài audio ${item.title}',
      TextDirection.ltr,
    );

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AudioScreenWidget(lessonId: item.lessonId),
      ),
    );
  }

  String _formatDuration(int? seconds) {
    if (seconds == null || seconds <= 0) return '00:00';
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F1FA),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: AppBar(
          backgroundColor: _primaryBlue,
          leading: AccessibleActionButton(
            icon: Icons.arrow_back,
            semanticLabel: 'Quay lại danh sách phát',
            buttonSize: 40,
            fillColor: Colors.transparent,
            onPressed: () {
              AppNavigator.goBack(context);
            },
          ),
          centerTitle: true,
          title: Semantics(
            header: true,
            label: 'Danh sách phát ${widget.playlistName}',
            child: ExcludeSemantics(
              child: Text(
                widget.playlistName,
                style: textTheme.headlineMedium?.copyWith(
                  fontFamily: GoogleFonts.roboto().fontFamily,
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          actions: [
            if (!widget.isDefaultFavorite)
              Semantics(
                button: true,
                label: 'Xóa danh sách phát ${widget.playlistName}',
                hint: 'Chạm đúp để xóa danh sách phát này',
                child: IconButton(
                  icon: const Icon(Icons.delete_forever_rounded, color: Colors.white),
                  onPressed: _deletePlaylist,
                ),
              ),
          ],
        ),
      ),
      body: SafeArea(
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          label: 'Chi tiết danh sách phát ${widget.playlistName}',
          child: _buildBody(textTheme),
        ),
      ),
    );
  }

  Widget _buildBody(TextTheme textTheme) {
    if (_isLoading) {
      return Center(
        child: Semantics(
          label: 'Đang tải danh sách bài học',
          child: const CircularProgressIndicator(color: _primaryBlue),
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: textTheme.bodyLarge?.copyWith(
                  fontFamily: GoogleFonts.inter().fontFamily,
                  color: Colors.red.shade700,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  _loadPlaylistItems();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      );
    }

    if (_items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const ExcludeSemantics(
                child: Icon(
                  Icons.queue_music_rounded,
                  size: 64,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Danh sách phát trống',
                style: textTheme.titleLarge?.copyWith(
                  fontFamily: GoogleFonts.roboto().fontFamily,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Chưa có bài audio nào trong danh sách phát này. Bạn có thể thêm bài học vào danh sách phát khi nghe audio.',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  fontFamily: GoogleFonts.inter().fontFamily,
                  color: Colors.grey.shade700,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: _items.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Semantics(
              header: true,
              label: 'Có tất cả ${_items.length} bài audio',
              child: ExcludeSemantics(
                child: Text(
                  'Danh sách bài audio (${_items.length}):',
                  style: textTheme.titleMedium?.copyWith(
                    fontFamily: GoogleFonts.roboto().fontFamily,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
            ),
          );
        }

        final item = _items[index - 1];

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: MergeSemantics(
              child: Semantics(
                container: true,
                button: true,
                label:
                    'Bài ${item.title}. ${item.creatorName != null ? "Kênh ${item.creatorName}." : ""} Thời lượng ${_formatDuration(item.durationSeconds)}. Chạm hai lần để nghe bài học này.',
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _playLesson(item),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        // Icon phát nhạc
                        ExcludeSemantics(
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _primaryBlue.withOpacity(0.1),
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: _primaryBlue,
                              size: 28,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),

                        // Thông tin bài học
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: textTheme.titleMedium?.copyWith(
                                  fontFamily: GoogleFonts.roboto().fontFamily,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  if (item.creatorName != null) ...[
                                    Text(
                                      item.creatorName!,
                                      style: textTheme.bodySmall?.copyWith(
                                        fontFamily: GoogleFonts.inter().fontFamily,
                                        color: Colors.grey.shade700,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  Text(
                                    '⏱ ${_formatDuration(item.durationSeconds)}',
                                    style: textTheme.bodySmall?.copyWith(
                                      fontFamily: GoogleFonts.inter().fontFamily,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Nút xóa khỏi danh sách phát
                        Semantics(
                          button: true,
                          label: 'Xóa bài ${item.title} khỏi danh sách phát',
                          hint: 'Chạm đúp để xóa bài học này khỏi danh sách phát',
                          child: IconButton(
                            icon: const Icon(
                              Icons.remove_circle_outline_rounded,
                              color: Colors.redAccent,
                            ),
                            onPressed: () => _removeLessonFromPlaylist(item),
                          ),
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
    );
  }
}
