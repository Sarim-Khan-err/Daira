import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../theme.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';
import '../../services/moderation_service.dart';
import 'comments_sheet.dart';

class FeedScreen extends ConsumerWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: DairaTheme.bg,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          _DairaAppBar(),
          _StoriesRow(),
          _FeedBody(),
        ],
      ),
    );
  }
}

// ─── App Bar ─────────────────────────────────────────────────────────────────
class _DairaAppBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      pinned: true,
      backgroundColor: DairaTheme.bg,
      elevation: 0,
      scrolledUnderElevation: 0,
      title: Row(
        children: [
          Text(
            'daira',
            style: TextStyle(
              fontFamily: 'serif',   // Brief moment of brand personality
              color: DairaTheme.accent,
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.0,
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.notifications_none_rounded,
              color: DairaTheme.textPrimary, size: 26),
          onPressed: () => Navigator.pushNamed(context, '/notifications'),
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}

// ─── Stories row (streak highlights) ─────────────────────────────────────────
// Shows avatars of people in your network who have completed today's task.
// This is the "pressure" mechanism — seeing active friends makes you act.
class _StoriesRow extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feedAsync = ref.watch(feedProvider);

    return SliverToBoxAdapter(
      child: feedAsync.when(
        data: (posts) {
          // Get unique authors who posted today
          final today = DateTime.now();
          final todayPosts = posts.where((p) {
            final d = p.createdAt;
            return d.year == today.year && d.month == today.month && d.day == today.day;
          }).toList();

          // De-duplicate by author
          final Map<String, ActivityPost> seenAuthors = {};
          for (final p in todayPosts) {
            seenAuthors.putIfAbsent(p.authorUid, () => p);
          }
          final uniquePosts = seenAuthors.values.toList();

          if (uniquePosts.isEmpty) return const SizedBox.shrink();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text('active today',
                    style: DairaText.username.copyWith(fontSize: 11, letterSpacing: 0.3)),
              ),
              SizedBox(
                height: 88,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  itemCount: uniquePosts.length,
                  itemBuilder: (context, i) =>
                      _StoryBubble(post: uniquePosts[i]),
                ),
              ),
              const Divider(height: 1, thickness: 0.5, color: DairaTheme.borderFaint),
            ],
          );
        },
        loading: () => const SizedBox.shrink(),
        error: (_, __) => const SizedBox.shrink(),
      ),
    );
  }
}

class _StoryBubble extends StatelessWidget {
  final ActivityPost post;
  const _StoryBubble({required this.post});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 14),
      child: Column(
        children: [
          // Orange ring = they completed today
          Container(
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [DairaTheme.accent, DairaTheme.streakFire],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: UserAvatar(
              avatarUrl: post.authorAvatarUrl,
              username: post.authorUsername,
              size: 48,
              showBorder: true,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            post.authorUsername,
            style: DairaText.username.copyWith(fontSize: 10),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

// ─── Feed body ────────────────────────────────────────────────────────────────
class _FeedBody extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feedAsync = ref.watch(feedProvider);

    return feedAsync.when(
      data: (posts) {
        if (posts.isEmpty) return _EmptyFeed();
        return SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, i) => ActivityCard(post: posts[i]),
            childCount: posts.length,
          ),
        );
      },
      loading: () => const SliverFillRemaining(
        child: Center(child: CircularProgressIndicator(
          color: DairaTheme.accent, strokeWidth: 2)),
      ),
      error: (e, _) => SliverFillRemaining(
        child: Center(child: Text('Could not load feed.',
            style: DairaText.caption)),
      ),
    );
  }
}

class _EmptyFeed extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('🌐', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 20),
            Text('Your feed is empty.',
                style: DairaText.displayName.copyWith(fontSize: 20)),
            const SizedBox(height: 8),
            Text(
              'Follow people from Discover to see their progress here.',
              style: DairaText.caption,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              style: dairaButtonPrimary,
              onPressed: () {
                // Switch to Discover tab (index 3)
                // The MainShell listens for this via a global key or tab controller
                Navigator.pushNamed(context, '/discover');
              },
              child: const Text('Find people to follow'),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Activity card ────────────────────────────────────────────────────────────
// The core unit of the feed. One card = one challenge completion.
// Designed to feel like an Instagram post — not a dashboard widget.
class ActivityCard extends ConsumerStatefulWidget {
  final ActivityPost post;
  const ActivityCard({super.key, required this.post});

  @override
  ConsumerState<ActivityCard> createState() => _ActivityCardState();
}

class _ActivityCardState extends ConsumerState<ActivityCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _likeController;
  late Animation<double> _likeScale;

  @override
  void initState() {
    super.initState();
    _likeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _likeScale = Tween<double>(begin: 1.0, end: 1.35).animate(
      CurvedAnimation(parent: _likeController, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _likeController.dispose();
    super.dispose();
  }

  Future<void> _handleLike() async {
    HapticFeedback.lightImpact();
    _likeController.forward().then((_) => _likeController.reverse());
    await ref.read(feedServiceProvider).toggleLike(widget.post);
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final currentUid = ref.watch(currentUidProvider);
    final isOwnPost = post.authorUid == currentUid;

    return Container(
      margin: const EdgeInsets.only(bottom: 1),
      color: DairaTheme.bg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: avatar + name + challenge + time
          _CardHeader(post: post, isOwnPost: isOwnPost),

          // The "post body" — what they completed
          _CardBody(post: post),

          // Actions: like, comment, share
          _CardActions(
            post: post,
            likeScale: _likeScale,
            onLike: _handleLike,
            onComment: () => _openComments(context, post),
          ),

          // Likes count
          if (post.likesCount > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Text(
                '${post.likesCount} ${post.likesCount == 1 ? 'like' : 'likes'}',
                style: DairaText.displayName.copyWith(fontSize: 13),
              ),
            ),

          // Note (reflection) if any
          if (post.note != null && post.note!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: '${post.authorUsername} ',
                      style: DairaText.displayName.copyWith(fontSize: 14),
                    ),
                    TextSpan(
                      text: post.note,
                      style: DairaText.caption.copyWith(
                          color: DairaTheme.textPrimary, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ),

          // Comment count shortcut
          if (post.commentsCount > 0)
            GestureDetector(
              onTap: () => _openComments(context, post),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  'View all ${post.commentsCount} comments',
                  style: DairaText.username.copyWith(fontSize: 13),
                ),
              ),
            ),

          // Timestamp
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: Text(
              timeago.format(post.createdAt),
              style: DairaText.timestamp,
            ),
          ),

          const Divider(height: 1, thickness: 0.5, color: DairaTheme.borderFaint),
        ],
      ),
    );
  }

  void _openComments(BuildContext context, ActivityPost post) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CommentsSheet(post: post),
    );
  }
}

// ─── Card sub-widgets ─────────────────────────────────────────────────────────

class _CardHeader extends StatelessWidget {
  final ActivityPost post;
  final bool isOwnPost;
  const _CardHeader({required this.post, required this.isOwnPost});

  void _showReportMenu(BuildContext context) {
    final reasons = ['Spam or misleading', 'Inappropriate content',
        'Harassment or hate speech', 'Self-harm content', 'Other'];
    showModalBottomSheet(
      context: context,
      backgroundColor: DairaTheme.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(margin: const EdgeInsets.symmetric(vertical: 10),
              width: 36, height: 4,
              decoration: BoxDecoration(color: DairaTheme.border,
                  borderRadius: BorderRadius.circular(2))),
          Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text('Report post',
                  style: DairaText.challengeTitle.copyWith(fontSize: 16))),
          ...reasons.map((r) => ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            title: Text(r, style: DairaText.caption.copyWith(
                color: DairaTheme.textPrimary)),
            onTap: () async {
              Navigator.pop(context);
              await ContentModerationService().reportContent(
                  targetId: post.id, targetType: 'post', reason: r);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text('Report submitted. Thank you.'),
                  behavior: SnackBarBehavior.floating,
                ));
              }
            },
          )),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pushNamed(
                context, '/profile', arguments: post.authorUid),
            child: UserAvatar(
              avatarUrl: post.authorAvatarUrl,
              username: post.authorUsername,
              size: 36,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              onTap: () => Navigator.pushNamed(
                  context, '/profile', arguments: post.authorUid),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(post.authorUsername, style: DairaText.displayName),
                  const SizedBox(height: 1),
                  // Challenge name — tappable
                  GestureDetector(
                    onTap: () => Navigator.pushNamed(
                        context, '/detail', arguments: post.challengeId),
                    child: Text(
                      post.challengeName,
                      style: DairaText.username.copyWith(
                        fontSize: 12,
                        color: DairaTheme.accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Streak badge
          if (post.streak > 1)
            _StreakBadge(streak: post.streak),
          if (isOwnPost) ...[
            const SizedBox(width: 8),
            Icon(Icons.more_horiz, color: DairaTheme.textTertiary, size: 20),
          ] else ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () => _showReportMenu(context),
              child: const Icon(Icons.more_horiz,
                  color: DairaTheme.textTertiary, size: 20),
            ),
          ],
        ],
      ),
    );
  }
}

class _StreakBadge extends StatelessWidget {
  final int streak;
  const _StreakBadge({required this.streak});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: DairaTheme.streakFire.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(
          color: DairaTheme.streakFire.withValues(alpha: 0.3),
          width: 0.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🔥', style: TextStyle(fontSize: 12)),
          const SizedBox(width: 4),
          Text(
            '$streak',
            style: DairaText.streakCount.copyWith(fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _CardBody extends StatelessWidget {
  final ActivityPost post;
  const _CardBody({required this.post});

  // Each challenge gets a deterministic color pair from its name
  // so the same challenge always looks the same in everyone's feed
  List<Color> _colorsFor(String name) {
    final pairs = [
      [const Color(0xFF1A1A2E), const Color(0xFFFF7A3D)], // navy + orange
      [const Color(0xFF0D1B2A), const Color(0xFF30D158)], // dark + green
      [const Color(0xFF1C0A2E), const Color(0xFF7F77DD)], // dark purple
      [const Color(0xFF1A0A0A), const Color(0xFFFF4D6D)], // dark + red
      [const Color(0xFF0A1A1A), const Color(0xFF5E8CBA)], // dark + blue
      [const Color(0xFF1A150A), const Color(0xFFFF9500)], // dark + amber
    ];
    final idx = name.isEmpty ? 0 : name.codeUnitAt(0) % pairs.length;
    return pairs[idx];
  }

  // Progress bar width as fraction (0.0 - 1.0)
  double get _progress {
    if (post.totalDays <= 0) return 0;
    return (post.day / post.totalDays).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final colors = _colorsFor(post.challengeName);
    final bg     = colors[0];
    final accent = colors[1];

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Stack(
        children: [
          // Background decorative circle — purely visual, zero cost
          Positioned(
            right: -30,
            top: -30,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withValues(alpha: 0.08),
              ),
            ),
          ),
          Positioned(
            right: 10,
            bottom: -20,
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withValues(alpha: 0.05),
              ),
            ),
          ),

          // Content
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top row: challenge name + day badge
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        post.challengeName,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(100),
                        border: Border.all(
                            color: accent.withValues(alpha: 0.4),
                            width: 0.5),
                      ),
                      child: Text(
                        'Day ${post.day}',
                        style: TextStyle(
                          color: accent,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Big completion text
                Text(
                  'Completed ✓',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),

                // Streak line
                if (post.streak > 1) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Text('🔥', style: TextStyle(fontSize: 14)),
                      const SizedBox(width: 4),
                      Text(
                        '${post.streak}-day streak',
                        style: TextStyle(
                          color: DairaTheme.streakFire,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 16),

                // Progress bar showing overall challenge progress
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${(_progress * 100).round()}% done',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.5),
                            fontSize: 11,
                          ),
                        ),
                        Text(
                          '${post.day} of ${post.totalDays} days',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.5),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: _progress,
                        minHeight: 4,
                        backgroundColor: Colors.white.withValues(alpha: 0.1),
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CardActions extends StatelessWidget {
  final ActivityPost post;
  final Animation<double> likeScale;
  final VoidCallback onLike;
  final VoidCallback onComment;

  const _CardActions({
    required this.post,
    required this.likeScale,
    required this.onLike,
    required this.onComment,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
      child: Row(
        children: [
          // Like button — scales on tap
          ScaleTransition(
            scale: likeScale,
            child: IconButton(
              icon: Icon(
                post.likedByCurrentUser
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: post.likedByCurrentUser
                    ? DairaTheme.likeRed
                    : DairaTheme.textSecondary,
                size: 24,
              ),
              onPressed: onLike,
              splashRadius: 20,
            ),
          ),
          // Comment button
          IconButton(
            icon: const Icon(Icons.chat_bubble_outline_rounded,
                color: DairaTheme.textSecondary, size: 23),
            onPressed: onComment,
            splashRadius: 20,
          ),
          const Spacer(),
          // Encouragement emoji reactions (future feature placeholder)
          IconButton(
            icon: const Icon(Icons.bolt_outlined,
                color: DairaTheme.textSecondary, size: 23),
            onPressed: () {}, // fire reaction — Phase 2
            splashRadius: 20,
          ),
        ],
      ),
    );
  }
}
