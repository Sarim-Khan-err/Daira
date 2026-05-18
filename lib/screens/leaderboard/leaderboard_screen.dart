import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../theme.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';

class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  ConsumerState<LeaderboardScreen> createState() =>
      _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DairaTheme.bg,
      body: NestedScrollView(
        physics: const BouncingScrollPhysics(),
        headerSliverBuilder: (_, __) => [
          SliverAppBar(
            backgroundColor: DairaTheme.bg,
            elevation: 0,
            scrolledUnderElevation: 0,
            pinned: true,
            leading: const BackButton(color: DairaTheme.textPrimary),
            title: Text('Leaderboard',
                style: Theme.of(context).appBarTheme.titleTextStyle),
            bottom: TabBar(
              controller: _tabs,
              indicatorColor: DairaTheme.accent,
              indicatorSize: TabBarIndicatorSize.label,
              indicatorWeight: 2,
              labelColor: DairaTheme.accent,
              unselectedLabelColor: DairaTheme.textSecondary,
              labelStyle: const TextStyle(
                  fontWeight: FontWeight.w600, fontSize: 14),
              tabs: const [
                Tab(text: 'My Challenges'),
                Tab(text: 'Global'),
              ],
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabs,
          children: const [
            _MyChallengesLeaderboard(),
            _GlobalLeaderboard(),
          ],
        ),
      ),
    );
  }
}

// ─── My challenges leaderboard ────────────────────────────────────────────────
// Shows leaderboard for each challenge the current user is in.
class _MyChallengesLeaderboard extends ConsumerWidget {
  const _MyChallengesLeaderboard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final challengesAsync = ref.watch(myChallengesProvider);

    return challengesAsync.when(
      data: (challenges) {
        // Only show community/group challenges — personal ones have no peers
        final social = challenges
            .where((c) =>
                c.type != ChallengeType.personal &&
                c.participantsCount > 1)
            .toList();

        if (social.isEmpty) {
          return _EmptyLeaderboard(
            message:
                'Join a community challenge to see rankings.',
            emoji: '🏆',
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          physics: const BouncingScrollPhysics(),
          itemCount: social.length,
          itemBuilder: (_, i) => _ChallengeLeaderboardCard(
            challenge: social[i],
          ),
        );
      },
      loading: () => const Center(
          child: CircularProgressIndicator(
              color: DairaTheme.accent, strokeWidth: 2)),
      error: (_, __) => const Center(
          child: Text('Could not load.',
              style: TextStyle(color: DairaTheme.textSecondary))),
    );
  }
}

class _ChallengeLeaderboardCard extends ConsumerWidget {
  final ChallengeModel challenge;
  const _ChallengeLeaderboardCard({required this.challenge});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: DairaDecor.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Challenge header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(challenge.name,
                      style: DairaText.displayName.copyWith(fontSize: 15)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 3),
                  decoration: DairaDecor.pill,
                  child: Text(
                    '${challenge.participantsCount} participants',
                    style: DairaText.taskLabel.copyWith(fontSize: 10),
                  ),
                ),
              ],
            ),
          ),

          const Divider(
              height: 1,
              thickness: 0.5,
              color: DairaTheme.borderFaint),

          // Leaderboard entries
          _ChallengeRankings(challengeId: challenge.id),
        ],
      ),
    );
  }
}

class _ChallengeRankings extends ConsumerWidget {
  final String challengeId;
  const _ChallengeRankings({required this.challengeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentUid = ref.read(currentUidProvider);

    return StreamBuilder<List<LeaderboardEntry>>(
      stream: ref.read(profileServiceProvider).watchLeaderboard(challengeId),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Center(
                child: CircularProgressIndicator(
                    color: DairaTheme.accent, strokeWidth: 2)),
          );
        }
        final entries = snapshot.data!;
        if (entries.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: Text('Be the first to complete a task!',
                  style: DairaText.caption),
            ),
          );
        }
        return Column(
          children: entries.take(10).toList().asMap().entries.map((e) =>
            _RankRow(
              entry: e.value,
              rank: e.key + 1,
              isCurrentUser: e.value.uid == currentUid,
            ),
          ).toList(),
        );
      },
    );
  }
}

// ─── Global leaderboard ───────────────────────────────────────────────────────
// Ranks all users by total streak days — a global prestige score.
class _GlobalLeaderboard extends ConsumerWidget {
  const _GlobalLeaderboard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .orderBy('totalStreakDays', descending: true)
          .limit(50)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(
              child: CircularProgressIndicator(
                  color: DairaTheme.accent, strokeWidth: 2));
        }

        final docs = snapshot.data!.docs;
        if (docs.isEmpty) {
          return _EmptyLeaderboard(
            message: 'No one on the global board yet. Start a challenge!',
            emoji: '🌍',
          );
        }

        final currentUid = ref.read(currentUidProvider);
        final users =
            docs.map(UserModel.fromFirestore).toList();

        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // Top 3 podium
            if (users.length >= 3)
              SliverToBoxAdapter(
                child: _Podium(
                  first: users[0],
                  second: users[1],
                  third: users[2],
                ),
              ),

            // Full ranked list
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (_, i) {
                    final user = users[i];
                    final entry = LeaderboardEntry(
                      uid: user.uid,
                      username: user.username,
                      avatarUrl: user.avatarUrl,
                      points: user.totalStreakDays,
                      streak: user.longestStreak,
                      rank: i + 1,
                    );
                    return _RankRow(
                      entry: entry,
                      rank: i + 1,
                      isCurrentUser: user.uid == currentUid,
                    );
                  },
                  childCount: users.length,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ─── Top-3 Podium ─────────────────────────────────────────────────────────────
class _Podium extends StatelessWidget {
  final UserModel first;
  final UserModel second;
  final UserModel third;
  const _Podium(
      {required this.first, required this.second, required this.third});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      padding: const EdgeInsets.symmetric(vertical: 24),
      decoration: DairaDecor.accentCard,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // 2nd place
          _PodiumColumn(user: second, rank: 2, height: 70),
          // 1st place — tallest
          _PodiumColumn(user: first, rank: 1, height: 90),
          // 3rd place
          _PodiumColumn(user: third, rank: 3, height: 55),
        ],
      ),
    );
  }
}

class _PodiumColumn extends StatelessWidget {
  final UserModel user;
  final int rank;
  final double height;
  const _PodiumColumn(
      {required this.user, required this.rank, required this.height});

  String get _medal {
    switch (rank) {
      case 1: return '🥇';
      case 2: return '🥈';
      case 3: return '🥉';
      default: return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(_medal, style: TextStyle(fontSize: rank == 1 ? 28 : 22)),
        const SizedBox(height: 8),
        UserAvatar(
          avatarUrl: user.avatarUrl,
          username: user.username,
          size: rank == 1 ? 56 : 44,
        ),
        const SizedBox(height: 6),
        Text(
          user.username,
          style: DairaText.displayName.copyWith(
              fontSize: rank == 1 ? 13 : 11),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Text(
          '${user.totalStreakDays}d',
          style: DairaText.streakCount.copyWith(
              fontSize: rank == 1 ? 16 : 13),
        ),
        const SizedBox(height: 8),
        // Podium block
        Container(
          width: rank == 1 ? 80 : 64,
          height: height,
          decoration: BoxDecoration(
            color: rank == 1
                ? DairaTheme.accent.withValues(alpha: 0.25)
                : DairaTheme.surface,
            borderRadius: const BorderRadius.vertical(
                top: Radius.circular(8)),
            border: Border.all(
              color: rank == 1
                  ? DairaTheme.accent.withValues(alpha: 0.4)
                  : DairaTheme.border,
              width: 0.5,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            '$rank',
            style: TextStyle(
              color: rank == 1
                  ? DairaTheme.accent
                  : DairaTheme.textTertiary,
              fontWeight: FontWeight.w800,
              fontSize: 20,
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Rank row ─────────────────────────────────────────────────────────────────
class _RankRow extends StatelessWidget {
  final LeaderboardEntry entry;
  final int rank;
  final bool isCurrentUser;
  const _RankRow(
      {required this.entry,
      required this.rank,
      required this.isCurrentUser});

  Color get _rankColor {
    switch (rank) {
      case 1: return const Color(0xFFFFD700);
      case 2: return const Color(0xFFC0C0C0);
      case 3: return const Color(0xFFCD7F32);
      default: return DairaTheme.textTertiary;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: isCurrentUser
            ? DairaTheme.accentSoft
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        border: isCurrentUser
            ? Border.all(
                color: DairaTheme.accent.withValues(alpha: 0.25),
                width: 0.5)
            : null,
      ),
      child: Row(
        children: [
          // Rank number
          SizedBox(
            width: 28,
            child: Text(
              '$rank',
              style: TextStyle(
                color: _rankColor,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(width: 12),

          // Avatar
          UserAvatar(
            avatarUrl: entry.avatarUrl,
            username: entry.username,
            size: 36,
          ),
          const SizedBox(width: 12),

          // Name
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.username,
                  style: DairaText.displayName.copyWith(
                    color: isCurrentUser
                        ? DairaTheme.accent
                        : DairaTheme.textPrimary,
                    fontSize: 14,
                  ),
                ),
                if (entry.streak > 0)
                  Text(
                    '🔥 ${entry.streak}-day best streak',
                    style: DairaText.timestamp.copyWith(fontSize: 11),
                  ),
              ],
            ),
          ),

          // Points
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${entry.points}',
                style: DairaText.statNumber.copyWith(fontSize: 18),
              ),
              Text('days', style: DairaText.statLabel),
            ],
          ),
        ],
      ),
    );
  }
}

// ─── Empty states ─────────────────────────────────────────────────────────────
class _EmptyLeaderboard extends StatelessWidget {
  final String message;
  final String emoji;
  const _EmptyLeaderboard(
      {required this.message, required this.emoji});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 48)),
          const SizedBox(height: 20),
          Text(message,
              style: DairaText.caption, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
