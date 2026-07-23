import 'package:flutter/material.dart';

import '../../../core/services/supabase_service.dart';

class CreatorChannelDetailScreen extends StatefulWidget {
  const CreatorChannelDetailScreen({
    super.key,
    required this.creatorId,
    this.creatorName,
    this.creatorAvatarUrl,
    this.currentLessonId,
  });

  final String creatorId;
  final String? creatorName;
  final String? creatorAvatarUrl;
  final String? currentLessonId;

  @override
  State<CreatorChannelDetailScreen> createState() => _CreatorChannelDetailScreenState();
}

class _CreatorChannelDetailScreenState extends State<CreatorChannelDetailScreen> {
  static const Color _primaryBlue = Color(0xFFFACC15);

  bool _isLoading = true;
  String? _error;

  _CreatorChannelSummary? _channel;
  List<_ChannelLesson> _lessons = <_ChannelLesson>[];
  List<_PublicPlaylist> _playlists = <_PublicPlaylist>[];

  @override
  void initState() {
    super.initState();
    _loadChannelData();
  }

  Future<void> _loadChannelData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final profileResponse = await SupabaseService.client
          .from('profiles')
          .select('full_name, avatar_url, bio')
          .eq('id', widget.creatorId)
          .maybeSingle();

      final followerResponse = await SupabaseService.client
          .from('follows')
          .select('id')
          .eq('following_id', widget.creatorId);

      final lessonsResponse = await SupabaseService.client
          .from('lessons')
          .select('id, title, description, duration_seconds, listen_count, created_at, topics(name)')
          .eq('creator_id', widget.creatorId)
          .eq('is_approved', true)
          .eq('is_hidden', false)
          .order('created_at', ascending: false)
          .limit(100);

      final playlistsResponse = await SupabaseService.client
          .from('playlists')
          .select('id, name, description, created_at')
          .eq('owner_id', widget.creatorId)
          .eq('is_public', true)
          .order('created_at', ascending: false)
          .limit(100);

      final rawPlaylists = List<Map<String, dynamic>>.from(playlistsResponse as List);
      final playlistCountById = <String, int>{};

      for (final playlist in rawPlaylists) {
        final playlistId = playlist['id']?.toString() ?? '';
        if (playlistId.isEmpty) continue;
        final items = await SupabaseService.client
            .from('playlist_items')
            .select('id')
            .eq('playlist_id', playlistId);
        playlistCountById[playlistId] = (items as List).length;
      }

      final profileMap = profileResponse is Map<String, dynamic>
          ? profileResponse
          : <String, dynamic>{};

      final creatorName = (profileMap['full_name'] as String?)?.trim();
      final creatorAvatarUrl = (profileMap['avatar_url'] as String?)?.trim();
      final creatorBio = (profileMap['bio'] as String?)?.trim();

      final channel = _CreatorChannelSummary(
        id: widget.creatorId,
        name: (creatorName != null && creatorName.isNotEmpty)
            ? creatorName
            : (widget.creatorName?.trim().isNotEmpty == true
                ? widget.creatorName!.trim()
                : 'Kênh chưa rõ'),
        avatarUrl: (creatorAvatarUrl != null && creatorAvatarUrl.isNotEmpty)
            ? creatorAvatarUrl
            : widget.creatorAvatarUrl,
        bio: (creatorBio != null && creatorBio.isNotEmpty) ? creatorBio : null,
        followerCount: (followerResponse as List).length,
      );

      final rawLessons = List<Map<String, dynamic>>.from(lessonsResponse as List);
      final lessonIds = rawLessons.map((e) => e['id']?.toString() ?? '').where((id) => id.isNotEmpty).toList();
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

      final lessons = rawLessons
          .map((raw) {
            final id = raw['id']?.toString() ?? '';
            return _ChannelLesson.fromJson(
              Map<String, dynamic>.from(raw),
              likeCount: likeCounts[id] ?? 0,
            );
          })
          .toList();

      final playlists = rawPlaylists
          .map((raw) => _PublicPlaylist.fromJson(
                raw,
                itemCount: playlistCountById[raw['id']?.toString() ?? ''] ?? 0,
              ))
          .toList();

      if (!mounted) return;
      setState(() {
        _channel = channel;
        _lessons = lessons;
        _playlists = playlists;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Không thể tải thông tin kênh: $error';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  String _formatDate(DateTime time) {
    final dd = time.day.toString().padLeft(2, '0');
    final mm = time.month.toString().padLeft(2, '0');
    final yyyy = time.year.toString().padLeft(4, '0');
    return '$dd/$mm/$yyyy';
  }

  String _formatDuration(int totalSeconds) {
    final clamped = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = clamped ~/ 3600;
    final minutes = (clamped % 3600) ~/ 60;
    final seconds = clamped % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final channel = _channel;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F1FA),
      appBar: AppBar(
        backgroundColor: _primaryBlue,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF111827)),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Kênh', style: TextStyle(color: Color(0xFF111827), fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: _primaryBlue))
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(_error!, textAlign: TextAlign.center),
                    ),
                  )
                : channel == null
                    ? const Center(child: Text('Không tìm thấy thông tin kênh.'))
                    : RefreshIndicator(
                        onRefresh: _loadChannelData,
                        color: _primaryBlue,
                        child: ListView(
                          padding: const EdgeInsets.all(12),
                          children: [
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 28,
                                      backgroundColor: const Color(0xFFE4E7F3),
                                      backgroundImage: channel.avatarUrl != null &&
                                              channel.avatarUrl!.isNotEmpty
                                          ? NetworkImage(channel.avatarUrl!)
                                          : null,
                                      child: channel.avatarUrl != null &&
                                              channel.avatarUrl!.isNotEmpty
                                          ? null
                                          : Text(
                                              channel.name.characters.first.toUpperCase(),
                                              style: theme.textTheme.titleMedium?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            channel.name,
                                            style: theme.textTheme.titleLarge?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text('${channel.followerCount} người theo dõi'),
                                          if (channel.bio != null && channel.bio!.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              channel.bio!,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Audio đã đăng (${_lessons.length})',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (_lessons.isEmpty)
                              const Card(
                                child: Padding(
                                  padding: EdgeInsets.all(12),
                                  child: Text('Kênh chưa có audio công khai.'),
                                ),
                              )
                            else
                              ..._lessons.map((lesson) {
                                final isCurrent = lesson.id == widget.currentLessonId;
                                return Card(
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    title: Text(lesson.title),
                                    subtitle: Text(
                                      '${lesson.topicName ?? 'Chủ đề chưa rõ'} • ${_formatDuration(lesson.durationSeconds)}\n'
                                      '${lesson.listenCount} lượt nghe • ${lesson.likeCount} lượt thích • ${_formatDate(lesson.createdAt)}',
                                    ),
                                    isThreeLine: true,
                                    trailing: isCurrent
                                        ? const Chip(label: Text('Đang nghe'))
                                        : const Icon(
                                            Icons.play_circle_fill_rounded,
                                            color: Color(0xFFD97706),
                                          ),
                                    onTap: () {
                                      if (isCurrent) return;
                                      Navigator.of(context).pop(lesson.id);
                                    },
                                  ),
                                );
                              }),
                            const SizedBox(height: 12),
                            Text(
                              'Playlist công khai (${_playlists.length})',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (_playlists.isEmpty)
                              const Card(
                                child: Padding(
                                  padding: EdgeInsets.all(12),
                                  child: Text('Kênh chưa có playlist công khai.'),
                                ),
                              )
                            else
                              ..._playlists.map(
                                (playlist) => Card(
                                  child: ListTile(
                                    leading: const Icon(
                                      Icons.queue_music_rounded,
                                      color: Color(0xFFD97706),
                                    ),
                                    title: Text(playlist.name),
                                    subtitle: Text(
                                      '${playlist.itemCount} audio • ${_formatDate(playlist.createdAt)}\n'
                                      '${playlist.description?.trim().isNotEmpty == true ? playlist.description! : 'Không có mô tả'}',
                                    ),
                                    isThreeLine: true,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
      ),
    );
  }
}

class _CreatorChannelSummary {
  const _CreatorChannelSummary({
    required this.id,
    required this.name,
    required this.followerCount,
    this.avatarUrl,
    this.bio,
  });

  final String id;
  final String name;
  final int followerCount;
  final String? avatarUrl;
  final String? bio;
}

class _ChannelLesson {
  const _ChannelLesson({
    required this.id,
    required this.title,
    required this.durationSeconds,
    required this.listenCount,
    required this.likeCount,
    required this.createdAt,
    this.topicName,
  });

  final String id;
  final String title;
  final int durationSeconds;
  final int listenCount;
  final int likeCount;
  final DateTime createdAt;
  final String? topicName;

  factory _ChannelLesson.fromJson(Map<String, dynamic> json, {int likeCount = 0}) {
    final rawTopic = json['topics'];
    String? topicName;
    if (rawTopic is Map<String, dynamic>) {
      topicName = rawTopic['name']?.toString();
    } else if (rawTopic is Map) {
      topicName = rawTopic['name']?.toString();
    }

    return _ChannelLesson(
      id: json['id']?.toString() ?? '',
      title: (json['title'] ?? 'Không có tiêu đề').toString(),
      durationSeconds: (json['duration_seconds'] as num?)?.toInt() ?? 0,
      listenCount: (json['listen_count'] as num?)?.toInt() ?? 0,
      likeCount: likeCount,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ?? DateTime.now(),
      topicName: topicName,
    );
  }
}

class _PublicPlaylist {
  const _PublicPlaylist({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.itemCount,
    this.description,
  });

  final String id;
  final String name;
  final String? description;
  final DateTime createdAt;
  final int itemCount;

  factory _PublicPlaylist.fromJson(
    Map<String, dynamic> json, {
    required int itemCount,
  }) {
    return _PublicPlaylist(
      id: json['id']?.toString() ?? '',
      name: (json['name'] ?? 'Playlist').toString(),
      description: json['description']?.toString(),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ?? DateTime.now(),
      itemCount: itemCount,
    );
  }
}
