import 'package:flutter/material.dart';

/// AppSkeleton — Reusable Animated Skeleton Shimmer Widget
/// Thiết kế mượt mà, phản hồi chuyển động cho trải nghiệm tải dữ liệu cao cấp.
class AppSkeleton extends StatefulWidget {
  const AppSkeleton({
    super.key,
    this.width,
    this.height,
    this.borderRadius = 12.0,
    this.baseColor = const Color(0xFFE2E8F0),
    this.highlightColor = const Color(0xFFF8FAFC),
    this.margin,
  });

  final double? width;
  final double? height;
  final double borderRadius;
  final Color baseColor;
  final Color highlightColor;
  final EdgeInsetsGeometry? margin;

  @override
  State<AppSkeleton> createState() => _AppSkeletonState();
}

class _AppSkeletonState extends State<AppSkeleton> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();

    _animation = Tween<double>(begin: -2.0, end: 2.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          width: widget.width,
          height: widget.height,
          margin: widget.margin,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: LinearGradient(
              begin: Alignment(_animation.value - 1.0, 0.0),
              end: Alignment(_animation.value + 1.0, 0.0),
              colors: [
                widget.baseColor,
                widget.highlightColor,
                widget.baseColor,
              ],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
        );
      },
    );
  }
}

/// Skeleton cho Tab Cộng Đồng (CommunityTab)
class CommunityTabSkeleton extends StatelessWidget {
  const CommunityTabSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Đang tải dữ liệu Cộng đồng...',
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Ô Tìm kiếm & Dải bộ lọc
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE5E3ED)),
              ),
              child: Column(
                children: [
                  const AppSkeleton(height: 48, borderRadius: 14),
                  const SizedBox(height: 14),
                  Row(
                    children: List.generate(
                      4,
                      (index) => const Padding(
                        padding: EdgeInsets.only(right: 8),
                        child: AppSkeleton(width: 80, height: 40, borderRadius: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Tiến độ XP Cá Nhân
            const AppSkeleton(
              height: 100,
              borderRadius: 16,
              baseColor: Color(0xFF1E293B),
              highlightColor: Color(0xFF334155),
            ),

            const SizedBox(height: 16),

            // Cộng đồng đã tham gia
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE5E3ED)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppSkeleton(width: 180, height: 20, borderRadius: 6),
                  const SizedBox(height: 14),
                  ...List.generate(
                    2,
                    (index) => const Padding(
                      padding: EdgeInsets.only(bottom: 10),
                      child: AppSkeleton(
                        height: 120,
                        borderRadius: 14,
                        baseColor: Color(0xFF1E293B),
                        highlightColor: Color(0xFF334155),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // Top 10 Leaderboard
            const AppSkeleton(
              height: 220,
              borderRadius: 16,
              baseColor: Color(0xFF1E293B),
              highlightColor: Color(0xFF334155),
            ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton cho Kênh Nội dung (ChannelTab)
class ChannelTabSkeleton extends StatelessWidget {
  const ChannelTabSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Đang tải danh sách kênh đang theo dõi...',
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Section Header Title
            Row(
              children: const [
                AppSkeleton(width: 4, height: 22, borderRadius: 2),
                SizedBox(width: 8),
                AppSkeleton(width: 180, height: 20, borderRadius: 6),
              ],
            ),
            const SizedBox(height: 14),

            // Channel Cards List
            ...List.generate(
              4,
              (index) => Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFE5E3ED)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Avatar Skeleton Circle
                    const AppSkeleton(width: 58, height: 58, borderRadius: 29),
                    const SizedBox(width: 14),

                    // Main Info Skeleton Column
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const AppSkeleton(width: 140, height: 16, borderRadius: 4),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: const [
                              AppSkeleton(width: 110, height: 20, borderRadius: 8),
                              AppSkeleton(width: 80, height: 20, borderRadius: 8),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const AppSkeleton(width: 160, height: 12, borderRadius: 4),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Action Button Skeleton
                    const AppSkeleton(
                      width: 44,
                      height: 44,
                      borderRadius: 12,
                      baseColor: Color(0xFFFEE2E2),
                      highlightColor: Color(0xFFFEF2F2),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton cho Kênh Tác Giả (ChannelDetailScreen)
class ChannelDetailSkeleton extends StatelessWidget {
  const ChannelDetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Đang tải thông tin kênh tác giả...',
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Banner & Creator Profile Card
            const AppSkeleton(height: 140, borderRadius: 20),
            const SizedBox(height: 16),
            Row(
              children: [
                const AppSkeleton(width: 72, height: 72, borderRadius: 36),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      AppSkeleton(width: double.infinity, height: 20, borderRadius: 4),
                      SizedBox(height: 8),
                      AppSkeleton(width: 100, height: 14, borderRadius: 4),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                const AppSkeleton(width: 84, height: 38, borderRadius: 20),
              ],
            ),
            const SizedBox(height: 20),

            // Tab bar chips
            Row(
              children: List.generate(
                3,
                (index) => const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: AppSkeleton(width: 100, height: 36, borderRadius: 18),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Roadmaps / Missions Cards
            ...List.generate(
              3,
              (index) => const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: AppSkeleton(height: 140, borderRadius: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton cho Tab Yêu Thích (FavoriteTab)
class FavoriteTabSkeleton extends StatelessWidget {
  const FavoriteTabSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Đang tải danh sách phát yêu thích...',
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                AppSkeleton(width: 180, height: 22, borderRadius: 6),
                AppSkeleton(width: 120, height: 38, borderRadius: 12),
              ],
            ),
            const SizedBox(height: 16),
            ...List.generate(
              4,
              (index) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5E3ED)),
                ),
                child: Row(
                  children: [
                    const AppSkeleton(width: 54, height: 54, borderRadius: 14),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          AppSkeleton(width: 160, height: 18, borderRadius: 4),
                          SizedBox(height: 8),
                          AppSkeleton(width: 100, height: 13, borderRadius: 4),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const AppSkeleton(width: 24, height: 24, borderRadius: 6),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton cho Chi tiết Danh sách phát (PlaylistDetailScreen)
class PlaylistDetailSkeleton extends StatelessWidget {
  const PlaylistDetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Đang tải chi tiết danh sách phát...',
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Top Banner Card
            const AppSkeleton(height: 160, borderRadius: 20),
            const SizedBox(height: 20),

            // Track Items List
            ...List.generate(
              4,
              (index) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5E3ED)),
                ),
                child: Row(
                  children: [
                    const AppSkeleton(width: 48, height: 48, borderRadius: 24),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          AppSkeleton(width: double.infinity, height: 16, borderRadius: 4),
                          SizedBox(height: 8),
                          AppSkeleton(width: 120, height: 13, borderRadius: 4),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    const AppSkeleton(width: 40, height: 26, borderRadius: 8),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton cho Trang Lịch Sử Nghe (HistoryTab)
class HistoryTabSkeleton extends StatelessWidget {
  const HistoryTabSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Đang tải lịch sử nghe audio...',
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Section Header Badge
            Row(
              children: const [
                AppSkeleton(width: 30, height: 30, borderRadius: 8),
                SizedBox(width: 10),
                AppSkeleton(width: 120, height: 20, borderRadius: 6),
              ],
            ),
            const SizedBox(height: 12),

            // History Audio Items
            ...List.generate(
              4,
              (index) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5E3ED)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          AppSkeleton(width: double.infinity, height: 18, borderRadius: 4),
                          SizedBox(height: 8),
                          AppSkeleton(width: 140, height: 14, borderRadius: 4),
                          SizedBox(height: 8),
                          AppSkeleton(width: 100, height: 12, borderRadius: 4),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Column(
                      children: const [
                        AppSkeleton(width: 48, height: 48, borderRadius: 24),
                        SizedBox(height: 6),
                        AppSkeleton(width: 40, height: 12, borderRadius: 4),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton cho HomeTab
class HomeTabSkeleton extends StatelessWidget {
  const HomeTabSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Đang tải nội dung trang chủ...',
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Daily challenge / banner
            const AppSkeleton(height: 110, borderRadius: 18),
            const SizedBox(height: 20),

            // Topic Chips Row
            Row(
              children: List.generate(
                4,
                (index) => const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: AppSkeleton(width: 90, height: 38, borderRadius: 20),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Lessons List
            ...List.generate(
              3,
              (index) => const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    AppSkeleton(width: 64, height: 64, borderRadius: 12),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppSkeleton(width: double.infinity, height: 18, borderRadius: 4),
                          SizedBox(height: 8),
                          AppSkeleton(width: 120, height: 14, borderRadius: 4),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton cho PlaylistTab
class PlaylistTabSkeleton extends StatelessWidget {
  const PlaylistTabSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Đang tải danh sách bài học...',
      child: ListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: 4,
        itemBuilder: (context, index) {
          return const Padding(
            padding: EdgeInsets.only(bottom: 14),
            child: AppSkeleton(height: 90, borderRadius: 16),
          );
        },
      ),
    );
  }
}
