import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../theme.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';
import '../profile/profile_screen.dart';
import '../challenges/group_challenges.dart';

// ─── Notification model ───────────────────────────────────────────────────────
enum NotifType { follow, like, comment, invite, streak }

class AppNotification {
  final String id;
  final NotifType type;
  final String fromUid;
  final String fromUsername;
  final String? fromAvatarUrl;
  final String? targetId;     // postId / challengeId depending on type
  final String? targetName;
  final bool isRead;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.type,
    required this.fromUid,
    required this.fromUsername,
    this.fromAvatarUrl,
    this.targetId,
    this.targetName,
    required this.isRead,
    required this.createdAt,
  });

  factory AppNotification.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    NotifType type = NotifType.follow;
    switch (d['type']) {
      case 'like':    type = NotifType.like;    break;
      case 'comment': type = NotifType.comment; break;
      case 'invite':  type = NotifType.invite;  break;
      case 'streak':  type = NotifType.streak;  break;
    }
    return AppNotification(
      id:             doc.id,
      type:           type,
      fromUid:        d['fromUid'] ?? '',
      fromUsername:   d['fromUsername'] ?? '',
      fromAvatarUrl:  d['fromAvatarUrl'],
      targetId:       d['targetId'],
      targetName:     d['targetName'],
      isRead:         d['isRead'] ?? false,
      createdAt:      (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

// ─── Notifications Screen ─────────────────────────────────────────────────────
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(currentUidProvider);

    return Scaffold(
      backgroundColor: DairaTheme.bg,
      appBar: AppBar(
        backgroundColor: DairaTheme.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: const BackButton(color: DairaTheme.textPrimary),
        title: Text('Notifications',
            style: Theme.of(context).appBarTheme.titleTextStyle),
        actions: [
          // Mark all as read
          TextButton(
            onPressed: () => _markAllRead(uid),
            child: Text('Mark all read',
                style: DairaText.taskLabel.copyWith(fontSize: 13)),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('notifications')
            .where('toUid', isEqualTo: uid)
            .orderBy('createdAt', descending: true)
            .limit(60)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(
                child: CircularProgressIndicator(
                    color: DairaTheme.accent, strokeWidth: 2));
          }

          final docs = snapshot.data!.docs;
          if (docs.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(40),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('🔔', style: TextStyle(fontSize: 44)),
                    const SizedBox(height: 20),
                    Text('No notifications yet.',
                        style: DairaText.displayName
                            .copyWith(fontSize: 18)),
                    const SizedBox(height: 8),
                    Text(
                      'When someone follows you, likes your post,\nor sends a challenge invite, it shows here.',
                      style: DairaText.caption,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          final notifs = docs
              .map(AppNotification.fromFirestore)
              .toList();

          return ListView.separated(
            physics: const BouncingScrollPhysics(),
            itemCount: notifs.length,
            separatorBuilder: (_, __) => const Divider(
                height: 1,
                thickness: 0.5,
                color: DairaTheme.borderFaint),
            itemBuilder: (_, i) =>
                _NotifRow(notif: notifs[i]),
          );
        },
      ),
    );
  }

  Future<void> _markAllRead(String uid) async {
    final batch = FirebaseFirestore.instance.batch();
    final unread = await FirebaseFirestore.instance
        .collection('notifications')
        .where('toUid', isEqualTo: uid)
        .where('isRead', isEqualTo: false)
        .get();
    for (final doc in unread.docs) {
      batch.update(doc.reference, {'isRead': true});
    }
    await batch.commit();
  }
}

// ─── Notification row ─────────────────────────────────────────────────────────
class _NotifRow extends ConsumerWidget {
  final AppNotification notif;
  const _NotifRow({required this.notif});

  String get _text {
    switch (notif.type) {
      case NotifType.follow:
        return '@${notif.fromUsername} started following you.';
      case NotifType.like:
        return '@${notif.fromUsername} liked your completion of ${notif.targetName ?? 'a challenge'}.';
      case NotifType.comment:
        return '@${notif.fromUsername} commented on your post.';
      case NotifType.invite:
        return '@${notif.fromUsername} challenged you to ${notif.targetName ?? 'a challenge'}.';
      case NotifType.streak:
        return 'Keep it up! Your ${notif.targetName ?? ''} streak is still alive. Complete today\'s task.';
    }
  }

  String get _emoji {
    switch (notif.type) {
      case NotifType.follow:  return '👤';
      case NotifType.like:    return '❤️';
      case NotifType.comment: return '💬';
      case NotifType.invite:  return '⚡';
      case NotifType.streak:  return '🔥';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      onTap: () => _handleTap(context, ref),
      child: Container(
        color: notif.isRead
            ? Colors.transparent
            : DairaTheme.accentSoft,
        padding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Avatar or emoji icon
            notif.type == NotifType.streak
                ? Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: DairaTheme.streakFire.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const Text('🔥',
                        style: TextStyle(fontSize: 20)),
                  )
                : Stack(
                    children: [
                      UserAvatar(
                        avatarUrl: notif.fromAvatarUrl,
                        username: notif.fromUsername,
                        size: 44,
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: const BoxDecoration(
                            color: DairaTheme.surface,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(_emoji,
                              style: const TextStyle(fontSize: 10)),
                        ),
                      ),
                    ],
                  ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_text,
                      style: DairaText.caption.copyWith(
                          color: DairaTheme.textPrimary,
                          fontSize: 14,
                          height: 1.4)),
                  const SizedBox(height: 4),
                  Text(timeago.format(notif.createdAt),
                      style: DairaText.timestamp),
                ],
              ),
            ),

            // Unread dot
            if (!notif.isRead)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(top: 6, left: 8),
                decoration: const BoxDecoration(
                  color: DairaTheme.accent,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleTap(
      BuildContext context, WidgetRef ref) async {
    // Mark as read
    if (!notif.isRead) {
      FirebaseFirestore.instance
          .collection('notifications')
          .doc(notif.id)
          .update({'isRead': true});
    }

    // Navigate to the relevant screen
    switch (notif.type) {
      case NotifType.follow:
        Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) =>
                  ProfileScreen(uid: notif.fromUid)),
        );
        break;
      case NotifType.invite:
        Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => const PendingInvitesScreen()),
        );
        break;
      default:
        // Like/comment → go to the author's profile for now
        if (notif.fromUid.isNotEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) =>
                    ProfileScreen(uid: notif.fromUid)),
          );
        }
    }
  }
}

// ─── Unread count badge provider ──────────────────────────────────────────────
// Use this on the bell icon to show a badge count.
final unreadNotifCountProvider = StreamProvider<int>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid.isEmpty) return Stream.value(0);
  return FirebaseFirestore.instance
      .collection('notifications')
      .where('toUid', isEqualTo: uid)
      .where('isRead', isEqualTo: false)
      .snapshots()
      .map((s) => s.docs.length);
});
