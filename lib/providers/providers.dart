import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/models.dart';
import '../services/services.dart';

// ─── Service providers (singletons) ──────────────────────────────────────────
final authServiceProvider     = Provider((_) => AuthService());
final challengeServiceProvider= Provider((_) => ChallengeService());
final feedServiceProvider     = Provider((_) => FeedService());
final followServiceProvider   = Provider((_) => FollowService());
final profileServiceProvider  = Provider((_) => ProfileService());

// ─── Auth state ───────────────────────────────────────────────────────────────
final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authServiceProvider).authStateChanges;
});

// The current user's UID — throws if not logged in
final currentUidProvider = Provider<String>((ref) {
  final state = ref.watch(authStateProvider);
  return state.asData?.value?.uid ?? '';
});

// ─── Current user model ───────────────────────────────────────────────────────
final currentUserProvider = StreamProvider<UserModel?>((ref) {
  return ref.watch(authServiceProvider).watchCurrentUser();
});

// ─── Challenges ───────────────────────────────────────────────────────────────
final myChallengesProvider = StreamProvider<List<ChallengeModel>>((ref) {
  return ref.watch(challengeServiceProvider).watchMyChallenges();
});

// Filter challenges by category for Discover
final discoverCategoryProvider = StateProvider<String?>((ref) => null);

final communityTemplatesProvider = StreamProvider<List<ChallengeModel>>((ref) {
  final category = ref.watch(discoverCategoryProvider);
  return ref.watch(challengeServiceProvider).watchCommunityTemplates(category: category);
});

// ─── Following UIDs (drives the feed) ────────────────────────────────────────
// We fetch this once and cache it; it refreshes on follow/unfollow.
final followingUidsProvider = FutureProvider<List<String>>((ref) async {
  // Depend on auth so it refreshes on login/logout
  ref.watch(authStateProvider);
  return ref.read(followServiceProvider).getFollowingUids();
});

// ─── Social feed ─────────────────────────────────────────────────────────────
final feedProvider = StreamProvider<List<ActivityPost>>((ref) {
  final followingAsync = ref.watch(followingUidsProvider);
  return followingAsync.when(
    data: (uids) => ref.watch(feedServiceProvider).watchFeed(uids),
    loading: () => const Stream.empty(),
    error: (_, __) => const Stream.empty(),
  );
});

// ─── Profile viewers ─────────────────────────────────────────────────────────
// Pass a UID to view any user's profile
final userProfileProvider =
    StreamProvider.family<UserModel?, String>((ref, uid) {
  return ref.watch(profileServiceProvider).watchUser(uid);
});

final userActivityProvider =
    StreamProvider.family<List<ActivityPost>, String>((ref, uid) {
  return ref.watch(feedServiceProvider).watchUserActivity(uid);
});

// Is current user following target?
final isFollowingProvider =
    StreamProvider.family<bool, String>((ref, targetUid) {
  return ref.watch(followServiceProvider).watchIsFollowing(targetUid);
});

// ─── Search ───────────────────────────────────────────────────────────────────
final searchQueryProvider  = StateProvider<String>((ref) => '');
final searchResultsProvider= FutureProvider<List<UserModel>>((ref) {
  final q = ref.watch(searchQueryProvider);
  if (q.length < 2) return Future.value([]);
  return ref.read(followServiceProvider).searchUsers(q);
});

// ─── Comments ─────────────────────────────────────────────────────────────────
final commentsProvider =
    StreamProvider.family<List<Comment>, String>((ref, postId) {
  return ref.watch(feedServiceProvider).watchComments(postId);
});

// ─── Followers / Following lists ─────────────────────────────────────────────
final followersProvider =
    StreamProvider.family<List<UserModel>, String>((ref, uid) {
  return ref.watch(followServiceProvider).watchFollowers(uid);
});

final followingProvider =
    StreamProvider.family<List<UserModel>, String>((ref, uid) {
  return ref.watch(followServiceProvider).watchFollowing(uid);
});

// ─── Today's task completion state ───────────────────────────────────────────
// Tracks which challenge the user is currently completing (shows loading states)
final completingChallengeIdProvider = StateProvider<String?>((ref) => null);

// ─── Create challenge flow state ─────────────────────────────────────────────
class CreateChallengeState {
  final String name;
  final int totalDays;
  final List<DailyTask> tasks;
  final bool isPublic;
  final String? category;
  final bool isGenerating;
  final String? error;

  const CreateChallengeState({
    this.name = '',
    this.totalDays = 30,
    this.tasks = const [],
    this.isPublic = false,
    this.category,
    this.isGenerating = false,
    this.error,
  });

  CreateChallengeState copyWith({
    String? name,
    int? totalDays,
    List<DailyTask>? tasks,
    bool? isPublic,
    String? category,
    bool? isGenerating,
    String? error,
  }) => CreateChallengeState(
    name: name ?? this.name,
    totalDays: totalDays ?? this.totalDays,
    tasks: tasks ?? this.tasks,
    isPublic: isPublic ?? this.isPublic,
    category: category ?? this.category,
    isGenerating: isGenerating ?? this.isGenerating,
    error: error ?? this.error,
  );
}

class CreateChallengeNotifier extends Notifier<CreateChallengeState> {
  @override
  CreateChallengeState build() => const CreateChallengeState();

  void setName(String v)      => state = state.copyWith(name: v);
  void setDays(int v)         => state = state.copyWith(totalDays: v);
  void setTasks(List<DailyTask> t) => state = state.copyWith(tasks: t);
  void setPublic(bool v)      => state = state.copyWith(isPublic: v);
  void setCategory(String? v) => state = state.copyWith(category: v);
  void setGenerating(bool v)  => state = state.copyWith(isGenerating: v);
  void setError(String? v)    => state = state.copyWith(error: v);
  void reset()                => state = const CreateChallengeState();
}

final createChallengeProvider =
    NotifierProvider<CreateChallengeNotifier, CreateChallengeState>(
        CreateChallengeNotifier.new);
