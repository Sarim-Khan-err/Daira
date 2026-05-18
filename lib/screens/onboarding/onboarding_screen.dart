import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../theme.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ─── Onboarding gate helpers ──────────────────────────────────────────────────
Future<bool> hasCompletedOnboarding() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getBool('onboarding_done') ?? false;
}

Future<void> markOnboardingDone() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool('onboarding_done', true);
}

// ─── Interest option model ─────────────────────────────────────────────────
// Using a class instead of Dart record tuples for broader Flutter compatibility
class _Interest {
  final String tag;
  final String emoji;
  const _Interest(this.tag, this.emoji);
}

const _interestOptions = [
  _Interest('Fitness',       '💪'),
  _Interest('Learning',      '📚'),
  _Interest('Mental Health', '🧘'),
  _Interest('Creativity',    '🎨'),
  _Interest('Career',        '💼'),
  _Interest('Lifestyle',     '🌿'),
  _Interest('Finance',       '💰'),
  _Interest('Nutrition',     '🥗'),
  _Interest('Mindfulness',   '🕊️'),
  _Interest('Language',      '🌍'),
  _Interest('Reading',       '📖'),
  _Interest('Writing',       '✍️'),
];

// ─── Onboarding Shell ─────────────────────────────────────────────────────────
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pageController = PageController();
  int _currentPage = 0;
  List<String> _selectedInterests = [];
  bool _finishing = false;

  void _next() {
    if (_currentPage < 2) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
      setState(() => _currentPage++);
    }
  }

  Future<void> _finish() async {
    setState(() => _finishing = true);
    try {
      final uid = ref.read(currentUidProvider);
      if (_selectedInterests.isNotEmpty) {
        await ref.read(profileServiceProvider).updateProfile(
          uid: uid,
          interestTags: _selectedInterests,
        );
      }
      await markOnboardingDone();
      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/home');
      }
    } finally {
      if (mounted) setState(() => _finishing = false);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DairaTheme.bg,
      body: SafeArea(
        child: Column(
          children: [
            // Progress dots
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              child: Row(
                children: List.generate(
                  3,
                  (i) => _ProgressDot(
                    active: i == _currentPage,
                    done: i < _currentPage,
                  ),
                ),
              ),
            ),

            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _WelcomePage(onNext: _next),
                  _InterestsPage(
                    selected: _selectedInterests,
                    onChanged: (tags) =>
                        setState(() => _selectedInterests = tags),
                    onNext: _next,
                  ),
                  _SuggestedPeoplePage(
                    onFinish: _finish,
                    finishing: _finishing,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Progress dot ─────────────────────────────────────────────────────────────
class _ProgressDot extends StatelessWidget {
  final bool active;
  final bool done;
  const _ProgressDot({required this.active, required this.done});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      margin: const EdgeInsets.only(right: 6),
      width: active ? 24 : 8,
      height: 8,
      decoration: BoxDecoration(
        color: (active || done) ? DairaTheme.accent : DairaTheme.border,
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }
}

// ─── Step 0: Welcome ──────────────────────────────────────────────────────────
class _WelcomePage extends ConsumerWidget {
  final VoidCallback onNext;
  const _WelcomePage({required this.onNext});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserProvider);
    final name = userAsync.asData?.value?.displayName ?? '';

    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Spacer(flex: 2),
          const Text('👋', style: TextStyle(fontSize: 56)),
          const SizedBox(height: 24),
          Text(
            name.isNotEmpty ? 'Hey $name,' : 'Welcome to DAIRA',
            style: DairaText.challengeTitle.copyWith(fontSize: 28),
          ),
          const SizedBox(height: 12),
          Text(
            'DAIRA makes self-improvement social.\n\nYou join or create challenges, complete daily tasks, and your friends can see your progress — which makes it 10x harder to quit.',
            style: DairaText.caption.copyWith(fontSize: 16, height: 1.6),
          ),
          const SizedBox(height: 32),
          _ValueRow(
            emoji: '✅',
            title: 'Daily tasks',
            subtitle: 'Every challenge is broken into one task per day.',
          ),
          const SizedBox(height: 16),
          _ValueRow(
            emoji: '🔥',
            title: 'Streaks',
            subtitle: 'Keep your streak alive. Your followers can see it.',
          ),
          const SizedBox(height: 16),
          _ValueRow(
            emoji: '👥',
            title: 'Community',
            subtitle: 'Follow people, see their progress, cheer them on.',
          ),
          const Spacer(flex: 3),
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
              onPressed: onNext,
              child: const Text(
                "Let's set up your feed",
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _ValueRow extends StatelessWidget {
  final String emoji;
  final String title;
  final String subtitle;
  const _ValueRow({required this.emoji, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(emoji, style: const TextStyle(fontSize: 22)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: DairaText.displayName.copyWith(fontSize: 15)),
              const SizedBox(height: 2),
              Text(subtitle, style: DairaText.caption.copyWith(fontSize: 13)),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── Step 1: Interests ────────────────────────────────────────────────────────
class _InterestsPage extends StatelessWidget {
  final List<String> selected;
  final ValueChanged<List<String>> onChanged;
  final VoidCallback onNext;
  const _InterestsPage({
    required this.selected,
    required this.onChanged,
    required this.onNext,
  });

  void _toggle(String tag) {
    final updated = List<String>.from(selected);
    if (updated.contains(tag)) {
      updated.remove(tag);
    } else {
      updated.add(tag);
    }
    onChanged(updated);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('What are you working on?',
              style: DairaText.challengeTitle.copyWith(fontSize: 24)),
          const SizedBox(height: 8),
          Text(
            'Pick at least one. This shapes your Discover feed.',
            style: DairaText.caption.copyWith(fontSize: 14),
          ),
          const SizedBox(height: 28),

          // Interest grid — using _Interest class, no record tuples
          Expanded(
            child: GridView.builder(
              physics: const BouncingScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.1,
              ),
              itemCount: _interestOptions.length,
              itemBuilder: (context, index) {
                final item = _interestOptions[index];
                final isSelected = selected.contains(item.tag);
                return GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _toggle(item.tag);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? DairaTheme.accentSoft
                          : DairaTheme.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected
                            ? DairaTheme.accent.withValues(alpha: 0.5)
                            : DairaTheme.border,
                        width: isSelected ? 1.5 : 0.5,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(item.emoji,
                            style: const TextStyle(fontSize: 26)),
                        const SizedBox(height: 6),
                        Text(
                          item.tag,
                          style: TextStyle(
                            color: isSelected
                                ? DairaTheme.accent
                                : DairaTheme.textSecondary,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w400,
                            fontSize: 11,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 20),

          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    selected.isEmpty ? DairaTheme.surfaceAlt : DairaTheme.accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
              onPressed: onNext,
              child: Text(
                selected.isEmpty ? 'Skip for now' : 'Continue',
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Step 2: Suggested people ─────────────────────────────────────────────────
class _SuggestedPeoplePage extends ConsumerStatefulWidget {
  final VoidCallback onFinish;
  final bool finishing;
  const _SuggestedPeoplePage({required this.onFinish, required this.finishing});

  @override
  ConsumerState<_SuggestedPeoplePage> createState() =>
      _SuggestedPeoplePageState();
}

class _SuggestedPeoplePageState extends ConsumerState<_SuggestedPeoplePage> {
  List<UserModel> _suggestions = [];
  Set<String> _followedUids = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadSuggestions();
  }

  Future<void> _loadSuggestions() async {
    try {
      final users = await ref.read(followServiceProvider).searchUsers('');
      final currentUid = ref.read(currentUidProvider);
      if (mounted) {
        setState(() {
          _suggestions =
              users.where((u) => u.uid != currentUid).take(8).toList();
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleFollow(UserModel user) async {
    HapticFeedback.selectionClick();
    final already = _followedUids.contains(user.uid);
    setState(() {
      if (already) {
        _followedUids.remove(user.uid);
      } else {
        _followedUids.add(user.uid);
      }
    });
    try {
      if (already) {
        await ref.read(followServiceProvider).unfollow(user.uid);
      } else {
        await ref.read(followServiceProvider).follow(user.uid);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          if (already) {
            _followedUids.add(user.uid);
          } else {
            _followedUids.remove(user.uid);
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Follow a few people',
              style: DairaText.challengeTitle.copyWith(fontSize: 24)),
          const SizedBox(height: 8),
          Text(
            'Their challenge completions will appear in your feed. The more you follow, the more alive your feed feels.',
            style: DairaText.caption.copyWith(fontSize: 14, height: 1.5),
          ),
          const SizedBox(height: 24),

          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(
                        color: DairaTheme.accent, strokeWidth: 2))
                : _suggestions.isEmpty
                    ? _NoSuggestions()
                    : ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        itemCount: _suggestions.length,
                        separatorBuilder: (_, __) => const Divider(
                            height: 1,
                            thickness: 0.5,
                            color: DairaTheme.borderFaint),
                        itemBuilder: (_, i) {
                          final user = _suggestions[i];
                          final following = _followedUids.contains(user.uid);
                          return ListTile(
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 6),
                            leading: UserAvatar(
                              avatarUrl: user.avatarUrl,
                              username: user.username,
                              size: 46,
                            ),
                            title: Text(user.displayName,
                                style: DairaText.displayName),
                            subtitle: Text('@${user.username}',
                                style: DairaText.username
                                    .copyWith(fontSize: 12)),
                            trailing: GestureDetector(
                              onTap: () => _toggleFollow(user),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 8),
                                decoration: BoxDecoration(
                                  color: following
                                      ? DairaTheme.surfaceAlt
                                      : DairaTheme.accent,
                                  borderRadius: BorderRadius.circular(100),
                                  border: following
                                      ? Border.all(
                                          color: DairaTheme.border,
                                          width: 0.5)
                                      : null,
                                ),
                                child: Text(
                                  following ? 'Following' : 'Follow',
                                  style: TextStyle(
                                    color: following
                                        ? DairaTheme.textSecondary
                                        : Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),

          const SizedBox(height: 16),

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
              onPressed: widget.finishing ? null : widget.onFinish,
              child: widget.finishing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2))
                  : Text(
                      _followedUids.isEmpty
                          ? 'Skip and go to feed'
                          : 'Go to my feed',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 16),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoSuggestions extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('🌱', style: TextStyle(fontSize: 40)),
            const SizedBox(height: 16),
            Text('No users yet.',
                style: DairaText.displayName.copyWith(fontSize: 18)),
            const SizedBox(height: 8),
            Text(
              'You might be an early user. Invite friends and they will show up here.',
              style: DairaText.caption,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
