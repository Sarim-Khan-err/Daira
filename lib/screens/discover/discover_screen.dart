import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../theme.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';
import '../challenges/challenge_detail_screen.dart';
import '../profile/profile_screen.dart';

const _categories = [
  'All', 'Fitness', 'Learning', 'Mental Health',
  'Creativity', 'Career', 'Lifestyle',
];

class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _searchController = TextEditingController();
  bool _searchActive = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _searchController.dispose();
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
            pinned: true,
            backgroundColor: DairaTheme.bg,
            elevation: 0,
            scrolledUnderElevation: 0,
            title: _searchActive
                ? _SearchField(
                    controller: _searchController,
                    onChanged: (v) => ref.read(searchQueryProvider.notifier).state = v,
                    onCancel: () {
                      setState(() => _searchActive = false);
                      _searchController.clear();
                      ref.read(searchQueryProvider.notifier).state = '';
                    },
                  )
                : Text('Discover',
                    style: Theme.of(context).appBarTheme.titleTextStyle),
            actions: _searchActive
                ? []
                : [
                    IconButton(
                      icon: const Icon(Icons.search_rounded,
                          color: DairaTheme.textPrimary, size: 26),
                      onPressed: () => setState(() => _searchActive = true),
                    ),
                    const SizedBox(width: 4),
                  ],
            bottom: _searchActive
                ? null
                : TabBar(
                    controller: _tabs,
                    indicatorColor: DairaTheme.accent,
                    indicatorSize: TabBarIndicatorSize.label,
                    indicatorWeight: 2,
                    labelColor: DairaTheme.accent,
                    unselectedLabelColor: DairaTheme.textSecondary,
                    labelStyle: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 14),
                    tabs: const [
                      Tab(text: 'Challenges'),
                      Tab(text: 'People'),
                    ],
                  ),
          ),
        ],
        body: _searchActive
            ? _SearchResults(query: _searchController.text)
            : TabBarView(
                controller: _tabs,
                children: const [
                  _ChallengesTab(),
                  _PeopleTab(),
                ],
              ),
      ),
    );
  }
}

// ─── Search field ─────────────────────────────────────────────────────────────
class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onCancel;

  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            autofocus: true,
            style: const TextStyle(color: DairaTheme.textPrimary, fontSize: 15),
            decoration: InputDecoration(
              hintText: 'Search people…',
              prefixIcon: const Icon(Icons.search_rounded,
                  color: DairaTheme.textTertiary, size: 20),
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              isDense: true,
            ),
            onChanged: onChanged,
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: onCancel,
          child: const Text('Cancel',
              style: TextStyle(
                  color: DairaTheme.accent,
                  fontWeight: FontWeight.w600,
                  fontSize: 14)),
        ),
      ],
    );
  }
}

// ─── Search results ───────────────────────────────────────────────────────────
class _SearchResults extends ConsumerWidget {
  final String query;
  const _SearchResults({required this.query});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resultsAsync = ref.watch(searchResultsProvider);

    return resultsAsync.when(
      data: (users) {
        if (users.isEmpty) {
          return Center(
            child: Text(
              query.length < 2 ? 'Type to search for people.' : 'No users found.',
              style: DairaText.caption,
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: users.length,
          separatorBuilder: (_, __) => const Divider(
              height: 1, thickness: 0.5, color: DairaTheme.borderFaint,
              indent: 70),
          itemBuilder: (_, i) => _UserRow(user: users[i]),
        );
      },
      loading: () => const Center(
          child: CircularProgressIndicator(
              color: DairaTheme.accent, strokeWidth: 2)),
      error: (_, __) => Center(
          child: Text('Search failed.', style: DairaText.caption)),
    );
  }
}

// ─── Challenges tab ───────────────────────────────────────────────────────────
class _ChallengesTab extends ConsumerStatefulWidget {
  const _ChallengesTab();

  @override
  ConsumerState<_ChallengesTab> createState() => _ChallengesTabState();
}

class _ChallengesTabState extends ConsumerState<_ChallengesTab> {
  int _selectedCat = 0; // index into _categories

  @override
  Widget build(BuildContext context) {
    final templatesAsync = ref.watch(communityTemplatesProvider);

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        // Category chips
        SliverToBoxAdapter(
          child: SizedBox(
            height: 44,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              itemCount: _categories.length,
              itemBuilder: (_, i) => _CategoryChip(
                label: _categories[i],
                selected: _selectedCat == i,
                onTap: () {
                  setState(() => _selectedCat = i);
                  ref.read(discoverCategoryProvider.notifier).state =
                      i == 0 ? null : _categories[i];
                },
              ),
            ),
          ),
        ),

        // Challenge cards
        templatesAsync.when(
          data: (templates) {
            if (templates.isEmpty) {
              return const SliverFillRemaining(
                child: Center(child: _EmptyDiscover()),
              );
            }
            return SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.85,
                ),
                delegate: SliverChildBuilderDelegate(
                  (_, i) => _TemplateTile(template: templates[i]),
                  childCount: templates.length,
                ),
              ),
            );
          },
          loading: () => const SliverFillRemaining(
            child: Center(child: CircularProgressIndicator(
                color: DairaTheme.accent, strokeWidth: 2)),
          ),
          error: (_, __) => const SliverFillRemaining(
            child: Center(child: Text('Could not load challenges.',
                style: TextStyle(color: DairaTheme.textSecondary))),
          ),
        ),
      ],
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? DairaTheme.accent : DairaTheme.surfaceAlt,
          borderRadius: BorderRadius.circular(100),
          border: Border.all(
            color: selected
                ? DairaTheme.accent
                : DairaTheme.border,
            width: 0.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : DairaTheme.textSecondary,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

// ─── Template tile (2-column grid) ───────────────────────────────────────────
class _TemplateTile extends ConsumerWidget {
  final ChallengeModel template;
  const _TemplateTile({required this.template});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChallengeDetailScreen(challengeId: template.id),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: DairaDecor.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Category + days pill
            Row(
              children: [
                if (template.category != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: DairaDecor.pill,
                    child: Text(template.category!,
                        style: DairaText.taskLabel.copyWith(fontSize: 10)),
                  ),
              ],
            ),

            const Spacer(),

            // Challenge name
            Text(
              template.name,
              style: DairaText.displayName.copyWith(fontSize: 15),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),

            const SizedBox(height: 10),

            // Meta row
            Row(
              children: [
                const Icon(Icons.calendar_today_outlined,
                    size: 12, color: DairaTheme.textTertiary),
                const SizedBox(width: 4),
                Text('${template.totalDays}d',
                    style: DairaText.timestamp),
                const Spacer(),
                const Icon(Icons.people_outline_rounded,
                    size: 12, color: DairaTheme.textTertiary),
                const SizedBox(width: 4),
                Text('${template.participantsCount}',
                    style: DairaText.timestamp),
              ],
            ),

            const SizedBox(height: 12),

            // Join button
            _JoinButton(template: template),
          ],
        ),
      ),
    );
  }
}

class _JoinButton extends ConsumerStatefulWidget {
  final ChallengeModel template;
  const _JoinButton({required this.template});

  @override
  ConsumerState<_JoinButton> createState() => _JoinButtonState();
}

class _JoinButtonState extends ConsumerState<_JoinButton> {
  bool _joining = false;

  Future<void> _join() async {
    setState(() => _joining = true);
    try {
      final user = ref.read(currentUserProvider).asData?.value;
      await ref
          .read(challengeServiceProvider)
          .joinChallenge(widget.template, user?.username);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("You joined '${widget.template.name}'!"),
          backgroundColor: DairaTheme.successGreen,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not join. Please try again.'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 36,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: DairaTheme.accent,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10)),
          elevation: 0,
          padding: EdgeInsets.zero,
        ),
        onPressed: _joining ? null : _join,
        child: _joining
            ? const SizedBox(
                width: 16, height: 16,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2))
            : const Text('Join',
                style: TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 14)),
      ),
    );
  }
}

// ─── People tab ───────────────────────────────────────────────────────────────
class _PeopleTab extends ConsumerWidget {
  const _PeopleTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Show suggested users — people the current user doesn't follow yet
    // For MVP: just show recently created accounts (simple, no ML needed)
    return FutureBuilder<List<UserModel>>(
      future: ref.read(followServiceProvider).searchUsers(''),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(
              color: DairaTheme.accent, strokeWidth: 2));
        }
        final users = snapshot.data!;
        if (users.isEmpty) {
          return const Center(child: _EmptyPeople());
        }
        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: users.length,
          separatorBuilder: (_, __) => const Divider(
              height: 1, thickness: 0.5, color: DairaTheme.borderFaint,
              indent: 70),
          itemBuilder: (_, i) => _UserRow(user: users[i]),
        );
      },
    );
  }
}

// ─── User row ────────────────────────────────────────────────────────────────
class _UserRow extends ConsumerWidget {
  final UserModel user;
  const _UserRow({required this.user});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFollowingAsync = ref.watch(isFollowingProvider(user.uid));
    final currentUid = ref.watch(currentUidProvider);
    final isSelf = user.uid == currentUid;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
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
          Text('@${user.username}', style: DairaText.username.copyWith(fontSize: 12)),
          const SizedBox(height: 2),
          Text(
            '${user.totalChallenges} challenges · ${user.followersCount} followers',
            style: DairaText.timestamp,
          ),
        ],
      ),
      trailing: isSelf
          ? null
          : isFollowingAsync.when(
              data: (following) => _FollowButton(
                uid: user.uid,
                isFollowing: following,
              ),
              loading: () => const SizedBox(
                  width: 20, height: 20,
                  child: CircularProgressIndicator(
                      color: DairaTheme.accent, strokeWidth: 2)),
              error: (_, __) => const SizedBox.shrink(),
            ),
    );
  }
}

class _FollowButton extends ConsumerStatefulWidget {
  final String uid;
  final bool isFollowing;
  const _FollowButton({required this.uid, required this.isFollowing});

  @override
  ConsumerState<_FollowButton> createState() => _FollowButtonState();
}

class _FollowButtonState extends ConsumerState<_FollowButton> {
  bool _loading = false;

  Future<void> _toggle() async {
    setState(() => _loading = true);
    try {
      if (widget.isFollowing) {
        await ref.read(followServiceProvider).unfollow(widget.uid);
      } else {
        await ref.read(followServiceProvider).follow(widget.uid);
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
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                width: 14, height: 14,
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

// ─── Empty states ─────────────────────────────────────────────────────────────
class _EmptyDiscover extends StatelessWidget {
  const _EmptyDiscover();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('🔍', style: TextStyle(fontSize: 40)),
          const SizedBox(height: 16),
          Text('No challenges yet.',
              style: DairaText.displayName.copyWith(fontSize: 18)),
          const SizedBox(height: 8),
          Text('Be the first — create a public challenge!',
              style: DairaText.caption, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _EmptyPeople extends StatelessWidget {
  const _EmptyPeople();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('👥', style: TextStyle(fontSize: 40)),
          const SizedBox(height: 16),
          Text('No people yet.', style: DairaText.displayName.copyWith(fontSize: 18)),
          const SizedBox(height: 8),
          Text('Invite friends to join DAIRA and follow them here.',
              style: DairaText.caption, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
