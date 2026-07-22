import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../data/models/playlist_model.dart';
import '../../../core/services/supabase_service.dart';
import '../../widgets/accessible_action_button.dart';
import '../playlist/playlist_detail_screen.dart';

/// Tab Yêu thích — Hiển thị các Danh sách phát và tạo danh sách phát mới.
class FavoriteTab extends StatefulWidget {
  const FavoriteTab({super.key});

  @override
  State<FavoriteTab> createState() => _FavoriteTabState();
}

class _FavoriteTabState extends State<FavoriteTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  static const Color _primaryBlue = Color(0xFFFACC15);

  bool _isLoading = true;
  String? _error;
  List<PlaylistModel> _playlists = <PlaylistModel>[];

  @override
  void initState() {
    super.initState();
    _loadPlaylists();
  }

  Future<void> _loadPlaylists() async {
    final userId = SupabaseService.currentUserId;
    if (userId == null) {
      setState(() {
        _isLoading = false;
        _error = 'Vui lòng đăng nhập để xem danh sách phát.';
      });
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
      final items = <PlaylistModel>[];

      for (final json in rawList) {
        final playlistId = json['id']?.toString() ?? '';
        int itemCount = 0;
        if (playlistId.isNotEmpty) {
          final countRes = await SupabaseService.client
              .from('playlist_items')
              .select('id')
              .eq('playlist_id', playlistId);
          itemCount = (countRes as List).length;
        }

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
      setState(() {
        _playlists = items;
        _isLoading = false;
      });

      SemanticsService.announce(
        'Đã tải ${_playlists.length} danh sách phát.',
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
    final nameController = TextEditingController();
    final descController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final created = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Tạo danh sách phát mới'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                textField: true,
                label: 'Tên danh sách phát',
                hint: 'Nhập tên danh sách phát của bạn',
                child: TextFormField(
                  controller: nameController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Tên danh sách phát (*)',
                    hintText: 'Ví dụ: Bài học Tiếng Anh, Sách nói...',
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Vui lòng nhập tên danh sách phát';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(height: 12),
              Semantics(
                textField: true,
                label: 'Mô tả ngắn',
                hint: 'Nhập mô tả cho danh sách phát nếu có',
                child: TextFormField(
                  controller: descController,
                  decoration: const InputDecoration(
                    labelText: 'Mô tả (không bắt buộc)',
                  ),
                ),
              ),
            ],
          ),
        ),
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
              backgroundColor: _primaryBlue,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              if (formKey.currentState?.validate() == true) {
                HapticFeedback.mediumImpact();
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('Tạo mới'),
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

      HapticFeedback.mediumImpact();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã tạo danh sách phát "$playlistName" thành công!')),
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
        const SnackBar(content: Text('Tạo danh sách phát thất bại, vui lòng thử lại.')),
      );
    }
  }

  void _openPlaylistDetail(PlaylistModel playlist) async {
    HapticFeedback.lightImpact();
    SemanticsService.announce(
      'Mở danh sách phát ${playlist.name}',
      TextDirection.ltr,
    );

    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PlaylistDetailScreen(
          playlistId: playlist.id,
          playlistName: playlist.name,
          isDefaultFavorite: playlist.isDefaultFavorite,
        ),
      ),
    );

    if (result == true) {
      _loadPlaylists();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return RefreshIndicator(
      onRefresh: _loadPlaylists,
      color: _primaryBlue,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final contentWidth = constraints.maxWidth.clamp(320.0, 720.0).toDouble();
          final actionButtonSize = (contentWidth * 0.12).clamp(40.0, 52.0).toDouble();
          final sectionSpacing = (contentWidth * 0.03).clamp(10.0, 18.0).toDouble();

          return Semantics(
            container: true,
            explicitChildNodes: true,
            label: 'Trang các danh sách phát yêu thích',
            child: _buildContent(textTheme, colorScheme, actionButtonSize, sectionSpacing),
          );
        },
      ),
    );
  }

  Widget _buildContent(
    TextTheme textTheme,
    ColorScheme colorScheme,
    double actionButtonSize,
    double sectionSpacing,
  ) {
    if (_isLoading) {
      return Center(
        child: Semantics(
          label: 'Đang tải danh sách phát',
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
                  _loadPlaylists();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(sectionSpacing),
      children: [
        // Nút Tạo danh sách phát mới
        Align(
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              AccessibleActionButton(
                icon: Icons.add,
                semanticLabel: 'Tạo danh sách phát mới',
                buttonSize: actionButtonSize,
                fillColor: _primaryBlue,
                borderRadius: 8,
                onPressed: _showCreatePlaylistDialog,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Semantics(
                  button: true,
                  label: 'Tạo danh sách phát mới',
                  hint: 'Chạm đúp để tạo danh sách phát cá nhân',
                  child: InkWell(
                    onTap: _showCreatePlaylistDialog,
                    child: Text(
                      'Tạo danh sách phát mới',
                      style: textTheme.titleMedium?.copyWith(
                        fontFamily: GoogleFonts.roboto().fontFamily,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFD97706),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: sectionSpacing),

        // Tiêu đề Header
        Semantics(
          header: true,
          label: 'Các danh sách phát yêu thích',
          child: ExcludeSemantics(
            child: Text(
              'Các danh sách phát:',
              style: textTheme.titleMedium?.copyWith(
                fontFamily: GoogleFonts.roboto().fontFamily,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        SizedBox(height: sectionSpacing),

        // Danh sách Playlist Cards
        if (_playlists.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Text(
              'Chưa có danh sách phát nào.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                fontFamily: GoogleFonts.inter().fontFamily,
                color: Colors.grey.shade600,
              ),
            ),
          )
        else
          ..._playlists.map(
            (playlist) => Container(
              margin: const EdgeInsets.only(bottom: 10),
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
                        'Danh sách phát ${playlist.name}. ${playlist.isDefaultFavorite ? "Danh sách bài học yêu thích mặc định." : ""} ${playlist.itemCount ?? 0} bài audio. ${playlist.description ?? ""}. Chạm hai lần để mở danh sách bài học.',
                    child: ListTile(
                      onTap: () => _openPlaylistDetail(playlist),
                      leading: CircleAvatar(
                        backgroundColor: playlist.isDefaultFavorite
                            ? Colors.red.shade100
                            : _primaryBlue.withOpacity(0.1),
                        child: Icon(
                          playlist.isDefaultFavorite
                              ? Icons.favorite_rounded
                              : Icons.playlist_play_rounded,
                          color: playlist.isDefaultFavorite
                              ? Colors.red
                              : const Color(0xFFD97706),
                        ),
                      ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              playlist.name,
                              style: textTheme.titleMedium?.copyWith(
                                fontFamily: GoogleFonts.interTight().fontFamily,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (playlist.isDefaultFavorite)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.red.shade50,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'Mặc định',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.red.shade700,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                      subtitle: Text(
                        '${playlist.itemCount ?? 0} bài audio${playlist.description != null && playlist.description!.isNotEmpty ? " • ${playlist.description}" : ""}',
                        style: textTheme.bodySmall?.copyWith(
                          fontFamily: GoogleFonts.inter().fontFamily,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      trailing: const ExcludeSemantics(
                        child: Icon(
                          Icons.arrow_forward_ios_rounded,
                          color: Color(0xFFD97706),
                          size: 20,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
