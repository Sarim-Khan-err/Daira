import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../theme.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';
import 'challenge_detail_screen.dart';
import 'complete_task_sheet.dart';

class ChallengesScreen extends ConsumerWidget {
  const ChallengesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final challengesAsync = ref.watch(myChallengesProvider);

    return Scaffold(
      backgroundColor: DairaTheme.bg,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // App bar with summary stats
          _ChallengesAppBar(),

          // Today's summary header
          SliverToBoxAdapter(
            child: challengesAsync.when(
              data: (challenges) => _TodayHeader(challenges: challenges),
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
          ),

          // Challenge list
          challengesAsync.when(
            data: (challenges) {
              if (challenges.isEmpty) return _EmptyChallenges();
              return SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) => _ChallengeCard(challenge: challenges[i]),
                  childCount: challenges.length,
                ),
              );
            },
            loading: () => const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator(
                  color: DairaTheme.accent, strokeWidth: 2)),
            ),
            error: (_, __) => SliverFillRemaining(
              child: Center(child: Text('Something went wrong.',
                  style: DairaText.caption)),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),
    );
  }
}

class _ChallengesAppBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      pinned: true,
      backgroundColor: DairaTheme.bg,
      elevation: 0,
      scrolledUnderElevation: 0,
      title: Text('My Challenges',
          style: Theme.of(context).appBarTheme.titleTextStyle),
      actions: [
        IconButton(
          icon: const Icon(Icons.emoji_events_outlined,
              color: DairaTheme.textPrimary, size: 24),
          onPressed: () => Navigator.pushNamed(context, '/leaderboard'),
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}

// ─── Today's summary ──────────────────────────────────────────────────────────
class _TodayHeader extends StatelessWidget {
  final List<ChallengeModel> challenges;
  const _TodayHeader({required this.challenges});

  @override
  Widget build(BuildContext context) {
    final total     = challenges.length;
    final doneToday = challenges.where((c) => c.isCompletedToday).length;
    final allDone   = total > 0 && doneToday == total;

    if (total == 0) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(20),
      decoration: allDone
          ? BoxDecoration(
              color: DairaTheme.successGreen.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: DairaTheme.successGreen.withValues(alpha: 0.25),
                width: 0.5,
              ),
            )
          : DairaDecor.card,
      child: Row(
        children: [
          // Progress ring (simple)
          SizedBox(
            width: 52,
            height: 52,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: total == 0 ? 0 : doneToday / total,
                  backgroundColor: DairaTheme.border,
                  color: allDone ? DairaTheme.successGreen : DairaTheme.accent,
                  strokeWidth: 4,
                ),
                Text(
                  '$doneToday/$total',
                  style: DairaText.statLabel.copyWith(
                    color: DairaTheme.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  allDone ? 'All done for today! 🎉' : 'Today\'s tasks',
                  style: DairaText.displayName.copyWith(fontSize: 16),
                ),
                const SizedBox(height: 4),
                Text(
                  allDone
                      ? 'You completed all your daily tasks.'
                      : '$doneToday of $total challenges completed today.',
                  style: DairaText.username.copyWith(fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Individual challenge card ────────────────────────────────────────────────
class _ChallengeCard extends ConsumerWidget {
  final ChallengeModel challenge;
  const _ChallengeCard({required this.challenge});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final task    = challenge.todayTask;
    final isDone  = challenge.isCompletedToday;
    final isOver  = challenge.isFinished;
    final completing = ref.watch(completingChallengeIdProvider) == challenge.id;

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChallengeDetailScreen(challengeId: challenge.id),
        ),
      ),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: DairaTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDone
                ? DairaTheme.successGreen.withValues(alpha: 0.3)
                : DairaTheme.border,
            width: 0.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Challenge title + streak
            Row(
              children: [
                Expanded(
                  child: Text(challenge.name,
                      style: DairaText.challengeTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
                if (challenge.currentStreak > 0)
                  _MiniStreak(streak: challenge.currentStreak),
              ],
            ),

            const SizedBox(height: 14),

            // Today's task — the most important piece of information
            if (!isOver && task != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: isDone
                    ? BoxDecoration(
                        color: DairaTheme.successGreen.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(10),
                      )
                    : DairaDecor.accentCard,
                child: Row(
                  children: [
                    Icon(
                      isDone
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: isDone
                          ? DairaTheme.successGreen
                          : DairaTheme.accent,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Day ${challenge.currentDay}',
                            style: DairaText.taskLabel.copyWith(
                              color: isDone
                                  ? DairaTheme.successGreen
                                  : DairaTheme.accent,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(task.title,
                              style: DairaText.caption.copyWith(
                                color: DairaTheme.textPrimary,
                                fontWeight: isDone
                                    ? FontWeight.w400
                                    : FontWeight.w500,
                                decoration: isDone
                                    ? TextDecoration.lineThrough
                                    : null,
                              )),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            else if (isOver)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: DairaTheme.successGreen.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('Challenge complete! 🎉',
                    style: DairaText.taskLabel.copyWith(
                        color: DairaTheme.successGreen)),
              ),

            const SizedBox(height: 14),

            // Progress bar + action
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: challenge.progress,
                          minHeight: 4,
                          backgroundColor: DairaTheme.border,
                          color: isDone
                              ? DairaTheme.successGreen
                              : DairaTheme.accent,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${challenge.daysCompleted} of ${challenge.totalDays} days',
                        style: DairaText.timestamp,
                      ),
                    ],
                  ),
                ),
                if (!isDone && !isOver && task != null) ...[
                  const SizedBox(width: 12),
                  // Mark complete CTA
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      _showCompleteSheet(context, ref);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: DairaTheme.accent,
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: completing
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2),
                            )
                          : const Text('Done',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              )),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showCompleteSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CompleteTaskSheet(challenge: challenge),
    );
  }
}

class _MiniStreak extends StatelessWidget {
  final int streak;
  const _MiniStreak({required this.streak});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('🔥', style: TextStyle(fontSize: 13)),
        const SizedBox(width: 3),
        Text('$streak',
            style: DairaText.streakCount.copyWith(fontSize: 14)),
      ],
    );
  }
}

class _EmptyChallenges extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('📋', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 20),
            Text('No active challenges.',
                style: DairaText.displayName.copyWith(fontSize: 20)),
            const SizedBox(height: 8),
            Text(
              'Create your first challenge or join one from Discover.',
              style: DairaText.caption,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
