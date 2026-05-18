import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../theme.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';
import '../profile/profile_screen.dart';

// ─── Followers Screen ─────────────────────────────────────────────────────────
class FollowersScreen extends ConsumerWidget {
  final String uid;
  const FollowersScreen({super.key, required this.uid});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usersAsync = ref.watch(followersProvider(uid));
    final userAsync  = ref.watch(userProfileProvider(uid));
    final username   = userAsync.asData?.value?.username ?? '';

    return Scaffold(
      backgroundColor: DairaTheme.bg,
      appBar: AppBar(
        backgroundColor: DairaTheme.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: const BackButton(color: DairaTheme.textPrimary),
        title: Text(
          username.isNotEmpty ? '@$username' : 'Followers',
          style: Theme.of(context)
              .appBarTheme
              .titleTextStyle
              ?.copyWith(fontSize: 16),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(36),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: usersAsync.when(
              data: (users) => Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${users.length} followers',
                  style: DairaText.username.copyWith(fontSize: 13),
                ),
              ),
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
          ),
        ),
      ),
      body: usersAsync.when(
        data: (users) => users.isEmpty
            ? _EmptyFollow(
                message: username.isNotEmpty
                    ? '@$username has no followers yet.'
                    : 'No followers yet.',
                emoji: '👤',
              )
            : ListView.separated(
                physics: const BouncingScrollPhysics(),
                itemCount: users.length,
                separatorBuilder: (_, __) => const Divider(
                    height: 1,
                    thickness: 0.5,
                    color: DairaTheme.borderFaint,
                    indent: 70),
                itemBuilder: (_, i) => _FollowUserRow(user: users[i]),
              ),
        loading: () => const Center(
            child: CircularProgressIndicator(
                color: DairaTheme.accent, strokeWidth: 2)),
        error: (_, __) => const Center(
            child: Text('Could not load followers.',
                style: TextStyle(color: DairaTheme.textSecondary))),
      ),
    );
  }
}

// ─── Following Screen ─────────────────────────────────────────────────────────
class FollowingScreen extends ConsumerWidget {
  final String uid;
  const FollowingScreen({super.key, required this.uid});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usersAsync = ref.watch(followingProvider(uid));
    final userAsync  = ref.watch(userProfileProvider(uid));
    final username   = userAsync.asData?.value?.username ?? '';

    return Scaffold(
      backgroundColor: DairaTheme.bg,
      appBar: AppBar(
        backgroundColor: DairaTheme.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: const BackButton(color: DairaTheme.textPrimary),
        title: Text(
          username.isNotEmpty ? '@$username' : 'Following',
          style: Theme.of(context)
              .appBarTheme
              .titleTextStyle
              ?.copyWith(fontSize: 16),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(36),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: usersAsync.when(
              data: (users) => Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Following ${users.length} people',
                  style: DairaText.username.copyWith(fontSize: 13),
                ),
              ),
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
          ),
        ),
      ),
      body: usersAsync.when(
        data: (users) => users.isEmpty
            ? _EmptyFollow(
                message: username.isNotEmpty
                    ? "@$username isn't following anyone yet."
                    : 'Not following anyone yet.',
                emoji: '🔭',
              )
            : ListView.separated(
                physics: const BouncingScrollPhysics(),
                itemCount: users.length,
                separatorBuilder: (_, __) => const Divider(
                    height: 1,
                    thickness: 0.5,
                    color: DairaTheme.borderFaint,
                    indent: 70),
                itemBuilder: (_, i) => _FollowUserRow(user: users[i]),
              ),
        loading: () => const Center(
            child: CircularProgressIndicator(
                color: DairaTheme.accent, strokeWidth: 2)),
        error: (_, __) => const Center(
            child: Text('Could not load.',
                style: TextStyle(color: DairaTheme.textSecondary))),
      ),
    );
  }
}

// ─── Shared user row ──────────────────────────────────────────────────────────
class _FollowUserRow extends ConsumerWidget {
  final UserModel user;
  const _FollowUserRow({required this.user});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentUid     = ref.watch(currentUidProvider);
    final isSelf         = user.uid == currentUid;
    final isFollowingAsync = ref.watch(isFollowingProvider(user.uid));

    return ListTile(
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ProfileScreen(uid: user.uid)),
      ),
      leading: UserAvatar(
        avatarUrl: user.avatarUrl,
        username: user.username,
        size: 46,
      ),
      title: Text(user.displayName, style: DairaText.displayName),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('@${user.username}',
              style: DairaText.username.copyWith(fontSize: 12)),
          if (user.bio != null && user.bio!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              user.bio!,
              style: DairaText.timestamp.copyWith(fontSize: 12),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
      trailing: isSelf
          ? null
          : isFollowingAsync.when(
              data: (following) => _FollowBtn(
                uid: user.uid,
                isFollowing: following,
              ),
              loading: () => const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      color: DairaTheme.accent, strokeWidth: 2)),
              error: (_, __) => const SizedBox.shrink(),
            ),
    );
  }
}

class _FollowBtn extends ConsumerStatefulWidget {
  final String uid;
  final bool isFollowing;
  const _FollowBtn({required this.uid, required this.isFollowing});

  @override
  ConsumerState<_FollowBtn> createState() => _FollowBtnState();
}

class _FollowBtnState extends ConsumerState<_FollowBtn> {
  bool _loading = false;

  Future<void> _toggle() async {
    setState(() => _loading = true);
    try {
      if (widget.isFollowing) {
        await ref.read(followServiceProvider).unfollow(widget.uid);
      } else {
        await ref.read(followServiceProvider).follow(widget.uid);
        ref.invalidate(followingUidsProvider);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _loading ? null : _toggle,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: widget.isFollowing
              ? DairaTheme.surfaceAlt
              : DairaTheme.accent,
          borderRadius: BorderRadius.circular(100),
          border: widget.isFollowing
              ? Border.all(color: DairaTheme.border, width: 0.5)
              : null,
        ),
        child: _loading
            ? const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                    color: DairaTheme.accent, strokeWidth: 2))
            : Text(
                widget.isFollowing ? 'Following' : 'Follow',
                style: TextStyle(
                  color: widget.isFollowing
                      ? DairaTheme.textSecondary
                      : Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
      ),
    );
  }
}

// ─── Empty state ──────────────────────────────────────────────────────────────
class _EmptyFollow extends StatelessWidget {
  final String message;
  final String emoji;
  const _EmptyFollow({required this.message, required this.emoji});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 44)),
            const SizedBox(height: 20),
            Text(message,
                style: DairaText.caption, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
