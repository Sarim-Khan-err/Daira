import 'package:cloud_firestore/cloud_firestore.dart';

// ─── UserModel ───────────────────────────────────────────────────────────────
// Represents a DAIRA user as stored in Firestore /users/{uid}
class UserModel {
  final String uid;
  final String username;
  final String displayName;
  final String? bio;
  final String? avatarUrl;
  final List<String> interestTags;
  final int followersCount;
  final int followingCount;
  final int totalChallenges;
  final int totalStreakDays;   // lifetime streak days (prestige stat)
  final int longestStreak;
  final DateTime createdAt;

  const UserModel({
    required this.uid,
    required this.username,
    required this.displayName,
    this.bio,
    this.avatarUrl,
    this.interestTags = const [],
    this.followersCount = 0,
    this.followingCount = 0,
    this.totalChallenges = 0,
    this.totalStreakDays = 0,
    this.longestStreak = 0,
    required this.createdAt,
  });

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return UserModel(
      uid: doc.id,
      username: d['username'] ?? '',
      displayName: d['displayName'] ?? d['username'] ?? '',
      bio: d['bio'],
      avatarUrl: d['avatarUrl'],
      interestTags: List<String>.from(d['interestTags'] ?? []),
      followersCount: d['followersCount'] ?? 0,
      followingCount: d['followingCount'] ?? 0,
      totalChallenges: d['totalChallenges'] ?? 0,
      totalStreakDays: d['totalStreakDays'] ?? 0,
      longestStreak: d['longestStreak'] ?? 0,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
    'username': username,
    'displayName': displayName,
    'bio': bio,
    'avatarUrl': avatarUrl,
    'interestTags': interestTags,
    'followersCount': followersCount,
    'followingCount': followingCount,
    'totalChallenges': totalChallenges,
    'totalStreakDays': totalStreakDays,
    'longestStreak': longestStreak,
    'createdAt': FieldValue.serverTimestamp(),
  };

  UserModel copyWith({
    String? displayName,
    String? bio,
    String? avatarUrl,
    List<String>? interestTags,
    int? followersCount,
    int? followingCount,
    int? totalChallenges,
    int? totalStreakDays,
    int? longestStreak,
  }) => UserModel(
    uid: uid,
    username: username,
    displayName: displayName ?? this.displayName,
    bio: bio ?? this.bio,
    avatarUrl: avatarUrl ?? this.avatarUrl,
    interestTags: interestTags ?? this.interestTags,
    followersCount: followersCount ?? this.followersCount,
    followingCount: followingCount ?? this.followingCount,
    totalChallenges: totalChallenges ?? this.totalChallenges,
    totalStreakDays: totalStreakDays ?? this.totalStreakDays,
    longestStreak: longestStreak ?? this.longestStreak,
    createdAt: createdAt,
  );
}

// ─── DailyTask ───────────────────────────────────────────────────────────────
class DailyTask {
  final int day;
  final String title;
  final String? description;

  const DailyTask({required this.day, required this.title, this.description});

  factory DailyTask.fromMap(Map<String, dynamic> m, {int day = 0}) {
    // Handles both AI-generated format and manual format
    String title = '';
    if (m['title'] != null) {
      title = m['title'].toString();
    } else if (m['taskName'] is Map) {
      title = (m['taskName'] as Map)['title']?.toString() ?? '';
    } else if (m['taskName'] != null) {
      title = m['taskName'].toString();
    }
    return DailyTask(
      day: m['day'] ?? day,
      title: title,
      description: m['description']?.toString(),
    );
  }

  Map<String, dynamic> toMap() => {
    'day': day,
    'title': title,
    if (description != null) 'description': description,
  };
}

// ─── ChallengeModel ──────────────────────────────────────────────────────────
// One row in /challenges — covers personal, community, and group challenges.
enum ChallengeType { personal, community, group }

class ChallengeModel {
  final String id;
  final String name;
  final String creatorUid;
  final String createdBy;          // username (denormalised for display)
  final String participantId;      // the user who joined/owns this copy
  final ChallengeType type;
  final bool isTemplate;           // true = appears in Discover
  final int totalDays;
  final double progress;           // 0.0 – 1.0
  final int daysCompleted;
  final int currentStreak;
  final List<DailyTask> tasks;
  final DateTime createdAt;
  final DateTime? startDate;
  final DateTime? lastCompletedAt;
  final List<String> participantIds; // for group challenges
  final String? groupId;
  final int likesCount;
  final int participantsCount;
  final String? category;          // "Fitness", "Learning", "Mental Health", etc.

  const ChallengeModel({
    required this.id,
    required this.name,
    required this.creatorUid,
    required this.createdBy,
    required this.participantId,
    required this.type,
    required this.isTemplate,
    required this.totalDays,
    required this.progress,
    required this.daysCompleted,
    required this.currentStreak,
    required this.tasks,
    required this.createdAt,
    this.startDate,
    this.lastCompletedAt,
    this.participantIds = const [],
    this.groupId,
    this.likesCount = 0,
    this.participantsCount = 0,
    this.category,
  });

  factory ChallengeModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    ChallengeType type = ChallengeType.personal;
    if (d['type'] == 'group') type = ChallengeType.group;
    if (d['type'] == 'community' || d['isTemplate'] == true) {
      type = ChallengeType.community;
    }

    // Parse tasks — handles both AI nested format and simple string list
    List<DailyTask> tasks = [];
    final rawTasks = d['tasks'] ?? [];
    for (int i = 0; i < rawTasks.length; i++) {
      final t = rawTasks[i];
      if (t is Map<String, dynamic>) {
        tasks.add(DailyTask.fromMap(t, day: i + 1));
      } else if (t is String) {
        tasks.add(DailyTask(day: i + 1, title: t));
      }
    }

    return ChallengeModel(
      id: doc.id,
      name: d['name'] ?? '',
      creatorUid: d['creatorUid'] ?? d['participantId'] ?? '',
      createdBy: d['createdBy'] ?? d['username'] ?? '',
      participantId: d['participantId'] ?? '',
      type: type,
      isTemplate: d['isTemplate'] == true,
      totalDays: d['totalDays'] ?? 30,
      progress: (d['progress'] ?? 0.0).toDouble().clamp(0.0, 1.0),
      daysCompleted: d['daysCompleted'] ?? 0,
      currentStreak: d['currentStreak'] ?? 0,
      tasks: tasks,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      startDate: (d['startDate'] as Timestamp?)?.toDate(),
      lastCompletedAt: (d['lastCompletedAt'] as Timestamp?)?.toDate(),
      participantIds: List<String>.from(d['participantIds'] ?? []),
      groupId: d['groupId'],
      likesCount: d['likesCount'] ?? 0,
      participantsCount: d['participantsCount'] ?? 0,
      category: d['category'],
    );
  }

  // Which day is it today (1-indexed)?
  int get currentDay {
    if (startDate == null) return 1;
    final today = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
    final start = DateTime(startDate!.year, startDate!.month, startDate!.day);
    return today.difference(start).inDays + 1;
  }

  // Today's task (null if not found or complete)
  DailyTask? get todayTask {
    final day = currentDay;
    if (day < 1 || day > tasks.length) return null;
    return tasks[day - 1];
  }

  bool get isCompletedToday {
    if (lastCompletedAt == null) return false;
    final today = DateTime.now();
    final last = lastCompletedAt!;
    return last.year == today.year && last.month == today.month && last.day == today.day;
  }

  bool get isFinished => daysCompleted >= totalDays;
}

// ─── ActivityPost ────────────────────────────────────────────────────────────
// A single item in the social feed. Written to /activity/{postId}.
// Created automatically when a user completes a daily task.
class ActivityPost {
  final String id;
  final String authorUid;
  final String authorUsername;
  final String? authorAvatarUrl;
  final String challengeId;
  final String challengeName;
  final int day;
  final int streak;
  final String? note;            // optional reflection the user added
  final int likesCount;
  final int commentsCount;
  final int totalDays;         // total days in challenge — for progress bar
  final bool likedByCurrentUser; // computed locally, not in Firestore
  final DateTime createdAt;

  const ActivityPost({
    required this.id,
    required this.authorUid,
    required this.authorUsername,
    this.authorAvatarUrl,
    required this.challengeId,
    required this.challengeName,
    required this.day,
    required this.streak,
    this.note,
    this.likesCount = 0,
    this.commentsCount = 0,
    this.totalDays = 30,
    this.likedByCurrentUser = false,
    required this.createdAt,
  });

  factory ActivityPost.fromFirestore(DocumentSnapshot doc,
      {bool likedByCurrentUser = false}) {
    final d = doc.data() as Map<String, dynamic>;
    return ActivityPost(
      id: doc.id,
      authorUid: d['authorUid'] ?? '',
      authorUsername: d['authorUsername'] ?? '',
      authorAvatarUrl: d['authorAvatarUrl'],
      challengeId: d['challengeId'] ?? '',
      challengeName: d['challengeName'] ?? '',
      day: d['day'] ?? 1,
      streak: d['streak'] ?? 0,
      note: d['note'],
      likesCount: d['likesCount'] ?? 0,
      commentsCount: d['commentsCount'] ?? 0,
      totalDays: d['totalDays'] ?? 30,
      likedByCurrentUser: likedByCurrentUser,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
    'authorUid': authorUid,
    'authorUsername': authorUsername,
    'authorAvatarUrl': authorAvatarUrl,
    'challengeId': challengeId,
    'challengeName': challengeName,
    'day': day,
    'streak': streak,
    'totalDays': totalDays,
    'note': note,
    'likesCount': 0,
    'commentsCount': 0,
    'createdAt': FieldValue.serverTimestamp(),
  };

  ActivityPost copyWith({bool? likedByCurrentUser, int? likesCount, int? commentsCount}) =>
      ActivityPost(
        id: id,
        authorUid: authorUid,
        authorUsername: authorUsername,
        authorAvatarUrl: authorAvatarUrl,
        challengeId: challengeId,
        challengeName: challengeName,
        day: day,
        streak: streak,
        totalDays: totalDays,
        note: note,
        likesCount: likesCount ?? this.likesCount,
        commentsCount: commentsCount ?? this.commentsCount,
        likedByCurrentUser: likedByCurrentUser ?? this.likedByCurrentUser,
        createdAt: createdAt,
      );
}

// ─── Comment ─────────────────────────────────────────────────────────────────
// Stored in /activity/{postId}/comments/{commentId}
class Comment {
  final String id;
  final String authorUid;
  final String authorUsername;
  final String? authorAvatarUrl;
  final String text;
  final DateTime createdAt;

  const Comment({
    required this.id,
    required this.authorUid,
    required this.authorUsername,
    this.authorAvatarUrl,
    required this.text,
    required this.createdAt,
  });

  factory Comment.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return Comment(
      id: doc.id,
      authorUid: d['authorUid'] ?? '',
      authorUsername: d['authorUsername'] ?? '',
      authorAvatarUrl: d['authorAvatarUrl'],
      text: d['text'] ?? '',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
    'authorUid': authorUid,
    'authorUsername': authorUsername,
    'authorAvatarUrl': authorAvatarUrl,
    'text': text,
    'createdAt': FieldValue.serverTimestamp(),
  };
}

// ─── LeaderboardEntry ────────────────────────────────────────────────────────
class LeaderboardEntry {
  final String uid;
  final String username;
  final String? avatarUrl;
  final int points;
  final int streak;
  final int rank;

  const LeaderboardEntry({
    required this.uid,
    required this.username,
    this.avatarUrl,
    required this.points,
    required this.streak,
    required this.rank,
  });

  factory LeaderboardEntry.fromFirestore(DocumentSnapshot doc, {int rank = 0}) {
    final d = doc.data() as Map<String, dynamic>;
    return LeaderboardEntry(
      uid: d['uid'] ?? doc.id,
      username: d['username'] ?? '',
      avatarUrl: d['avatarUrl'],
      points: d['points'] ?? 0,
      streak: d['streak'] ?? 0,
      rank: rank,
    );
  }
}
