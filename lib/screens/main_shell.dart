import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../theme.dart';
import '../providers/providers.dart';
import 'feed/feed_screen.dart';
import 'challenges/challenges_screen.dart';
import 'create/create_screen.dart';
import 'discover/discover_screen.dart';
import 'profile/profile_screen.dart';

// ─── Main Shell ───────────────────────────────────────────────────────────────
// Persistent bottom navigation. Each tab keeps its own navigator stack
// so that navigating inside a tab doesn't lose the nav bar.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _currentIndex = 0;

  // Each tab gets its own GlobalKey so its state is preserved when you switch tabs
  final List<GlobalKey<NavigatorState>> _navigatorKeys = List.generate(
    5, (_) => GlobalKey<NavigatorState>(),
  );

  final _screens = const [
    FeedScreen(),
    ChallengesScreen(),
    CreateScreen(),
    DiscoverScreen(),
    _ProfileTabScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = _navigatorKeys[_currentIndex].currentState;
        if (nav != null && nav.canPop()) {
          nav.pop();
        }
      },
      child: Scaffold(
        backgroundColor: DairaTheme.bg,
        body: IndexedStack(
          index: _currentIndex,
          children: _screens,
        ),
        bottomNavigationBar: _DairaBottomNav(
          currentIndex: _currentIndex,
          onTap: (i) => setState(() => _currentIndex = i),
        ),
      ),
    );
  }
}

// ─── Bottom nav ───────────────────────────────────────────────────────────────
// Custom bottom nav — the standard BottomNavigationBar can't do the
// centre Create button properly without a hack.
class _DairaBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  const _DairaBottomNav(
      {required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 72 + MediaQuery.of(context).padding.bottom,
      decoration: BoxDecoration(
        color: DairaTheme.surface,
        border: const Border(
            top: BorderSide(color: DairaTheme.border, width: 0.5)),
      ),
      child: SafeArea(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _NavItem(
              icon: Icons.home_outlined,
              activeIcon: Icons.home_rounded,
              label: 'Feed',
              selected: currentIndex == 0,
              onTap: () => onTap(0),
            ),
            _NavItem(
              icon: Icons.check_box_outlined,
              activeIcon: Icons.check_box_rounded,
              label: 'Challenges',
              selected: currentIndex == 1,
              onTap: () => onTap(1),
            ),
            // Centre create button — larger and orange
            _CreateNavButton(
              selected: currentIndex == 2,
              onTap: () => onTap(2),
            ),
            _NavItem(
              icon: Icons.explore_outlined,
              activeIcon: Icons.explore_rounded,
              label: 'Discover',
              selected: currentIndex == 3,
              onTap: () => onTap(3),
            ),
            _NavItem(
              icon: Icons.person_outline_rounded,
              activeIcon: Icons.person_rounded,
              label: 'Profile',
              selected: currentIndex == 4,
              onTap: () => onTap(4),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 56,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Icon(
                selected ? activeIcon : icon,
                key: ValueKey(selected),
                color: selected
                    ? DairaTheme.accent
                    : DairaTheme.textTertiary,
                size: 26,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CreateNavButton extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;
  const _CreateNavButton({required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: selected ? DairaTheme.accent : DairaTheme.accentMid,
          shape: BoxShape.circle,
          border: Border.all(
            color: DairaTheme.accent.withValues(alpha: selected ? 0 : 0.4),
            width: 1,
          ),
        ),
        child: Icon(
          Icons.add_rounded,
          color: selected ? Colors.white : DairaTheme.accent,
          size: 28,
        ),
      ),
    );
  }
}

// ─── Profile tab (shows current user's own profile) ──────────────────────────
class _ProfileTabScreen extends ConsumerWidget {
  const _ProfileTabScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentUid = ref.watch(currentUidProvider);
    if (currentUid.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(
            color: DairaTheme.accent, strokeWidth: 2),
      );
    }
    return ProfileScreen(uid: currentUid);
  }
}
