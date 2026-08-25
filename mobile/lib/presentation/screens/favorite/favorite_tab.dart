/* Hallmark · redesign: FavoriteTab · accessibility: high contrast, 56dp touch targets, semantic grouping, haptic feedback */

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../accessibility/app_context_collector.dart';
import '../../../data/models/playlist_model.dart';
import '../../../core/services/supabase_service.dart';
import '../../widgets/skeleton_loading.dart';
import '../playlist/playlist_detail_screen.dart';

/// Tab Yêu thích — Hiển thị các Danh sách phát và tạo danh sách phát mới.
/// Thiết kế tối ưu trợ năng cho người khiếm thị & người dùng thông thường.
class FavoriteTab extends StatefulWidget {
  const FavoriteTab({super.key});

  static bool isDirty = false;
  static final ValueNotifier<int> refreshNotifier = ValueNotifier<int>(0);
  static List<PlaylistModel>? _cachedPlaylists;
  static String? _cachedUserId;

  static void markDirty() {
    isDirty = true;
    _cachedPlaylists = null;
    _cachedUserId = null;
    refreshNotifier.value++;
  }

  static void clearCache() {
    isDirty = true;
    _cachedPlaylists = null;
    _cachedUserId = null;
  }

  @override
  State<FavoriteTab> createState() => _FavoriteTabState();
}

class _FavoriteTabState extends State<FavoriteTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  // Design Tokens (Golden Yellow #FACC15 & Teal #00897B High-Contrast Theme)
  static const Color _yellowPrimary = Color(0xFFFACC15);
  static const Color _amberDark = Color(0xFFD97706);
  static const Color _yellowLight = Color(0xFFFEF9C3);
  static const Color _yellowBorder = Color(0xFFFEF08A);
  static const Color _tealAccent = Color(0xFF00897B);
  static const Color _textDark = Color(0xFF111827);
  static const Color _favoriteRed = Color(0xFFDC2626);

  bool _isLoading = FavoriteTab._cachedPlaylists == null || FavoriteTab._cachedUserId != SupabaseService.currentUserId;
  String? _error;
  List<PlaylistModel> _playlists = (FavoriteTab._cachedUserId == SupabaseService.currentUserId ? FavoriteTab._cachedPlaylists : null) ?? <PlaylistModel>[];

  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    AppContextCollector.instance.setCurrentTabScreen('favorite_tab');
    AppContextCollector.instance.registerScrollController(_scrollController, screenKey: 'favorite_tab');
    FavoriteTab.refreshNotifier.addListener(_onRefreshSignal);
    _loadPlaylists();
  }

  void _onRefreshSignal() {
    if (mounted) {
      _loadPlaylists(forceFetch: true);
    }
  }

  @override
  void dispose() {
    FavoriteTab.refreshNotifier.removeListener(_onRefreshSignal);
    AppContextCollector.instance.unregisterScrollController(_scrollController, screenKey: 'favorite_tab');
    _scrollController.dispose();
    super.dispose();
  }

  void _syncPlaylistsToContext(List<PlaylistModel> playlists) {
    AppContextCollector.instance.setCurrentTabScreen('favorite_tab');
    final mapped = playlists.map((p) => {
      'id': p.id,
      'name': p.name,
      'itemCount': p.itemCount,
      'isDefaultFavorite': p.isDefaultFavorite,
    }).toList();
    AppContextCollector.instance.setVisiblePlaylists(mapped);
    AppContextCollector.instance.setVisibleAudioItems(mapped.map((e) => {
      'id': e['id'],
      'title': e['name'],
      'itemCount': e['itemCount'],
    }).toList());
  }

  Future<void> _loadPlaylists({bool forceFetch = false}) async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) {
      FavoriteTab.clearCache();
      if (mounted) {
        setState(() {
          _playlists = [];
          _isLoading = false;
          _error = 'Vui lòng đăng nhập để xem danh sách phát.';
        });
      }
      return;
    }

    // Nếu người dùng hiện tại khác với người dùng trong cache -> Xóa sạch cache cũ
    if (FavoriteTab._cachedUserId != userId) {
      FavoriteTab._cachedPlaylists = null;
      FavoriteTab._cachedUserId = null;
      FavoriteTab.isDirty = true;
      if (mounted && _playlists.isNotEmpty) {
        setState(() {
          _playlists = [];
          _isLoading = true;
        });
      }
    }

    // Nếu không ép buộc fetch mới (forceFetch == false) và cache còn sạch (isDirty == false) và đúng user -> Dùng cache
    if (!forceFetch &&
        FavoriteTab._cachedPlaylists != null &&
        FavoriteTab._cachedUserId == userId &&
        !FavoriteTab.isDirty) {
      if (mounted) {
        setState(() {
          _playlists = List.from(FavoriteTab._cachedPlaylists!);
          _isLoading = false;
        });
        _syncPlaylistsToContext(_playlists);
      }
      return;
    }

    if (_playlists.isEmpty) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final response = await SupabaseService.client
          .from('playlists')
          .select('*')
          .eq('owner_id', userId)
          .order('is_default_favorite', ascending: false)
          .order('created_at', ascending: false);

      final rawList = List<Map<String, dynamic>>.from(response as List);
      final playlistIds = rawList
          .map((j) => j['id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();

      // Batch query đếm bài học cho tất cả playlist trong 1 câu SQL duy nhất
      final itemCountsMap = <String, int>{};
      if (playlistIds.isNotEmpty) {
        final countRes = await SupabaseService.client
            .from('playlist_items')
            .select('playlist_id')
            .inFilter('playlist_id', playlistIds);

        for (final row in List<Map<String, dynamic>>.from(countRes as List)) {
          final pId = row['playlist_id']?.toString() ?? '';
          if (pId.isNotEmpty) {
            itemCountsMap[pId] = (itemCountsMap[pId] ?? 0) + 1;
          }
        }
      }

      final items = <PlaylistModel>[];

      for (final json in rawList) {
        final playlistId = json['id']?.toString() ?? '';
        final itemCount = itemCountsMap[playlistId] ?? 0;

        final model = PlaylistModel.fromJson(json);
        items.add(
          PlaylistModel(
            id: model.id,
            ownerId: model.ownerId,
            name: model.name,
            description: model.description,
            isDefaultFavorite: model.isDefaultFavorite,
            isPublic: model.isPublic,
            createdAt: model.createdAt,
            updatedAt: model.updatedAt,
            itemCount: itemCount,
          ),
        );
      }

      if (!mounted) return;
      FavoriteTab._cachedPlaylists = items;
      FavoriteTab._cachedUserId = userId;
      FavoriteTab.isDirty = false;
      setState(() {
        _playlists = items;
        _isLoading = false;
      });

      _syncPlaylistsToContext(_playlists);

      SemanticsService.announce(
        'Đã tải ${_playlists.length} danh sách phát yêu thích.',
        TextDirection.ltr,
      );
    } catch (e) {
      debugPrint('[FavoriteTab] Lỗi tải danh sách phát: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Có lỗi xảy ra khi tải danh sách phát.';
      });
      HapticFeedback.vibrate();
    }
  }

  Future<void> _showCreatePlaylistDialog() async {
    HapticFeedback.mediumImpact();
    SemanticsService.announce('Mở hộp thoại tạo danh sách phát mới', TextDirection.ltr);

    final nameController = TextEditingController();
    final descController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final created = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        actionsPadding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(
                color: _yellowLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.playlist_add_rounded, color: _amberDark, size: 32),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                'Tạo danh sách phát mới',
                style: GoogleFonts.lexend(
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                  color: _textDark,
                ),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: MediaQuery.of(dialogContext).size.width,
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 8),
                TextFormField(
                  controller: nameController,
                  autofocus: true,
                  style: GoogleFonts.lexend(fontSize: 17, color: _textDark, fontWeight: FontWeight.w500),
                  decoration: InputDecoration(
                    labelText: 'Tên danh sách phát (*)',
                    labelStyle: GoogleFonts.lexend(color: _amberDark, fontWeight: FontWeight.bold, fontSize: 15),
                    hintText: 'Ví dụ: Bài học Kỹ năng sống, Truyện cổ tích...',
                    hintStyle: GoogleFonts.lexend(fontSize: 14, color: Colors.grey.shade500),
                    filled: true,
                    fillColor: Colors.amber.shade50.withValues(alpha: 0.5),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: _yellowBorder, width: 1.5),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: _yellowPrimary, width: 2),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Vui lòng nhập tên danh sách phát';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: descController,
                  style: GoogleFonts.lexend(fontSize: 16, color: _textDark),
                  decoration: InputDecoration(
                    labelText: 'Mô tả (không bắt buộc)',
                    labelStyle: GoogleFonts.lexend(color: Colors.grey.shade700, fontSize: 15),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: _yellowPrimary, width: 2),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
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
              backgroundColor: _yellowPrimary,
              foregroundColor: _textDark,
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              elevation: 2,
            ),
            onPressed: () async {
              if (formKey.currentState?.validate() == true) {
                HapticFeedback.mediumImpact();
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: Text(
              'Tạo mới',
              style: GoogleFonts.lexend(fontWeight: FontWeight.bold, fontSize: 17),
            ),
          ),
        ],
      ),
    );

    if (created != true) return;

    final userId = SupabaseService.currentUserId;
    if (userId == null) return;

    final playlistName = nameController.text.trim();
    final playlistDesc = descController.text.trim();

    try {
      await SupabaseService.client.from('playlists').insert({
        'owner_id': userId,
        'name': playlistName,
        'description': playlistDesc.isNotEmpty ? playlistDesc : null,
        'is_public': false,
      });

      FavoriteTab.markDirty();
      await _loadPlaylists();

      HapticFeedback.mediumImpact();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã tạo danh sách phát "$playlistName" thành công!'),
          backgroundColor: _amberDark,
        ),
      );

      SemanticsService.announce(
        'Đã tạo danh sách phát $playlistName thành công.',
        TextDirection.ltr,
      );

      _loadPlaylists();
    } catch (e) {
      debugPrint('[FavoriteTab] Lỗi tạo danh sách phát: $e');
      HapticFeedback.vibrate();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tạo danh sách phát thất bại, vui lòng thử lại.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  void _openPlaylistDetail(PlaylistModel playlist) async {
    HapticFeedback.lightImpact();
    SemanticsService.announce(
      'Mở danh sách phát ${playlist.name}',
      TextDirection.ltr,
    );

    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PlaylistDetailScreen(
          playlistId: playlist.id,
          playlistName: playlist.name,
          isDefaultFavorite: playlist.isDefaultFavorite,
        ),
      ),
    );

    FavoriteTab.markDirty();
    _loadPlaylists(forceFetch: true);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    _syncPlaylistsToContext(_playlists);
    final textTheme = Theme.of(context).textTheme;

    return RefreshIndicator(
      onRefresh: () => _loadPlaylists(forceFetch: true),
      color: _amberDark,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final contentWidth = constraints.maxWidth.clamp(320.0, 720.0).toDouble();

          return Semantics(
            container: true,
            explicitChildNodes: true,
            label: 'Trang các danh sách phát yêu thích',
            child: _buildContent(textTheme, contentWidth),
          );
        },
      ),
    );
  }

  Widget _buildContent(TextTheme textTheme, double contentWidth) {
    if (_isLoading) {
      return const FavoriteTabSkeleton();
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 56),
              const SizedBox(height: 16),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: GoogleFonts.lexend(
                  fontSize: 16,
                  color: Colors.red.shade700,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 20),
              Semantics(
                button: true,
                label: 'Thử lại tải danh sách phát',
                hint: 'Chạm đúp để thử lại',
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _yellowPrimary,
                    foregroundColor: _textDark,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    _loadPlaylists();
                  },
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text('Thử lại', style: GoogleFonts.lexend(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final totalAudioCount = _playlists.fold<int>(
      0,
      (sum, item) => sum + (item.itemCount ?? 0),
    );

    return ListView(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      children: [
        // Hero Header Card (Quick Stats & Primary CTA)
        _buildHeroHeaderCard(totalAudioCount),
        const SizedBox(height: 20),

        // Section Title
        Semantics(
          header: true,
          label: 'Các danh sách phát của bạn (${_playlists.length} danh sách)',
          child: ExcludeSemantics(
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 20,
                  decoration: BoxDecoration(
                    color: _amberDark,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Danh sách của bạn (${_playlists.length})',
                  style: GoogleFonts.lexend(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: _textDark,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Playlists List / Empty State
        if (_playlists.isEmpty)
          _buildEmptyState()
        else
          ..._playlists.map((playlist) => _buildPlaylistCard(playlist)),
      ],
    );
  }

  /// Banner Header tổng quan với nút tạo danh sách phát nổi bật
  Widget _buildHeroHeaderCard(int totalAudioCount) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_yellowLight, Color(0xFFFEF08A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _yellowBorder, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: _amberDark.withValues(alpha: 0.12),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.folder_special_rounded, color: _amberDark, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Thư viện yêu thích',
                      style: GoogleFonts.lexend(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: _textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_playlists.length} danh sách phát • $totalAudioCount audio',
                      style: GoogleFonts.lexend(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _amberDark,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Semantics(
            button: true,
            label: 'Nút Tạo danh sách phát mới',
            hint: 'Chạm đúp để mở cửa sổ tạo danh sách phát cá nhân mới',
            child: Material(
              color: _yellowPrimary,
              borderRadius: BorderRadius.circular(14),
              elevation: 2,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _showCreatePlaylistDialog,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.add_circle_rounded, color: _textDark, size: 24),
                      const SizedBox(width: 10),
                      Text(
                        'Tạo danh sách phát mới',
                        style: GoogleFonts.lexend(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: _textDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Visual Card cho từng Danh sách phát
  Widget _buildPlaylistCard(PlaylistModel playlist) {
    final isDefault = playlist.isDefaultFavorite;
    final badgeColor = isDefault ? _favoriteRed : _amberDark;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDefault ? Colors.red.shade200 : Colors.grey.shade200,
          width: isDefault ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: Semantics(
          container: true,
          button: true,
          label:
              'Danh sách phát ${playlist.name}. ${isDefault ? "Mục yêu thích mặc định." : ""} Có ${playlist.itemCount ?? 0} bài audio. ${playlist.description ?? ""}.',
          onTap: () => _openPlaylistDetail(playlist),
          child: ExcludeSemantics(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _openPlaylistDetail(playlist),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    // Icon Badge lớn trợ năng
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: isDefault ? Colors.red.shade50 : _yellowLight,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        isDefault ? Icons.favorite_rounded : Icons.queue_music_rounded,
                        color: badgeColor,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),

                    // Nội dung tiêu đề & thông tin
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            playlist.name,
                            style: GoogleFonts.lexend(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: _textDark,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: _tealAccent.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${playlist.itemCount ?? 0} audio',
                                  style: GoogleFonts.lexend(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: _tealAccent,
                                  ),
                                ),
                              ),
                              if (playlist.description != null && playlist.description!.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    playlist.description!,
                                    style: GoogleFonts.lexend(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(width: 8),

                    const Icon(
                      Icons.chevron_right_rounded,
                      color: _amberDark,
                      size: 24,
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

  /// Empty state sinh động
  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          const ExcludeSemantics(
            child: Icon(
              Icons.music_note_outlined,
              size: 64,
              color: _amberDark,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Chưa có danh sách phát nào',
            style: GoogleFonts.lexend(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tạo ngay danh sách phát đầu tiên để nhóm các bài học audio yêu thích lại với nhau.',
            textAlign: TextAlign.center,
            style: GoogleFonts.lexend(
              fontSize: 14,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 20),
          Semantics(
            button: true,
            label: 'Tạo danh sách phát đầu tiên',
            hint: 'Chạm đúp để bắt đầu tạo danh sách phát',
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _yellowPrimary,
                foregroundColor: _textDark,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _showCreatePlaylistDialog,
              icon: const Icon(Icons.add_rounded),
              label: Text(
                'Tạo danh sách phát',
                style: GoogleFonts.lexend(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

