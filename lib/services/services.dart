import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/models.dart';
import 'moderation_service.dart';

// ─── Firestore collection names ───────────────────────────────────────────────
// Centralised so typos in collection names are caught at compile time.
class _Col {
  static const users      = 'users';
  static const challenges = 'challenges';
  static const activity   = 'activity';
  static const follows    = 'follows';
  static const likes      = 'likes';
  static const comments   = 'comments';
  static const leaderboard= 'leaderboard';
}

// ─── AuthService ──────────────────────────────────────────────────────────────
class AuthService {
  final _auth = FirebaseAuth.instance;
  final _db   = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;
  String? get uid => _auth.currentUser?.uid;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  Future<UserCredential> signIn(String email, String password) =>
      _auth.signInWithEmailAndPassword(email: email, password: password);

  Future<UserCredential> register(String email, String password) =>
      _auth.createUserWithEmailAndPassword(email: email, password: password);

  Future<void> signOut() => _auth.signOut();

  // Creates the user document in Firestore after registration
  Future<void> createUserDoc(String uid, String username) {
    final user = UserModel(
      uid: uid,
      username: username,
      displayName: username,
      avatarUrl: ProfileService.diceBearUrl(username), // free, no storage
      createdAt: DateTime.now(),
    );
    return _db.collection(_Col.users).doc(uid).set(user.toMap());
  }

  Future<bool> isUsernameTaken(String username) async {
    final q = await _db.collection(_Col.users)
        .where('username', isEqualTo: username)
        .limit(1)
        .get();
    return q.docs.isNotEmpty;
  }

  Stream<UserModel?> watchCurrentUser() {
    final id = uid;
    if (id == null) return const Stream.empty();
    return _db.collection(_Col.users).doc(id).snapshots().map(
        (s) => s.exists ? UserModel.fromFirestore(s) : null);
  }
}

// ─── ChallengeService ─────────────────────────────────────────────────────────
class ChallengeService {
  final _db  = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String? get _uid => _auth.currentUser?.uid;

  // ── Read ──────────────────────────────────────────────────────────────────

  /// Active (non-template) challenges for the current user
  Stream<List<ChallengeModel>> watchMyChallenges() {
    final uid = _uid;
    if (uid == null) return const Stream.empty();
    return _db.collection(_Col.challenges)
        .where('participantId', isEqualTo: uid)
        .where('isTemplate', isEqualTo: false)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) => s.docs.map(ChallengeModel.fromFirestore).toList());
  }

  /// Template (community) challenges for the Discover feed
  Stream<List<ChallengeModel>> watchCommunityTemplates({String? category}) {
    var query = _db.collection(_Col.challenges)
        .where('isTemplate', isEqualTo: true);
    if (category != null) query = query.where('category', isEqualTo: category);
    return query
        .orderBy('participantsCount', descending: true)
        .limit(40)
        .snapshots()
        .map((s) => s.docs.map(ChallengeModel.fromFirestore).toList());
  }

  Future<ChallengeModel?> getChallenge(String id) async {
    final doc = await _db.collection(_Col.challenges).doc(id).get();
    return doc.exists ? ChallengeModel.fromFirestore(doc) : null;
  }

  // ── Write ─────────────────────────────────────────────────────────────────

  /// Creates a personal challenge (and optionally a community template)
  Future<String> createChallenge({
    required String name,
    required int totalDays,
    required List<DailyTask> tasks,
    required bool isPublic,
    String? category,
    String? creatorUsername,
  }) async {
    final uid = _uid!;
    final batch = _db.batch();

    // Personal copy
    final personalRef = _db.collection(_Col.challenges).doc();
    batch.set(personalRef, {
      'name': name,
      'participantId': uid,
      'creatorUid': uid,
      'createdBy': creatorUsername ?? '',
      'isTemplate': false,
      'type': isPublic ? 'community' : 'personal',
      'totalDays': totalDays,
      'progress': 0.0,
      'daysCompleted': 0,
      'currentStreak': 0,
      'tasks': tasks.map((t) => t.toMap()).toList(),
      'createdAt': FieldValue.serverTimestamp(),
      'startDate': FieldValue.serverTimestamp(),
      'lastCompletedAt': null,
      'participantIds': [uid],
      if (category != null) 'category': category,
    });

    // Community template
    if (isPublic) {
      final templateRef = _db.collection(_Col.challenges).doc();
      batch.set(templateRef, {
        'name': name,
        'creatorUid': uid,
        'createdBy': creatorUsername ?? '',
        'isTemplate': true,
        'type': 'community',
        'totalDays': totalDays,
        'tasks': tasks.map((t) => t.toMap()).toList(),
        'createdAt': FieldValue.serverTimestamp(),
        'likesCount': 0,
        'participantsCount': 1,
        if (category != null) 'category': category,
      });
    }

    await batch.commit();
    return personalRef.id;
  }

  /// Joins an existing community challenge template
  Future<void> joinChallenge(ChallengeModel template, String? username) async {
    final uid = _uid!;
    final batch = _db.batch();

    // Personal copy
    final personalRef = _db.collection(_Col.challenges).doc();
    batch.set(personalRef, {
      'name': template.name,
      'participantId': uid,
      'creatorUid': template.creatorUid,
      'createdBy': template.createdBy,
      'isTemplate': false,
      'type': 'community',
      'totalDays': template.totalDays,
      'progress': 0.0,
      'daysCompleted': 0,
      'currentStreak': 0,
      'tasks': template.tasks.map((t) => t.toMap()).toList(),
      'createdAt': FieldValue.serverTimestamp(),
      'startDate': FieldValue.serverTimestamp(),
      'lastCompletedAt': null,
      'participantIds': [uid],
      if (template.category != null) 'category': template.category,
    });

    // Increment participant count on template
    batch.update(
      _db.collection(_Col.challenges).doc(template.id),
      {'participantsCount': FieldValue.increment(1)},
    );

    await batch.commit();
  }

  /// Mark today's task as complete. Returns the new streak count.
  Future<int> completeToday(ChallengeModel challenge, {String? note}) async {
    final uid = _uid!;
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    final last = challenge.lastCompletedAt;

    // Streak logic:
    // - Same day → already done (caller should check isCompletedToday first)
    // - Yesterday → streak continues
    // - Anything else → streak resets to 1
    int newStreak;
    if (last != null &&
        last.year == yesterday.year &&
        last.month == yesterday.month &&
        last.day == yesterday.day) {
      newStreak = challenge.currentStreak + 1;
    } else {
      newStreak = 1;
    }

    final newDays     = challenge.daysCompleted + 1;
    final newProgress = newDays / challenge.totalDays;

    final batch = _db.batch();

    // Update challenge
    batch.update(_db.collection(_Col.challenges).doc(challenge.id), {
      'daysCompleted': newDays,
      'progress': newProgress,
      'currentStreak': newStreak,
      'lastCompletedAt': FieldValue.serverTimestamp(),
    });

    // Write to activity feed — this powers the social feed
    final actRef = _db.collection(_Col.activity).doc();
    final userDoc = await _db.collection(_Col.users).doc(uid).get();
    final userData = userDoc.data() as Map<String, dynamic>?;

    batch.set(actRef, {
      'authorUid': uid,
      'authorUsername': userData?['username'] ?? '',
      'authorAvatarUrl': userData?['avatarUrl'],
      'challengeId': challenge.id,
      'challengeName': challenge.name,
      'day': challenge.currentDay,
      'streak': newStreak,
      'totalDays': challenge.totalDays,
      'note': note,
      'likesCount': 0,
      'commentsCount': 0,
      'reportCount': 0,
      'flagged': false,
      'hidden': false,
      'createdAt': FieldValue.serverTimestamp(),
    });

    // Async AI review of note (non-blocking)
    if (note != null && note.isNotEmpty) {
      ContentModerationService().reviewPostAsync(actRef.id, note);
    }

    // Update user's totalStreakDays
    batch.update(_db.collection(_Col.users).doc(uid), {
      'totalStreakDays': FieldValue.increment(1),
      if (newStreak > (userData?['longestStreak'] ?? 0))
        'longestStreak': newStreak,
    });

    await batch.commit();
    return newStreak;
  }

  Future<void> deleteChallenge(String challengeId) =>
      _db.collection(_Col.challenges).doc(challengeId).delete();
}

// ─── FeedService ──────────────────────────────────────────────────────────────
class FeedService {
  final _db   = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String? get _uid => _auth.currentUser?.uid;

  /// Feed = activity from people the current user follows + themselves
  /// Firestore doesn't support OR-queries across dynamic user lists well,
  /// so we pull IDs from the follows collection and query by them.
  Stream<List<ActivityPost>> watchFeed(List<String> followingUids) {
    final uid = _uid;
    if (uid == null) return const Stream.empty();

    // Include self so users see their own posts too
    final ids = [...followingUids, uid];

    // Firestore whereIn supports max 30 items — enough for MVP
    // For scale: fan-out feed or an aggregation function would be used.
    final clampedIds = ids.take(30).toList();

    return _db.collection(_Col.activity)
        .where('authorUid', whereIn: clampedIds)
        .where('hidden', isEqualTo: false)
        .orderBy('createdAt', descending: true)
        .limit(60)
        .snapshots()
        .asyncMap((s) async {
          // Check which posts the current user has liked
          final postIds = s.docs.map((d) => d.id).toList();
          Set<String> likedIds = {};
          if (postIds.isNotEmpty) {
            final likeSnaps = await _db.collection(_Col.likes)
                .where('userId', isEqualTo: uid)
                .where('postId', whereIn: postIds.take(10).toList())
                .get();
            likedIds = likeSnaps.docs.map((d) => d['postId'] as String).toSet();
          }
          return s.docs.map((d) => ActivityPost.fromFirestore(
              d, likedByCurrentUser: likedIds.contains(d.id))).toList();
        });
  }

  /// Toggle like on a post
  Future<void> toggleLike(ActivityPost post) async {
    final uid = _uid;
    if (uid == null) return;
    final likeId = '${uid}_${post.id}';
    final likeRef = _db.collection(_Col.likes).doc(likeId);
    final postRef = _db.collection(_Col.activity).doc(post.id);

    if (post.likedByCurrentUser) {
      await likeRef.delete();
      await postRef.update({'likesCount': FieldValue.increment(-1)});
    } else {
      await likeRef.set({'userId': uid, 'postId': post.id, 'ts': FieldValue.serverTimestamp()});
      await postRef.update({'likesCount': FieldValue.increment(1)});
    }
  }

  /// Add a comment to a post — with moderation check
  Future<String?> addComment(String postId, String text, UserModel author) async {
    // Layer 1: instant keyword check
    final blocked = ContentModerationService.quickCheck(text);
    if (blocked == '__support__') {
      return '__support__'; // caller shows mental health resource
    }
    if (blocked != null) return blocked; // caller shows error

    final batch = _db.batch();
    final commentRef = _db.collection(_Col.activity).doc(postId)
        .collection(_Col.comments).doc();
    batch.set(commentRef, {
      'authorUid': author.uid,
      'authorUsername': author.username,
      'authorAvatarUrl': author.avatarUrl,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
      'flagged': false,
    });
    batch.update(_db.collection(_Col.activity).doc(postId),
        {'commentsCount': FieldValue.increment(1)});
    await batch.commit();

    // Layer 2: async AI review (non-blocking)
    ContentModerationService()
        .reviewCommentAsync(postId, commentRef.id, text);

    return null; // null = success
  }

  Stream<List<Comment>> watchComments(String postId) =>
      _db.collection(_Col.activity).doc(postId)
          .collection(_Col.comments)
          .orderBy('createdAt')
          .snapshots()
          .map((s) => s.docs.map(Comment.fromFirestore).toList());

  Stream<List<ActivityPost>> watchUserActivity(String uid) =>
      _db.collection(_Col.activity)
          .where('authorUid', isEqualTo: uid)
          .orderBy('createdAt', descending: true)
          .limit(30)
          .snapshots()
          .map((s) => s.docs.map((d) => ActivityPost.fromFirestore(d)).toList());
}

// ─── FollowService ────────────────────────────────────────────────────────────
class FollowService {
  final _db   = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  String? get _uid => _auth.currentUser?.uid;

  /// Follow a user
  Future<void> follow(String targetUid) async {
    final uid = _uid;
    if (uid == null || uid == targetUid) return;
    final batch = _db.batch();

    // /follows/{followerUid}_{targetUid}
    final followRef = _db.collection(_Col.follows).doc('${uid}_$targetUid');
    batch.set(followRef, {
      'followerId': uid,
      'followingId': targetUid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(_db.collection(_Col.users).doc(uid),
        {'followingCount': FieldValue.increment(1)});
    batch.update(_db.collection(_Col.users).doc(targetUid),
        {'followersCount': FieldValue.increment(1)});
    await batch.commit();
  }

  /// Unfollow a user
  Future<void> unfollow(String targetUid) async {
    final uid = _uid;
    if (uid == null) return;
    final batch = _db.batch();
    batch.delete(_db.collection(_Col.follows).doc('${uid}_$targetUid'));
    batch.update(_db.collection(_Col.users).doc(uid),
        {'followingCount': FieldValue.increment(-1)});
    batch.update(_db.collection(_Col.users).doc(targetUid),
        {'followersCount': FieldValue.increment(-1)});
    await batch.commit();
  }

  /// Check if current user follows [targetUid]
  Stream<bool> watchIsFollowing(String targetUid) {
    final uid = _uid;
    if (uid == null) return Stream.value(false);
    return _db.collection(_Col.follows)
        .doc('${uid}_$targetUid')
        .snapshots()
        .map((s) => s.exists);
  }

  /// Get the list of UIDs the current user follows
  Future<List<String>> getFollowingUids() async {
    final uid = _uid;
    if (uid == null) return [];
    final q = await _db.collection(_Col.follows)
        .where('followerId', isEqualTo: uid)
        .get();
    return q.docs.map((d) => d['followingId'] as String).toList();
  }

  /// Search users by username prefix
  Future<List<UserModel>> searchUsers(String query) async {
    if (query.isEmpty) return [];
    final q = await _db.collection(_Col.users)
        .where('username', isGreaterThanOrEqualTo: query.toLowerCase())
        .where('username', isLessThanOrEqualTo: '${query.toLowerCase()}\uf8ff')
        .limit(20)
        .get();
    return q.docs.map(UserModel.fromFirestore).toList();
  }

  Stream<List<UserModel>> watchFollowers(String uid) =>
      _db.collection(_Col.follows)
          .where('followingId', isEqualTo: uid)
          .snapshots()
          .asyncMap((s) async {
            final ids = s.docs.map((d) => d['followerId'] as String).toList();
            if (ids.isEmpty) return <UserModel>[];
            final users = await _db.collection(_Col.users)
                .where(FieldPath.documentId, whereIn: ids.take(30).toList())
                .get();
            return users.docs.map(UserModel.fromFirestore).toList();
          });

  Stream<List<UserModel>> watchFollowing(String uid) =>
      _db.collection(_Col.follows)
          .where('followerId', isEqualTo: uid)
          .snapshots()
          .asyncMap((s) async {
            final ids = s.docs.map((d) => d['followingId'] as String).toList();
            if (ids.isEmpty) return <UserModel>[];
            final users = await _db.collection(_Col.users)
                .where(FieldPath.documentId, whereIn: ids.take(30).toList())
                .get();
            return users.docs.map(UserModel.fromFirestore).toList();
          });
}

// ─── ProfileService ───────────────────────────────────────────────────────────
// NOTE: No Firebase Storage used.
// Avatars are generated free via DiceBear API (https://api.dicebear.com).
// Each user gets a unique auto-generated avatar based on their username.
// Users can also set a custom URL from anywhere (Gravatar, etc).
class ProfileService {
  final _db   = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  /// Returns a free DiceBear avatar URL for a given username.
  /// Style: 'avataaars' — friendly cartoon faces, works well for social apps.
  /// No storage cost. No upload needed. Changes with username.
  static String diceBearUrl(String username) =>
      'https://api.dicebear.com/7.x/avataaars/png?seed=${Uri.encodeComponent(username)}&backgroundColor=b6e3f4,c0aede,d1d4f9,ffd5dc,ffdfbf&size=128';

  Stream<UserModel?> watchUser(String uid) =>
      _db.collection(_Col.users).doc(uid).snapshots().map(
          (s) => s.exists ? UserModel.fromFirestore(s) : null);

  Future<UserModel?> getUser(String uid) async {
    final doc = await _db.collection(_Col.users).doc(uid).get();
    return doc.exists ? UserModel.fromFirestore(doc) : null;
  }

  Future<void> updateProfile({
    required String uid,
    String? displayName,
    String? bio,
    List<String>? interestTags,
    String? avatarUrl,    // custom URL — optional, DiceBear is default
  }) =>
      _db.collection(_Col.users).doc(uid).update({
        if (displayName != null) 'displayName': displayName,
        if (bio != null) 'bio': bio,
        if (interestTags != null) 'interestTags': interestTags,
        if (avatarUrl != null) 'avatarUrl': avatarUrl,
      });

  Stream<List<LeaderboardEntry>> watchLeaderboard(String challengeId) =>
      _db.collection(_Col.leaderboard)
          .where('challengeId', isEqualTo: challengeId)
          .orderBy('points', descending: true)
          .limit(50)
          .snapshots()
          .map((s) {
            final entries = <LeaderboardEntry>[];
            for (int i = 0; i < s.docs.length; i++) {
              entries.add(LeaderboardEntry.fromFirestore(s.docs[i], rank: i + 1));
            }
            return entries;
          });
}
