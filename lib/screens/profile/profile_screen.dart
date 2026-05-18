import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../theme.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';
import 'edit_profile_screen.dart';

class ProfileScreen extends ConsumerWidget {
  final String uid;
  const ProfileScreen({super.key, required this.uid});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(userProfileProvider(uid));
    final currentUid = ref.watch(currentUidProvider);
    final isSelf = uid == currentUid;

    return Scaffold(
      backgroundColor: DairaTheme.bg,
      body: userAsync.when(
        data: (user) {
          if (user == null) {
            return const Center(
              child: Text('User not found.',
                  style: TextStyle(color: DairaTheme.textSecondary)),
            );
          }
          return _ProfileBody(
              user: user, isSelf: isSelf);
        },
        loading: () => const Center(
            child: CircularProgressIndicator(
                color: DairaTheme.accent, strokeWidth: 2)),
        error: (_, __) => const Center(
            child: Text('Could not load profile.',
                style: TextStyle(color: DairaTheme.textSecondary))),
      ),
    );
  }
}

class _ProfileBody extends ConsumerWidget {
  final UserModel user;
  final bool isSelf;
  const _ProfileBody({required this.user, required this.isSelf});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activityAsync = ref.watch(userActivityProvider(user.uid));
    final isFollowingAsync = ref.watch(isFollowingProvider(user.uid));

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        // ── App bar ──────────────────────────────────────────────────────────
        SliverAppBar(
          backgroundColor: DairaTheme.bg,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: const BackButton(color: DairaTheme.textPrimary),
          title: Text('@${user.username}',
              style: Theme.of(context).appBarTheme.titleTextStyle
                  ?.copyWith(fontSize: 16)),
          actions: [
            if (isSelf)
              IconButton(
                icon: const Icon(Icons.edit_outlined,
                    color: DairaTheme.textPrimary, size: 22),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => EditProfileScreen(user: user),
                  ),
                ),
              ),
            const SizedBox(width: 4),
          ],
        ),

        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header: avatar + stats ──────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Avatar (larger on profile)
                    UserAvatar(
                      avatarUrl: user.avatarUrl,
                      username: user.username,
                      size: 80,
                    ),
                    const SizedBox(width: 24),
                    // Stats grid — like Instagram's follower row
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _StatColumn(
                            value: '${user.totalChallenges}',
                            label: 'challenges',
                          ),
                          GestureDetector(
                            onTap: () => Navigator.pushNamed(
                              context,
                              '/followers',
                              arguments: user.uid,
                            ),
                            child: _StatColumn(
                              value: '${user.followersCount}',
                              label: 'followers',
                            ),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.pushNamed(
                              context,
                              '/following',
                              arguments: user.uid,
                            ),
                            child: _StatColumn(
                              value: '${user.followingCount}',
                              label: 'following',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // ── Display name + bio ────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user.displayName,
                        style: DairaText.displayName.copyWith(fontSize: 16)),
                    if (user.bio != null && user.bio!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(user.bio!,
                          style: DairaText.caption.copyWith(
                              color: DairaTheme.textPrimary)),
                    ],
                    if (user.interestTags.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: user.interestTags.map((tag) => Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: DairaDecor.pill,
                          child: Text(tag,
                              style: DairaText.taskLabel.copyWith(
                                  fontSize: 11)),
                        )).toList(),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // ── Streak + longest streak badges ───────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    _BadgeTile(
                      emoji: '🔥',
                      label: 'Best streak',
                      value: '${user.longestStreak} days',
                    ),
                    const SizedBox(width: 10),
                    _BadgeTile(
                      emoji: '✅',
                      label: 'Total days',
                      value: '${user.totalStreakDays}',
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // ── Follow / Edit button ─────────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: isSelf
                    ? OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: DairaTheme.textPrimary,
                          side: const BorderSide(
                              color: DairaTheme.border, width: 0.5),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                          minimumSize:
                              const Size(double.infinity, 40),
                        ),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                EditProfileScreen(user: user),
                          ),
                        ),
                        child: const Text('Edit profile',
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14)),
                      )
                    : isFollowingAsync.when(
                        data: (following) => _FollowProfileButton(
                          uid: user.uid,
                          isFollowing: following,
                        ),
                        loading: () => const Center(
                          child: SizedBox(
                            width: 24, height: 24,
                            child: CircularProgressIndicator(
                                color: DairaTheme.accent,
                                strokeWidth: 2),
                          ),
                        ),
                        error: (_, __) => const SizedBox.shrink(),
                      ),
              ),

              const SizedBox(height: 24),

              const Divider(
                  height: 1, thickness: 0.5, color: DairaTheme.border),

              // ── Activity header ──────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Text('Activity',
                    style: DairaText.displayName.copyWith(fontSize: 15)),
              ),
            ],
          ),
        ),

        // ── Activity posts ────────────────────────────────────────────────
        activityAsync.when(
          data: (posts) {
            if (posts.isEmpty) {
              return SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(40),
                  child: Center(
                    child: Text(
                      isSelf
                          ? 'Complete your first task to appear here.'
                          : 'No activity yet.',
                      style: DairaText.caption,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              );
            }
            return SliverList(
              delegate: SliverChildBuilderDelegate(
                (_, i) => _ProfileActivityRow(post: posts[i]),
                childCount: posts.length,
              ),
            );
          },
          loading: () => const SliverToBoxAdapter(
            child: Center(
                child: Padding(
              padding: EdgeInsets.all(40),
              child: CircularProgressIndicator(
                  color: DairaTheme.accent, strokeWidth: 2),
            )),
          ),
          error: (_, __) => const SliverToBoxAdapter(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: Text('Could not load activity.',
                    style: TextStyle(color: DairaTheme.textSecondary)),
              ),
            ),
          ),
        ),

        const SliverToBoxAdapter(child: SizedBox(height: 80)),
      ],
    );
  }
}

// ─── Stat column (challenges / followers / following) ────────────────────────
class _StatColumn extends StatelessWidget {
  final String value;
  final String label;
  const _StatColumn({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: DairaText.statNumber),
        const SizedBox(height: 2),
        Text(label, style: DairaText.statLabel),
      ],
    );
  }
}

// ─── Badge tile ───────────────────────────────────────────────────────────────
class _BadgeTile extends StatelessWidget {
  final String emoji;
  final String label;
  final String value;
  const _BadgeTile(
      {required this.emoji, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: DairaDecor.card,
        child: Row(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    style: DairaText.statNumber.copyWith(fontSize: 16)),
                Text(label, style: DairaText.statLabel),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Follow button (profile page variant — full width) ───────────────────────
class _FollowProfileButton extends ConsumerStatefulWidget {
  final String uid;
  final bool isFollowing;
  const _FollowProfileButton(
      {required this.uid, required this.isFollowing});

  @override
  ConsumerState<_FollowProfileButton> createState() =>
      _FollowProfileButtonState();
}

class _FollowProfileButtonState
    extends ConsumerState<_FollowProfileButton> {
  bool _loading = false;

  Future<void> _toggle() async {
    setState(() => _loading = true);
    try {
      if (widget.isFollowing) {
        await ref.read(followServiceProvider).unfollow(widget.uid);
      } else {
        await ref.read(followServiceProvider).follow(widget.uid);
        // Refresh the feed so new following's posts appear
        ref.invalidate(followingUidsProvider);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 40,
      child: _loading
          ? const Center(
              child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      color: DairaTheme.accent, strokeWidth: 2)))
          : widget.isFollowing
              ? OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: DairaTheme.textPrimary,
                    side: const BorderSide(
                        color: DairaTheme.border, width: 0.5),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _toggle,
                  child: const Text('Following',
                      style: TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 14)),
                )
              : ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: DairaTheme.accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    elevation: 0,
                  ),
                  onPressed: _toggle,
                  child: const Text('Follow',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14)),
                ),
    );
  }
}

// ─── Profile activity row ─────────────────────────────────────────────────────
class _ProfileActivityRow extends StatelessWidget {
  final ActivityPost post;
  const _ProfileActivityRow({required this.post});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      decoration: const BoxDecoration(
        border: Border(
            bottom: BorderSide(color: DairaTheme.borderFaint, width: 0.5)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: DairaTheme.accentSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.check_rounded,
                color: DairaTheme.accent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(post.challengeName,
                    style: DairaText.displayName.copyWith(fontSize: 14),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 3),
                Text('Day ${post.day} complete · 🔥 ${post.streak}',
                    style: DairaText.username.copyWith(fontSize: 12)),
              ],
            ),
          ),
          Text(timeago.format(post.createdAt), style: DairaText.timestamp),
        ],
      ),
    );
  }
}
