import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../theme.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/moderation_service.dart';

class CompleteTaskSheet extends ConsumerStatefulWidget {
  final ChallengeModel challenge;
  const CompleteTaskSheet({super.key, required this.challenge});

  @override
  ConsumerState<CompleteTaskSheet> createState() => _CompleteTaskSheetState();
}

class _CompleteTaskSheetState extends ConsumerState<CompleteTaskSheet> {
  final _noteController = TextEditingController();
  bool _completing = false;
  bool _done = false;  // shows celebration state
  int _newStreak = 0;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _complete() async {
    if (_completing) return;

    final note = _noteController.text.trim().isEmpty
        ? null : _noteController.text.trim();

    // Quick moderation check on note
    if (note != null) {
      final blocked = ContentModerationService.quickCheck(note);
      if (blocked == '__support__') {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: DairaTheme.surface,
            title: const Text('Are you okay?',
                style: TextStyle(color: DairaTheme.textPrimary)),
            content: const Text(
              'It sounds like you\'re going through something difficult.\n\n'
              'Please reach out to someone you trust.\n\n'
              '📞 Umang (Pakistan): 0317-4288665\n'
              '📞 Rozan: 051-2890505',
              style: TextStyle(color: DairaTheme.textSecondary, height: 1.5),
            ),
            actions: [TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK',
                  style: TextStyle(color: DairaTheme.accent)),
            )],
          ),
        );
        return;
      }
      if (blocked != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(blocked),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ));
        return;
      }
    }

    HapticFeedback.heavyImpact();
    setState(() => _completing = true);

    ref.read(completingChallengeIdProvider.notifier).state = widget.challenge.id;

    try {
      final newStreak = await ref.read(challengeServiceProvider).completeToday(
        widget.challenge,
        note: note,
      );

      if (mounted) {
        setState(() {
          _done = true;
          _newStreak = newStreak;
          _completing = false;
        });

        // Auto-close after celebration
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _completing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Something went wrong. Please try again.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      ref.read(completingChallengeIdProvider.notifier).state = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.challenge.todayTask;
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: const BoxDecoration(
        color: DairaTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(24, 20, 24, 32 + keyboardHeight),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 400),
        child: _done ? _CelebrationView(streak: _newStreak) : _TaskView(
          challenge: widget.challenge,
          task: task,
          noteController: _noteController,
          completing: _completing,
          onComplete: _complete,
        ),
      ),
    );
  }
}

class _TaskView extends StatelessWidget {
  final ChallengeModel challenge;
  final DailyTask? task;
  final TextEditingController noteController;
  final bool completing;
  final VoidCallback onComplete;

  const _TaskView({
    required this.challenge,
    required this.task,
    required this.noteController,
    required this.completing,
    required this.onComplete,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('task'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Handle
        Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: DairaTheme.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),

        const SizedBox(height: 20),

        // Challenge + day
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: DairaDecor.pill,
          child: Text(
            '${challenge.name} · Day ${challenge.currentDay}',
            style: DairaText.taskLabel.copyWith(fontSize: 12),
          ),
        ),

        const SizedBox(height: 14),

        // Task title
        Text(
          task?.title ?? 'Complete today\'s task',
          style: DairaText.challengeTitle.copyWith(fontSize: 20),
        ),

        if (task?.description != null && task!.description!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(task!.description!, style: DairaText.caption),
        ],

        const SizedBox(height: 24),

        // Optional reflection
        Text('Add a reflection (optional)',
            style: DairaText.username.copyWith(fontSize: 13)),
        const SizedBox(height: 8),
        TextField(
          controller: noteController,
          maxLines: 3,
          style: const TextStyle(
              color: DairaTheme.textPrimary, fontSize: 15, height: 1.5),
          decoration: const InputDecoration(
            hintText: 'How did it go? What did you learn?',
          ),
        ),

        const SizedBox(height: 24),

        // Mark complete button
        SizedBox(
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
            onPressed: completing ? null : onComplete,
            child: completing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2),
                  )
                : const Text(
                    'Mark as complete',
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        letterSpacing: -0.2),
                  ),
          ),
        ),
      ],
    );
  }
}

class _CelebrationView extends StatelessWidget {
  final int streak;
  const _CelebrationView({required this.streak});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('celebration'),
      width: double.infinity,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 20),
          const Text('✅', style: TextStyle(fontSize: 56)),
          const SizedBox(height: 16),
          Text('Day complete!',
              style: DairaText.challengeTitle.copyWith(fontSize: 24),
              textAlign: TextAlign.center),
          const SizedBox(height: 8),
          if (streak > 1) ...[
            Text(
              '🔥  $streak-day streak',
              style: DairaText.streakCount.copyWith(fontSize: 18),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
          ],
          Text(
            'Your progress has been posted to your feed.',
            style: DairaText.caption,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}
