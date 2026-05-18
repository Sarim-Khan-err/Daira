import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../theme.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';
import 'complete_task_sheet.dart';

class ChallengeDetailScreen extends ConsumerWidget {
  final String challengeId;
  const ChallengeDetailScreen({super.key, required this.challengeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final challengesAsync = ref.watch(myChallengesProvider);

    // Show loader while data loads
    if (!challengesAsync.hasValue) {
      return const Scaffold(
        backgroundColor: DairaTheme.bg,
        body: Center(child: CircularProgressIndicator(
            color: DairaTheme.accent, strokeWidth: 2)),
      );
    }

    // Find challenge in user's list — null if not found
    ChallengeModel? found;
    for (final c in challengesAsync.asData!.value) {
      if (c.id == challengeId) { found = c; break; }
    }

    if (found == null) {
      return Scaffold(
        backgroundColor: DairaTheme.bg,
        appBar: AppBar(backgroundColor: DairaTheme.bg, elevation: 0,
            leading: const BackButton(color: DairaTheme.textPrimary)),
        body: const Center(child: Text('Challenge not found.',
            style: TextStyle(color: DairaTheme.textSecondary))),
      );
    }

    // Non-nullable from here — Dart flow analysis guaranteed
    final ChallengeModel challenge = found;

    return Scaffold(
      backgroundColor: DairaTheme.bg,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverAppBar(
            backgroundColor: DairaTheme.bg,
            elevation: 0,
            scrolledUnderElevation: 0,
            leading: const BackButton(color: DairaTheme.textPrimary),
            pinned: true,
            title: Text(
              challenge.name,
              style: Theme.of(context).appBarTheme.titleTextStyle
                  ?.copyWith(fontSize: 16),
            ),
          ),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Progress header
                  _ProgressHeader(challenge: challenge),
                  const SizedBox(height: 20),

                  // Complete today button (if not done)
                  if (!challenge.isCompletedToday && !challenge.isFinished)
                    _CompleteButton(challenge: challenge),

                  const SizedBox(height: 24),

                  // All tasks list
                  Text('All tasks',
                      style: DairaText.displayName.copyWith(fontSize: 16)),
                  const SizedBox(height: 12),
                  ...challenge.tasks.asMap().entries.map(
                    (e) => _TaskRow(
                      task: e.value,
                      isCompleted: e.key < challenge.daysCompleted,
                      isToday: e.key == challenge.currentDay - 1,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 80)),
        ],
      ),
    );
  }
}

class _ProgressHeader extends StatelessWidget {
  final ChallengeModel challenge;
  const _ProgressHeader({required this.challenge});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: DairaDecor.accentCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Big progress circle
              SizedBox(
                width: 72,
                height: 72,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: challenge.progress,
                      backgroundColor: DairaTheme.border,
                      color: DairaTheme.accent,
                      strokeWidth: 5,
                    ),
                    Text(
                      '${(challenge.progress * 100).round()}%',
                      style: DairaText.statNumber.copyWith(fontSize: 14),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${challenge.daysCompleted} / ${challenge.totalDays} days',
                    style: DairaText.statNumber.copyWith(fontSize: 20),
                  ),
                  const SizedBox(height: 4),
                  if (challenge.currentStreak > 0)
                    Text(
                      '🔥  ${challenge.currentStreak}-day streak',
                      style: DairaText.streakCount.copyWith(fontSize: 14),
                    ),
                ],
              ),
            ],
          ),
          // Linear bar
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: challenge.progress,
              minHeight: 5,
              backgroundColor: DairaTheme.border,
              color: DairaTheme.accent,
            ),
          ),
        ],
      ),
    );
  }
}

class _CompleteButton extends StatelessWidget {
  final ChallengeModel challenge;
  const _CompleteButton({required this.challenge});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: DairaTheme.accent,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14)),
          elevation: 0,
        ),
        onPressed: () => showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => CompleteTaskSheet(challenge: challenge),
        ),
        child: Text(
          'Complete Day ${challenge.currentDay}',
          style: const TextStyle(
              fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  final DailyTask task;
  final bool isCompleted;
  final bool isToday;
  const _TaskRow(
      {required this.task,
      required this.isCompleted,
      required this.isToday});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isToday
            ? DairaTheme.accentSoft
            : DairaTheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isToday
              ? DairaTheme.accent.withValues(alpha: 0.3)
              : DairaTheme.border,
          width: 0.5,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '${task.day}',
              style: DairaText.taskLabel.copyWith(
                  color: isCompleted
                      ? DairaTheme.successGreen
                      : isToday
                          ? DairaTheme.accent
                          : DairaTheme.textTertiary),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              task.title,
              style: DairaText.caption.copyWith(
                color: isCompleted
                    ? DairaTheme.textTertiary
                    : DairaTheme.textPrimary,
                decoration: isCompleted
                    ? TextDecoration.lineThrough
                    : null,
                fontWeight: isToday ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
          if (isCompleted)
            const Icon(Icons.check_rounded,
                color: DairaTheme.successGreen, size: 16),
          if (isToday && !isCompleted)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: DairaDecor.pill,
              child: Text('Today',
                  style: DairaText.taskLabel.copyWith(fontSize: 10)),
            ),
        ],
      ),
    );
  }
}
