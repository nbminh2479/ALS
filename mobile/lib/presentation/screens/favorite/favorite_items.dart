import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../config/routes/app_routes.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/utils/app_formatter.dart';
import '../../../core/utils/app_navigator.dart';
import '../../widgets/accessible_action_button.dart';
import '../audio/audio_screen.dart';

/// Item bài học yêu thích
class _FavoriteLessonItem {
  const _FavoriteLessonItem({
    required this.playlistItemId,
    required this.lessonId,
    required this.title,
    this.creatorName,
    this.durationSeconds,
    this.listenCount,
    this.likeCount,
    required this.addedAt,
  });

  final String playlistItemId;
  final String lessonId;
  final String title;
  final String? creatorName;
  final int? durationSeconds;
  final int? listenCount;
  final int? likeCount;
  final DateTime addedAt;
}

class FavorieItemsWidget extends StatefulWidget {
  const FavorieItemsWidget({
    super.key,
    this.playlistId,
    this.playlistName,
  });

  final String? playlistId;
  final String? playlistName;

  static String routeName = 'FavorieItems';
  static String routePath = AppRoutes.favorites;

  @override
  State<FavorieItemsWidget> createState() => _FavorieItemsWidgetState();
}

class _FavorieItemsWidgetState extends State<FavorieItemsWidget> {
  late final TextEditingController _searchFieldTextController;
  late final FocusNode _searchFieldFocusNode;
  String _sortValue = 'Mới nhất';

  bool _isLoading = true;
  String? _error;
  String _displayPlaylistName = 'Danh sách phát yêu thích';
  List<_FavoriteLessonItem> _allItems = <_FavoriteLessonItem>[];

  final scaffoldKey = GlobalKey<ScaffoldState>();

  static const Color _primaryBlue = Color(0xFF392ACA);
  static const Color _dangerRed = Color(0xFFDF1519);

  static const List<String> _sortOptions = ['Mới nhất', 'Cũ nhất'];

  @override
  void initState() {
    super.initState();
    _searchFieldTextController = TextEditingController();
    _searchFieldFocusNode = FocusNode();
    _searchFieldTextController.addListener(_onSearchChanged);
    _loadFavoriteItems();
  }

  @override
  void dispose() {
    _searchFieldTextController.removeListener(_onSearchChanged);
    _searchFieldTextController.dispose();
    _searchFieldFocusNode.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() {});
  }

  Future<void> _loadFavoriteItems() async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) {
      setState(() {
        _isLoading = false;
        _error = 'Vui lòng đăng nhập để xem danh sách phát yêu thích.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      String? targetPlaylistId = widget.playlistId;

      if (targetPlaylistId == null || targetPlaylistId.isEmpty) {
        // Lấy danh sách phát Yêu thích mặc định
        final playlistRes = await SupabaseService.client
            .from('playlists')
            .select('id, name')
            .eq('owner_id', userId)
            .eq('is_default_favorite', true)
            .maybeSingle();

        if (playlistRes != null && playlistRes['id'] != null) {
          targetPlaylistId = playlistRes['id'].toString();
          _displayPlaylistName = (playlistRes['name'] as String?) ?? 'Yêu thích';
        }
      } else if (widget.playlistName != null && widget.playlistName!.isNotEmpty) {
        _displayPlaylistName = widget.playlistName!;
      }

      if (targetPlaylistId == null || targetPlaylistId.isEmpty) {
        if (!mounted) return;
        setState(() {
          _allItems = [];
          _isLoading = false;
        });
        return;
      }

      // Step 1: Lấy danh sách item từ playlist_items
      final response = await SupabaseService.client
          .from('playlist_items')
          .select('id, lesson_id, added_at')
          .eq('playlist_id', targetPlaylistId)
          .order('added_at', ascending: false);

      final rawList = List<Map<String, dynamic>>.from(response as List);
      if (rawList.isEmpty) {
        if (!mounted) return;
        setState(() {
          _allItems = [];
          _isLoading = false;
        });
        return;
      }

      final lessonIds = rawList
          .map((e) => e['lesson_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();

      if (lessonIds.isEmpty) {
        if (!mounted) return;
        setState(() {
          _allItems = [];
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

      // Step 4: Lấy lượt thích (từ playlist_items với is_default_favorite = true)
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

      final items = <_FavoriteLessonItem>[];
      for (final raw in rawList) {
        final itemId = raw['id']?.toString() ?? '';
        final addedAtStr = raw['added_at'] as String?;
        final addedAt = addedAtStr != null ? DateTime.parse(addedAtStr) : DateTime.now();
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
            _FavoriteLessonItem(
              playlistItemId: itemId,
              lessonId: lessonId,
              title: title,
              creatorName: creatorName,
              durationSeconds: duration,
              listenCount: listenCount,
              likeCount: likeCount,
              addedAt: addedAt,
            ),
          );
        }
      }

      if (!mounted) return;
      setState(() {
        _allItems = items;
        _isLoading = false;
      });

      SemanticsService.announce(
        'Đã tải ${_allItems.length} bài audio trong $_displayPlaylistName.',
        TextDirection.ltr,
      );
    } catch (e) {
      debugPrint('[FavorieItemsWidget] Lỗi tải dữ liệu: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Có lỗi xảy ra khi tải bài học yêu thích.';
      });
      HapticFeedback.vibrate();
    }
  }

  List<_FavoriteLessonItem> get _filteredAndSortedItems {
    final query = _searchFieldTextController.text.trim().toLowerCase();
    var list = _allItems.where((item) {
      if (query.isEmpty) return true;
      final matchTitle = item.title.toLowerCase().contains(query);
      final matchCreator = (item.creatorName ?? '').toLowerCase().contains(query);
      return matchTitle || matchCreator;
    }).toList();

    if (_sortValue == 'Cũ nhất') {
      list.sort((a, b) => a.addedAt.compareTo(b.addedAt));
    } else {
      list.sort((a, b) => b.addedAt.compareTo(a.addedAt));
    }

    return list;
  }

  void _playLesson(_FavoriteLessonItem item) {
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

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    final displayedItems = _filteredAndSortedItems;

    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
        FocusManager.instance.primaryFocus?.unfocus();
      },
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: const Color(0xFFF3F1FA),
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: AppBar(
            backgroundColor: _primaryBlue,
            automaticallyImplyLeading: false,
            centerTitle: true,
            title: Semantics(
              header: true,
              namesRoute: true,
              label: _displayPlaylistName,
              child: ExcludeSemantics(
                child: Text(
                  _displayPlaylistName,
                  style: textTheme.headlineMedium?.copyWith(
                    fontFamily: GoogleFonts.roboto().fontFamily,
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            elevation: 2,
          ),
        ),
        body: SafeArea(
          top: true,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final contentWidth = constraints.maxWidth.clamp(320.0, 720.0).toDouble();
              final searchBarHeight = (contentWidth * 0.16).clamp(54.0, 68.0).toDouble();
              final searchFieldWidth = (contentWidth - 140).clamp(170.0, 520.0).toDouble();
              final actionButtonSize = (contentWidth * 0.12).clamp(42.0, 52.0).toDouble();
              final sectionSpacing = (contentWidth * 0.03).clamp(10.0, 18.0).toDouble();

              return Semantics(
                container: true,
                explicitChildNodes: true,
                label: 'Màn hình danh sách bài học $_displayPlaylistName',
                child: Center(
                  child: SizedBox(
                    width: contentWidth,
                    child: Column(
                      children: [
                        // Thanh Tìm kiếm & Nút Back
                        Container(
                          height: searchBarHeight,
                          color: colorScheme.surface,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Row(
                            children: [
                              AccessibleActionButton(
                                icon: Icons.arrow_back,
                                semanticLabel: 'Quay lại',
                                buttonSize: actionButtonSize,
                                fillColor: _primaryBlue,
                                borderRadius: 8,
                                onPressed: () {
                                  AppNavigator.goBack(context);
                                },
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Semantics(
                                  textField: true,
                                  label: 'Ô tìm kiếm bài học yêu thích',
                                  hint: 'Nhập tên bài học hoặc kênh để tìm kiếm',
                                  child: SizedBox(
                                    width: searchFieldWidth,
                                    child: TextFormField(
                                      controller: _searchFieldTextController,
                                      focusNode: _searchFieldFocusNode,
                                      autofocus: false,
                                      decoration: InputDecoration(
                                        isDense: true,
                                        hintText: 'Nhập nội dung cần tìm',
                                        hintStyle: textTheme.labelMedium?.copyWith(
                                          fontFamily: GoogleFonts.inter().fontFamily,
                                          fontSize: 16,
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderSide: const BorderSide(
                                            color: _primaryBlue,
                                            width: 1,
                                          ),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderSide: const BorderSide(
                                            color: _primaryBlue,
                                            width: 2,
                                          ),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        filled: true,
                                        fillColor: colorScheme.surface,
                                      ),
                                      style: textTheme.bodyMedium?.copyWith(
                                        fontFamily: GoogleFonts.roboto().fontFamily,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: sectionSpacing),

                        // Body danh sách bài học
                        Expanded(
                          child: Container(
                            color: colorScheme.surface,
                            child: _isLoading
                                ? Center(
                                    child: Semantics(
                                      label: 'Đang tải danh sách bài học',
                                      child: const CircularProgressIndicator(color: _primaryBlue),
                                    ),
                                  )
                                : _error != null
                                    ? Center(
                                        child: Text(
                                          _error!,
                                          style: const TextStyle(color: Colors.red),
                                        ),
                                      )
                                    : ListView(
                                        padding: EdgeInsets.all(sectionSpacing),
                                        children: [
                                          // Dropdown Sắp xếp
                                          Semantics(
                                            label: 'Bộ lọc sắp xếp danh sách',
                                            child: SizedBox(
                                              width: 220,
                                              child: DropdownButtonFormField<String>(
                                                value: _sortValue,
                                                decoration: InputDecoration(
                                                  hintText: 'Bộ lọc',
                                                  enabledBorder: OutlineInputBorder(
                                                    borderSide: const BorderSide(
                                                      color: _primaryBlue,
                                                      width: 1,
                                                    ),
                                                    borderRadius: BorderRadius.circular(8),
                                                  ),
                                                  contentPadding: const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 10,
                                                  ),
                                                ),
                                                icon: Icon(
                                                  Icons.keyboard_arrow_down_rounded,
                                                  color: colorScheme.onSurface,
                                                ),
                                                items: _sortOptions
                                                    .map(
                                                      (option) => DropdownMenuItem<String>(
                                                        value: option,
                                                        child: Text(option),
                                                      ),
                                                    )
                                                    .toList(),
                                                onChanged: (value) {
                                                  if (value == null) return;
                                                  HapticFeedback.lightImpact();
                                                  setState(() {
                                                    _sortValue = value;
                                                  });
                                                },
                                              ),
                                            ),
                                          ),
                                          SizedBox(height: sectionSpacing),

                                          if (displayedItems.isEmpty)
                                            Padding(
                                              padding: const EdgeInsets.symmetric(vertical: 40),
                                              child: Text(
                                                'Không có bài học nào khớp với tìm kiếm.',
                                                textAlign: TextAlign.center,
                                                style: textTheme.bodyMedium?.copyWith(
                                                  fontFamily: GoogleFonts.inter().fontFamily,
                                                  color: Colors.grey.shade600,
                                                ),
                                              ),
                                            )
                                          else
                                            ...displayedItems.map(
                                              (item) => Container(
                                                margin: const EdgeInsets.symmetric(vertical: 4),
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
                                                      label:
                                                          'Bài học ${item.title}. ${item.creatorName != null ? "Kênh: ${item.creatorName}." : ""} ${item.listenCount ?? 0} lượt nghe. ${item.likeCount ?? 0} lượt thích. Thời lượng ${formatDurationSpoken(item.durationSeconds)}.',
                                                      hint: 'Chạm đúp để nghe bài học này.',
                                                      onTap: () => _playLesson(item),
                                                      child: ExcludeSemantics(
                                                        child: InkWell(
                                                          onTap: () => _playLesson(item),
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
                                                                            size: 14,
                                                                            color: Color(0xFFD81B60),
                                                                          ),
                                                                          const SizedBox(width: 4),
                                                                          Expanded(
                                                                            child: Text(
                                                                              item.creatorName ?? 'Kênh ẩn danh',
                                                                              maxLines: 1,
                                                                              overflow: TextOverflow.ellipsis,
                                                                              style: GoogleFonts.inter(
                                                                                fontSize: 13,
                                                                                fontWeight: FontWeight.w600,
                                                                                color: const Color(0xFFD81B60),
                                                                              ),
                                                                            ),
                                                                          ),
                                                                        ],
                                                                      ),
                                                                      const SizedBox(height: 4),
                                                                      Row(
                                                                        children: [
                                                                          const Icon(
                                                                            Icons.headphones_rounded,
                                                                            size: 12,
                                                                            color: Color(0xFF6B7280),
                                                                          ),
                                                                          const SizedBox(width: 3),
                                                                          Text(
                                                                            '${item.listenCount ?? 0}',
                                                                            style: GoogleFonts.inter(
                                                                              fontSize: 12,
                                                                              color: Color(0xFF6B7280),
                                                                              fontWeight: FontWeight.w600,
                                                                            ),
                                                                          ),
                                                                          const SizedBox(width: 10),
                                                                          const Icon(
                                                                            Icons.favorite_rounded,
                                                                            size: 12,
                                                                            color: Color(0xFFDC2626),
                                                                          ),
                                                                          const SizedBox(width: 3),
                                                                          Text(
                                                                            '${item.likeCount ?? 0}',
                                                                            style: GoogleFonts.inter(
                                                                              fontSize: 12,
                                                                              color: Color(0xFF6B7280),
                                                                              fontWeight: FontWeight.w600,
                                                                            ),
                                                                          ),
                                                                        ],
                                                                      ),
                                                                    ],
                                                                  ),
                                                                ),
                                                                const SizedBox(width: 12),

                                                                // Icon Play
                                                                Container(
                                                                  width: 42,
                                                                  height: 42,
                                                                  decoration: const BoxDecoration(
                                                                    shape: BoxShape.circle,
                                                                    color: Color(0xFFD81B60),
                                                                  ),
                                                                  child: const Icon(
                                                                    Icons.play_arrow_rounded,
                                                                    size: 24,
                                                                    color: Colors.white,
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
                                              ),
                                            ),
                                        ],
                                      ),
                          ),
                        ),
                        SizedBox(height: sectionSpacing),

                        AccessibleActionButton(
                          icon: Icons.exit_to_app,
                          semanticLabel: 'Thoát ứng dụng',
                          buttonSize: actionButtonSize + 4,
                          fillColor: _dangerRed,
                          borderRadius: 8,
                          onPressed: () {
                            AppNavigator.exitApp();
                          },
                        ),
                        SizedBox(height: sectionSpacing),
                      ],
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
}
