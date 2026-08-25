import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../accessibility/app_context_collector.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/utils/app_formatter.dart';
import '../../../core/utils/app_navigator.dart';
import '../../widgets/skeleton_loading.dart';
import '../audio/audio_screen.dart';
import '../favorite/favorite_tab.dart';

/// Item bài học trong Danh sách phát
class _PlaylistItem {
  const _PlaylistItem({
    required this.playlistItemId,
    required this.lessonId,
    required this.title,
    this.creatorName,
    this.durationSeconds,
    this.listenCount,
    this.likeCount,
  });

  final String playlistItemId;
  final String lessonId;
  final String title;
  final String? creatorName;
  final int? durationSeconds;
  final int? listenCount;
  final int? likeCount;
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

  static VoidCallback? activeRefreshHandler;
  static void Function(String lessonId)? activeRemoveItemHandler;

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  static const Color _primaryBlue = Color(0xFFFACC15);
  static const Color _dangerRed = Color(0xFFDF1519);

  bool _isLoading = true;
  String? _error;
  List<_PlaylistItem> _items = <_PlaylistItem>[];

  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    AppContextCollector.instance.registerScrollController(_scrollController, screenKey: 'playlist_detail');
    AppContextCollector.instance.setCurrentScreen('playlist_detail', channelName: widget.playlistName);
    PlaylistDetailScreen.activeRefreshHandler = () {
      if (mounted) {
        _loadPlaylistItems();
      }
    };
    PlaylistDetailScreen.activeRemoveItemHandler = (String lessonId) {
      if (mounted) {
        setState(() {
          _items.removeWhere((item) => item.lessonId == lessonId);
        });
        final updatedMaps = _items.map((e) => {
          'id': e.lessonId,
          'title': e.title,
          'creatorName': e.creatorName,
          'playlistItemId': e.playlistItemId,
        }).toList();
        AppContextCollector.instance.setVisibleAudioItems(updatedMaps);
        AppContextCollector.instance.setActivePlaylist(widget.playlistName, updatedMaps, id: widget.playlistId);
      }
    };
    _loadPlaylistItems();
  }

  @override
  void dispose() {
    PlaylistDetailScreen.activeRefreshHandler = null;
    PlaylistDetailScreen.activeRemoveItemHandler = null;
    AppContextCollector.instance.unregisterScrollController(_scrollController, screenKey: 'playlist_detail');
    _scrollController.dispose();
    AppContextCollector.instance.setActivePlaylist(null, []);
    AppContextCollector.instance.resetToCurrentTabScreen();
    super.dispose();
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

      final likeCounts = <String, int>{};
      if (lessonIds.isNotEmpty) {
        final likeRes = await SupabaseService.client
            .from('playlist_items')
            .select('lesson_id, playlists!inner(is_default_favorite)')
            .inFilter('lesson_id', lessonIds)
            .eq('playlists.is_default_favorite', true);

        for (final row in List<Map<String, dynamic>>.from(likeRes as List)) {
          final lId = row['lesson_id']?.toString() ?? '';
          if (lId.isNotEmpty) {
            likeCounts[lId] = (likeCounts[lId] ?? 0) + 1;
          }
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
          final likeCount = likeCounts[lessonId] ?? 0;

          items.add(
            _PlaylistItem(
              playlistItemId: itemId,
              lessonId: lessonId,
              title: title,
              creatorName: creatorName,
              durationSeconds: duration,
              listenCount: listenCount,
              likeCount: likeCount,
            ),
          );
        }
      }

      if (!mounted) return;
      setState(() {
        _items = items;
        _isLoading = false;
      });

      final itemMaps = _items.map((e) => {
        'id': e.lessonId,
        'title': e.title,
        'creatorName': e.creatorName,
        'playlistItemId': e.playlistItemId,
      }).toList();

      AppContextCollector.instance.setVisibleAudioItems(itemMaps);
      AppContextCollector.instance.setActivePlaylist(widget.playlistName, itemMaps, id: widget.playlistId);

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

      FavoriteTab.markDirty();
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        actionsPadding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        title: Text(
          'Xóa danh sách phát',
          style: GoogleFonts.lexend(
            fontWeight: FontWeight.bold,
            fontSize: 20,
            color: const Color(0xFF111827),
          ),
        ),
        content: SizedBox(
          width: MediaQuery.of(dialogContext).size.width,
          child: Text(
            'Bạn có chắc chắn muốn xóa danh sách phát "${widget.playlistName}"? Tất cả bài học trong danh sách này sẽ bị bỏ.',
            style: GoogleFonts.lexend(
              fontSize: 16,
              color: const Color(0xFF111827),
              height: 1.4,
            ),
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            ),
            onPressed: () {
              HapticFeedback.lightImpact();
              Navigator.of(dialogContext).pop(false);
            },
            child: Text(
              'Hủy',
              style: GoogleFonts.lexend(
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
                fontSize: 17,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _dangerRed,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              elevation: 2,
            ),
            onPressed: () {
              HapticFeedback.mediumImpact();
              Navigator.of(dialogContext).pop(true);
            },
            child: Text(
              'Xóa',
              style: GoogleFonts.lexend(fontWeight: FontWeight.bold, fontSize: 17),
            ),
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

      FavoriteTab.markDirty();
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
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF111827)),
            onPressed: () => AppNavigator.goBack(context),
          ),
          centerTitle: true,
          title: Semantics(
            header: true,
            label: 'Danh sách phát ${widget.playlistName}',
            child: ExcludeSemantics(
              child: Text(
                widget.playlistName,
                style: textTheme.headlineMedium?.copyWith(
                  fontFamily: GoogleFonts.inter().fontFamily,
                  color: const Color(0xFF111827),
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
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
                  icon: const Icon(Icons.delete_forever_rounded, color: Color(0xFF111827)),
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
      return const PlaylistDetailSkeleton();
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
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: _items.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          final headerText = widget.isDefaultFavorite
              ? 'Danh sách bài audio (${_items.length}):'
              : 'Danh sách audio (${_items.length}):';

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Semantics(
              header: true,
              label: 'Có tất cả ${_items.length} bài audio',
              child: ExcludeSemantics(
                child: Text(
                  headerText,
                  style: textTheme.titleMedium?.copyWith(
                    fontFamily: GoogleFonts.lexend().fontFamily,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: const Color(0xFF111827),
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
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE5E7EB), width: 1.2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x06000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Material(
              color: Colors.transparent,
              child: Semantics(
                container: true,
                button: true,
                label:
                    'Bài ${item.title}. ${item.creatorName != null ? "Kênh ${item.creatorName}." : ""} ${item.listenCount ?? 0} lượt nghe. ${item.likeCount ?? 0} lượt thích. Thời lượng ${formatDurationSpoken(item.durationSeconds)}.',
                hint: 'Chạm đúp để nghe bài học này.',
                onTap: () => _playLesson(item),
                child: ExcludeSemantics(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _playLesson(item),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          // Nút phát Vàng tròn nổi bật (Đồng nhất với HomeTab)
                          ExcludeSemantics(
                            child: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(0xFFFACC15),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFFACC15).withValues(alpha: 0.35),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                color: Color(0xFF111827),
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
                                // 1. Tên bài học (Màu đen sẫm)
                                Text(
                                  item.title,
                                  style: GoogleFonts.inter(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF111827),
                                    height: 1.25,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),

                                // 2. Tác giả / Kênh phát (Màu xanh chàm)
                                if (item.creatorName != null && item.creatorName!.isNotEmpty) ...[
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.record_voice_over_rounded,
                                        size: 14,
                                        color: Color(0xFF00897B),
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          item.creatorName!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: const Color(0xFF00897B),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                ],

                                // 3. Thông tin lượt nghe (màu đen), lượt thích (màu đỏ), thời lượng
                                Row(
                                  children: [
                                    // Lượt nghe
                                    const Icon(
                                      Icons.headphones_rounded,
                                      size: 13,
                                      color: Color(0xFF111827),
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      '${item.listenCount ?? 0}',
                                      style: GoogleFonts.inter(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF111827),
                                      ),
                                    ),
                                    const SizedBox(width: 12),

                                    // Lượt thích
                                    const Icon(
                                      Icons.favorite_rounded,
                                      size: 13,
                                      color: Color(0xFFDC2626),
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      '${item.likeCount ?? 0}',
                                      style: GoogleFonts.inter(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFFDC2626),
                                      ),
                                    ),

                                    // Thời lượng
                                    if (item.durationSeconds != null) ...[
                                      const SizedBox(width: 12),
                                      const Icon(
                                        Icons.access_time_rounded,
                                        size: 13,
                                        color: Color(0xFF4B5563),
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        _formatDuration(item.durationSeconds),
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: const Color(0xFF4B5563),
                                        ),
                                      ),
                                    ],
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
          ),
        );
      },
    );
  }
}

/// Skeleton Loading Animation Widget cho Tab Yêu thích / Danh sách phát (Hallmark Redesign)
class _PlaylistSkeletonWidget extends StatefulWidget {
  const _PlaylistSkeletonWidget();

  @override
  State<_PlaylistSkeletonWidget> createState() => _PlaylistSkeletonWidgetState();
}

class _PlaylistSkeletonWidgetState extends State<_PlaylistSkeletonWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.35, end: 0.95).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _buildBox({required double width, required double height, double borderRadius = 8, Color? color}) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        final baseColor = color ?? const Color(0xFFE2E8F0);
        return Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: baseColor.withValues(alpha: _animation.value),
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header Info Card Skeleton
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5E3ED)),
          ),
          child: Row(
            children: [
              _buildBox(width: 48, height: 48, borderRadius: 12),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildBox(width: 160, height: 18, borderRadius: 6),
                    const SizedBox(height: 8),
                    _buildBox(width: 100, height: 13, borderRadius: 4),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // List Items Skeleton (4 items)
        ...List.generate(4, (index) {
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE5E3ED)),
            ),
            child: Row(
              children: [
                _buildBox(width: 48, height: 48, borderRadius: 24),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildBox(width: double.infinity, height: 16, borderRadius: 6),
                      const SizedBox(height: 8),
                      _buildBox(width: 120, height: 13, borderRadius: 4),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _buildBox(width: 40, height: 26, borderRadius: 8),
              ],
            ),
          );
        }),
      ],
    );
  }
}
