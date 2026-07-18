import 'dart:convert';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import '../../../core/services/supabase_service.dart';
import '../audio/audio_screen.dart';
import '../../../core/utils/app_navigator.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({
    super.key,
    required this.searchFieldController,
    required this.searchFieldFocusNode,
    this.searchFieldValidator,
    required this.searchBarHeight,
    required this.searchFieldWidth,
    required this.actionButtonSize,
    required this.sectionSpacing,
  });

  final TextEditingController? searchFieldController;
  final FocusNode? searchFieldFocusNode;
  final String? Function(BuildContext, String?)? searchFieldValidator;
  final double searchBarHeight;
  final double searchFieldWidth;
  final double actionButtonSize;
  final double sectionSpacing;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  static const Color _primaryBlue = Color(0xFF392ACA);
  static const int _homePageSize = 10;
  static const int _searchPoolSize = 120;
  static const String _fastApiUrlDefine = String.fromEnvironment(
    'FASTAPI_URL',
    defaultValue: '',
  );
  static const Duration _recommendTimeout = Duration(milliseconds: 1800);
  int _recommendRequestSeq = 0;

  List<Map<String, dynamic>> _lessons = [];
  List<Map<String, dynamic>> _baseLessons = [];
  List<_SearchEntry> _searchPool = <_SearchEntry>[];
  bool _isLoading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    widget.searchFieldController?.addListener(_handleSearchChanged);
    AppNavigator.refreshHomeNotifier.addListener(_onRefreshRequested);
    _loadHomeLessonsFast();
  }

  void _onRefreshRequested() {
    if (mounted) {
      _loadHomeLessonsFast();
    }
  }

  @override
  void didUpdateWidget(covariant HomeTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.searchFieldController != widget.searchFieldController) {
      oldWidget.searchFieldController?.removeListener(_handleSearchChanged);
      widget.searchFieldController?.addListener(_handleSearchChanged);
    }
  }

  @override
  void dispose() {
    widget.searchFieldController?.removeListener(_handleSearchChanged);
    AppNavigator.refreshHomeNotifier.removeListener(_onRefreshRequested);
    super.dispose();
  }

  Future<void> _loadHomeLessonsFast() async {
    setState(() => _isLoading = true);
    await _fetchPersonalizedLessons();

    if (!mounted) return;
    setState(() => _isLoading = false);

    unawaited(_prefetchSearchPool());
  }

  Future<void> _fetchPersonalizedLessons() async {
    try {
      final userId = SupabaseService.currentUserId;
      if (userId == null) {
        return await _fetchLatestLessonsFallback();
      }

      final List<Map<String, dynamic>> finalLessons = [];
      final Set<int> existingIds = {};

      // 1. Lấy danh sách tối đa 50 bài đã nghe để KHÔNG đề xuất lại (Tối ưu cá nhân hóa)
      final listenedResponse = await SupabaseService.client
          .from('listening_history')
          .select('lesson_id')
          .eq('user_id', userId)
          .order('listened_at', ascending: false)
          .limit(50);
      
      for (final row in listenedResponse) {
        final id = row['lesson_id'];
        if (id != null) {
          existingIds.add(id as int);
        }
      }

      // 2. Lấy các kênh đang theo dõi
      final followsResponse = await SupabaseService.client
          .from('follows')
          .select('following_id')
          .eq('follower_id', userId);

      final List<String> followingIds = (followsResponse as List)
          .map((f) => f['following_id'].toString())
          .toList();

      if (followingIds.isNotEmpty) {
        // Lấy tối đa 5 bài mới nhất từ các kênh đang theo dõi
        final channelLessons = await SupabaseService.client
            .from('lessons')
            .select(
              'id, title, description, duration_seconds, created_at, '
              'listen_count, avg_rating, rating_count, topic_id, creator_id, '
              'profiles!lessons_creator_id_fkey(full_name)',
            )
            .filter('creator_id', 'in', '(${followingIds.map((e) => '"$e"').join(',')})')
            .eq('is_hidden', false)
            .eq('is_approved', true)
            .order('created_at', ascending: false)
            .limit(5);

        for (final item in channelLessons) {
          if (!existingIds.contains(item['id'])) {
            existingIds.add(item['id']);
            finalLessons.add(item);
          }
        }
      }

      // 3. Nếu chưa đủ 10 bài, lấy gợi ý từ lịch sử (dựa trên 10 bài gần nhất)
      if (finalLessons.length < _homePageSize) {
        final historyResponse = await SupabaseService.client
            .from('listening_history')
            .select('lesson_id, lessons(topic_id)')
            .eq('user_id', userId)
            .order('listened_at', ascending: false)
            .limit(10);

        if (historyResponse.isNotEmpty) {
          // Tìm topic_id xuất hiện nhiều nhất trong 10 bài nghe gần đây
          final topicCount = <int, int>{};
          final recentTopicIds = <int>[];
          for (final row in historyResponse) {
            final tId = row['lessons']?['topic_id'];
            if (tId != null && tId is int) {
              topicCount[tId] = (topicCount[tId] ?? 0) + 1;
              if (!recentTopicIds.contains(tId)) {
                recentTopicIds.add(tId);
              }
            }
          }

          if (topicCount.isNotEmpty) {
            final mostFrequentTopic = topicCount.entries
                .reduce((a, b) => a.value > b.value ? a : b)
                .key;

            final excludeList = recentTopicIds.where((id) => id != mostFrequentTopic).toList();

            final requestId = ++_recommendRequestSeq;
            final payload = {
              "source_topic_id": mostFrequentTopic,
              "top_k": _homePageSize - finalLessons.length,
              "exclude_ids": excludeList,
              "diversity_method": "softmax",
              "temperature": 0.08,
            };
            
            final response = await _postPredictWithFallback(
              requestId: requestId,
              payload: payload,
              tag: 'HomeTab-Personalized',
            );

            if (response != null) {
              final data = jsonDecode(response.body);
              final recommendations = data['recommendations'] as List;
              final topicIds = recommendations.map((r) => r['topic_id']).toList();

              if (topicIds.isNotEmpty) {
                var query = SupabaseService.client
                    .from('lessons')
                    .select(
                      'id, title, description, duration_seconds, created_at, '
                      'listen_count, avg_rating, rating_count, topic_id, creator_id, '
                      'profiles!lessons_creator_id_fkey(full_name)',
                    )
                    .filter('topic_id', 'in', '(${topicIds.join(',')})')
                    .eq('is_hidden', false)
                    .eq('is_approved', true);
                
                if (existingIds.isNotEmpty) {
                   query = query.filter('id', 'not.in', '(${existingIds.join(',')})');
                }

                final recommendedLessons = await query.limit(_homePageSize - finalLessons.length);

                for (final item in recommendedLessons) {
                  if (!existingIds.contains(item['id'])) {
                    existingIds.add(item['id']);
                    finalLessons.add(item);
                  }
                }
              }
            }
          }
        }
      }

      // 4. Nếu vẫn chưa đủ, lấy bài mới nhất toàn cục bù vào
      if (finalLessons.length < _homePageSize) {
        var query = SupabaseService.client
            .from('lessons')
            .select(
              'id, title, description, duration_seconds, created_at, '
              'listen_count, avg_rating, rating_count, topic_id, creator_id, '
              'profiles!lessons_creator_id_fkey(full_name)',
            )
            .eq('is_hidden', false)
            .eq('is_approved', true);

        if (existingIds.isNotEmpty) {
           query = query.filter('id', 'not.in', '(${existingIds.join(',')})');
        }

        final fallbackLessons = await query
            .order('created_at', ascending: false)
            .limit(_homePageSize - finalLessons.length);

        for (final item in fallbackLessons) {
          if (!existingIds.contains(item['id'])) {
            existingIds.add(item['id']);
            finalLessons.add(item);
          }
        }
      }

      if (mounted) {
        _setBaseLessons(finalLessons);
      }
    } catch (e) {
      debugPrint('Error fetching personalized lessons: $e');
      await _fetchLatestLessonsFallback();
    }
  }

  List<Uri> _predictUris() {
    final defined = _fastApiUrlDefine.trim();
    if (defined.isNotEmpty) {
      return [Uri.parse('$defined/predict')];
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      return [
        Uri.parse('http://10.0.2.2:8000/predict'),
        Uri.parse('http://127.0.0.1:8000/predict'),
      ];
    }

    return [Uri.parse('http://127.0.0.1:8000/predict')];
  }

  Future<http.Response?> _postPredictWithFallback({
    required int requestId,
    required Map<String, dynamic> payload,
    required String tag,
  }) async {
    final uris = _predictUris();
    Object? lastError;

    for (final uri in uris) {
      try {
        final stopwatch = Stopwatch()..start();
        debugPrint(
          '[$tag][Recommend][$requestId] -> POST $uri payload=$payload',
        );
        final response = await http
            .post(
              uri,
              headers: {"Content-Type": "application/json"},
              body: jsonEncode(payload),
            )
            .timeout(_recommendTimeout);
        stopwatch.stop();
        debugPrint(
          '[$tag][Recommend][$requestId] <- status=${response.statusCode} '
          'timeMs=${stopwatch.elapsedMilliseconds} body=${response.body}',
        );

        if (response.statusCode == 200) {
          return response;
        }
      } catch (error) {
        lastError = error;
        debugPrint('[$tag][Recommend][$requestId] !! $uri error=$error');
      }
    }

    debugPrint(
      '[$tag][Recommend][$requestId] All endpoints failed. '
      'If testing on Android real device, run `adb reverse tcp:8000 tcp:8000` '
      'or start FastAPI with `uvicorn main:app --host 0.0.0.0 --port 8000 --reload` '
      'then set --dart-define FASTAPI_URL=http://<PC_LAN_IP>:8000 . '
      'lastError=$lastError',
    );
    return null;
  }

  Future<void> _fetchLatestLessonsFallback() async {
    try {
      final latestLessons = await SupabaseService.client
          .from('lessons')
          .select(
            'id, title, description, duration_seconds, created_at, '
            'listen_count, avg_rating, rating_count, topic_id, creator_id, '
            'profiles!lessons_creator_id_fkey(full_name)',
          )
          .eq('is_hidden', false)
          .eq('is_approved', true)
          .order('created_at', ascending: false)
          .limit(_homePageSize);

      if (mounted) {
        _setBaseLessons(List<Map<String, dynamic>>.from(latestLessons));
      }
    } catch (e) {
      debugPrint('Error fetching latest lessons fallback: $e');
    }
  }

  Future<void> _prefetchSearchPool() async {
    try {
      final response = await SupabaseService.client
          .from('lessons')
          .select(
            'id, title, description, duration_seconds, created_at, '
            'listen_count, avg_rating, rating_count, '
            'profiles!lessons_creator_id_fkey(full_name)',
          )
          .eq('is_hidden', false)
          .eq('is_approved', true)
          .order('created_at', ascending: false)
          .limit(_searchPoolSize);

      final poolItems = List<Map<String, dynamic>>.from(response);
      if (!mounted) return;
      setState(() {
        _searchPool = poolItems.map(_toSearchEntry).toList();
      });

      if (_searchQuery.trim().isNotEmpty) {
        _applySearch(_searchQuery);
      }
    } catch (error) {
      debugPrint('Error prefetching search pool: $error');
    }
  }

  void _handleSearchChanged() {
    final query = widget.searchFieldController?.text ?? '';
    if (query == _searchQuery) return;
    _searchQuery = query;
    _applySearch(query);
  }

  void _setBaseLessons(List<Map<String, dynamic>> lessons) {
    setState(() {
      _baseLessons = lessons;
      if (_searchQuery.trim().isEmpty) {
        _lessons = lessons;
      }
    });
  }

  void _applySearch(String query) {
    final normalized = _normalizeText(query).trim();
    if (normalized.isEmpty) {
      if (!mounted) return;
      setState(() {
        _lessons = _baseLessons;
      });
      SemanticsService.announce('Đã khôi phục danh sách bài học', TextDirection.ltr);
      return;
    }

    final source = _searchPool.isNotEmpty
        ? _searchPool
        : _baseLessons.map(_toSearchEntry).toList();
    final scored = <_ScoredSearchEntry>[];
    for (final entry in source) {
      final score = _fuzzyScore(normalized, entry.searchBlob);
      if (score > 0) {
        scored.add(_ScoredSearchEntry(entry: entry, score: score));
      }
    }
    scored.sort((a, b) => b.score.compareTo(a.score));

    final result = scored
        .take(_homePageSize)
        .map((item) => item.entry.raw)
        .toList(growable: false);

    if (!mounted) return;
    setState(() {
      _lessons = result;
    });

    SemanticsService.announce(
      'Đã tìm thấy ${result.length} kết quả phù hợp cho từ khóa: $query',
      TextDirection.ltr,
    );
  }

  int _fuzzyScore(String query, String text) {
    if (text.isEmpty || query.isEmpty) return 0;

    var score = 0;
    if (text.startsWith(query)) score += 160;
    if (text.contains(query)) score += 120;

    final queryTokens = query.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
    final textTokens = text.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();

    for (final token in queryTokens) {
      if (text.contains(token)) {
        score += 35;
        continue;
      }

      var matched = false;
      for (final word in textTokens) {
        if (word.startsWith(token) || token.startsWith(word)) {
          matched = true;
          break;
        }
        final distance = _levenshtein(token, word);
        if (distance <= 1 || (token.length >= 6 && distance <= 2)) {
          matched = true;
          break;
        }
      }
      if (matched) score += 18;
    }
    return score;
  }

  int _levenshtein(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    if ((a.length - b.length).abs() > 2) return 3;

    final prev = List<int>.generate(b.length + 1, (i) => i);
    final curr = List<int>.filled(b.length + 1, 0);

    for (var i = 1; i <= a.length; i++) {
      curr[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        final deletion = prev[j] + 1;
        final insertion = curr[j - 1] + 1;
        final substitution = prev[j - 1] + cost;
        curr[j] = deletion < insertion
            ? (deletion < substitution ? deletion : substitution)
            : (insertion < substitution ? insertion : substitution);
      }

      for (var j = 0; j <= b.length; j++) {
        prev[j] = curr[j];
      }
    }
    return prev[b.length];
  }

  String _normalizeText(String input) {
    final lower = input.toLowerCase();
    const map = <String, String>{
      'à': 'a',
      'á': 'a',
      'ạ': 'a',
      'ả': 'a',
      'ã': 'a',
      'â': 'a',
      'ầ': 'a',
      'ấ': 'a',
      'ậ': 'a',
      'ẩ': 'a',
      'ẫ': 'a',
      'ă': 'a',
      'ằ': 'a',
      'ắ': 'a',
      'ặ': 'a',
      'ẳ': 'a',
      'ẵ': 'a',
      'è': 'e',
      'é': 'e',
      'ẹ': 'e',
      'ẻ': 'e',
      'ẽ': 'e',
      'ê': 'e',
      'ề': 'e',
      'ế': 'e',
      'ệ': 'e',
      'ể': 'e',
      'ễ': 'e',
      'ì': 'i',
      'í': 'i',
      'ị': 'i',
      'ỉ': 'i',
      'ĩ': 'i',
      'ò': 'o',
      'ó': 'o',
      'ọ': 'o',
      'ỏ': 'o',
      'õ': 'o',
      'ô': 'o',
      'ồ': 'o',
      'ố': 'o',
      'ộ': 'o',
      'ổ': 'o',
      'ỗ': 'o',
      'ơ': 'o',
      'ờ': 'o',
      'ớ': 'o',
      'ợ': 'o',
      'ở': 'o',
      'ỡ': 'o',
      'ù': 'u',
      'ú': 'u',
      'ụ': 'u',
      'ủ': 'u',
      'ũ': 'u',
      'ư': 'u',
      'ừ': 'u',
      'ứ': 'u',
      'ự': 'u',
      'ử': 'u',
      'ữ': 'u',
      'ỳ': 'y',
      'ý': 'y',
      'ỵ': 'y',
      'ỷ': 'y',
      'ỹ': 'y',
      'đ': 'd',
    };

    final buffer = StringBuffer();
    for (final rune in lower.runes) {
      final ch = String.fromCharCode(rune);
      buffer.write(map[ch] ?? ch);
    }
    return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  String _channelName(Map<String, dynamic> lesson) {
    final profile = lesson['profiles'];
    if (profile is Map<String, dynamic>) {
      return (profile['full_name'] ?? 'Kênh chưa rõ').toString();
    }
    if (profile is Map) {
      return (profile['full_name'] ?? 'Kênh chưa rõ').toString();
    }
    return 'Kênh chưa rõ';
  }

  _SearchEntry _toSearchEntry(Map<String, dynamic> item) {
    final title = (item['title'] ?? '').toString();
    final channelName = _channelName(item);
    return _SearchEntry(
      raw: item,
      searchBlob: _normalizeText('$title $channelName'),
    );
  }

  Future<void> _onListenAudio(String lessonId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AudioScreenWidget(lessonId: lessonId),
      ),
    );

    if (!mounted) return;
    unawaited(_fetchPersonalizedLessons());
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        // Thanh tìm kiếm thiết kế lại xịn mịn
        _buildSearchBar(colorScheme, textTheme),
        SizedBox(height: widget.sectionSpacing),
        Expanded(
          child: Container(
            color: const Color(0xFFF6F6FA), // Nền xám nhạt nhẹ nhàng, hiện đại
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: _primaryBlue))
                : _lessons.isEmpty
                    ? _buildEmptyState(textTheme)
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        itemCount: _lessons.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 4),
                        itemBuilder: (context, index) {
                          final item = _lessons[index];
                          final title = item['title'] ?? 'Không có tiêu đề';
                          final subtitle = item['description'] ?? '';
                          final channelName = _channelName(item);
                          final lessonId = item['id'].toString();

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
                                  label: 'Bài học: $title. Kênh phát: $channelName. ${subtitle.isNotEmpty ? 'Mô tả: $subtitle.' : ''} Nhấn hai lần để nghe bài học này.',
                                  child: InkWell(
                                    onTap: () => _onListenAudio(lessonId),
                                    borderRadius: BorderRadius.circular(12),
                                    child: Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Row(
                                        children: [
                                          // Nội dung bài học
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  title,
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
                                                      color: Color(0xFF6C5CE7),
                                                    ),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                      channelName,
                                                      style: GoogleFonts.inter(
                                                        fontSize: 13,
                                                        fontWeight: FontWeight.w600,
                                                        color: const Color(0xFF6C5CE7),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                if (subtitle.isNotEmpty) ...[
                                                  const SizedBox(height: 8),
                                                  Text(
                                                    subtitle,
                                                    maxLines: 2,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: GoogleFonts.inter(
                                                      fontSize: 13,
                                                      color: const Color(0xFF8E8E9E),
                                                      height: 1.3,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 12),

                                          // Nút tròn icon play màu indigo
                                          Container(
                                            width: 42,
                                            height: 42,
                                            decoration: const BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: Color(0xFF392ACA),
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
                          );
                        },
                      ),
          ),
        ),
      ],
    );
  }

  Widget _buildSearchBar(ColorScheme colorScheme, TextTheme textTheme) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFF3F3F7),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Semantics(
                textField: true,
                label: 'Tìm kiếm bài học',
                hint: 'Nhập nội dung cần tìm kiếm',
                child: TextFormField(
                  controller: widget.searchFieldController,
                  focusNode: widget.searchFieldFocusNode,
                  decoration: InputDecoration(
                    hintText: 'Tìm bài học, chủ đề...',
                    hintStyle: GoogleFonts.inter(
                      fontSize: 14,
                      color: const Color(0xFF9E9EAE),
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: Color(0xFF8E8E9E),
                      size: 22,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    color: const Color(0xFF1E1E2C),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Semantics(
            button: true,
            label: 'Tìm kiếm bằng giọng nói',
            child: Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    Color(0xFF8E2DE2),
                    Color(0xFF4A00E0),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {}, // Đã điều khiển bằng phím Volume Down
                  borderRadius: BorderRadius.circular(24),
                  child: const Icon(
                    Icons.mic_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
              ),
            ),
          ),
        ],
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
                color: Color(0xFFF0EDFF),
              ),
              child: const Icon(
                Icons.search_off_rounded,
                size: 40,
                color: _primaryBlue,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Không tìm thấy bài học',
              style: GoogleFonts.roboto(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E1E2C),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Vui lòng thử tìm với từ khóa khác hoặc sử dụng giọng nói.',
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

class _SearchEntry {
  const _SearchEntry({
    required this.raw,
    required this.searchBlob,
  });

  final Map<String, dynamic> raw;
  final String searchBlob;
}

class _ScoredSearchEntry {
  const _ScoredSearchEntry({
    required this.entry,
    required this.score,
  });

  final _SearchEntry entry;
  final int score;
}
