import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../theme.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';

// ─── Group invite sheet ───────────────────────────────────────────────────────
// Shown from the challenge detail screen via an "Invite friends" button.
// Lets you pick followers and send them a group challenge request.
class GroupInviteSheet extends ConsumerStatefulWidget {
  final ChallengeModel challenge;
  const GroupInviteSheet({super.key, required this.challenge});

  @override
  ConsumerState<GroupInviteSheet> createState() => _GroupInviteSheetState();
}

class _GroupInviteSheetState extends ConsumerState<GroupInviteSheet> {
  Set<String> _selectedUids = {};
  bool _sending = false;

  Future<void> _sendInvites() async {
    if (_selectedUids.isEmpty || _sending) return;
    setState(() => _sending = true);
    HapticFeedback.mediumImpact();

    try {
      final uid      = ref.read(currentUidProvider);
      final userSnap = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();
      final senderUsername =
          (userSnap.data() as Map?)?['username'] ?? '';

      // Write an invite document for each selected user
      final batch = FirebaseFirestore.instance.batch();
      for (final targetUid in _selectedUids) {
        final inviteRef = FirebaseFirestore.instance
            .collection('group_invites')
            .doc();
        batch.set(inviteRef, {
          'challengeId':   widget.challenge.id,
          'challengeName': widget.challenge.name,
          'fromUid':       uid,
          'fromUsername':  senderUsername,
          'toUid':         targetUid,
          'status':        'pending',   // pending | accepted | declined
          'createdAt':     FieldValue.serverTimestamp(),
          'expiresAt':     Timestamp.fromDate(
              DateTime.now().add(const Duration(hours: 48))),
        });
      }
      await batch.commit();

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              'Invite sent to ${_selectedUids.length} ${_selectedUids.length == 1 ? 'person' : 'people'}!'),
          backgroundColor: DairaTheme.successGreen,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not send invites. Please try again.'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final followingAsync = ref.watch(followingProvider(
        ref.watch(currentUidProvider)));

    return Container(
      decoration: const BoxDecoration(
        color: DairaTheme.surface,
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Container(
            margin: const EdgeInsets.symmetric(vertical: 10),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
                color: DairaTheme.border,
                borderRadius: BorderRadius.circular(2)),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Invite to challenge',
                          style: DairaText.challengeTitle),
                    ),
                    if (_selectedUids.isNotEmpty)
                      GestureDetector(
                        onTap: _sendInvites,
                        child: _sending
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    color: DairaTheme.accent,
                                    strokeWidth: 2))
                            : Text(
                                'Send (${_selectedUids.length})',
                                style: DairaText.taskLabel
                                    .copyWith(fontSize: 14),
                              ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  widget.challenge.name,
                  style: DairaText.username.copyWith(fontSize: 13),
                ),
              ],
            ),
          ),

          const Divider(
              height: 1, thickness: 0.5, color: DairaTheme.borderFaint),

          // Following list to pick from
          SizedBox(
            height: 360,
            child: followingAsync.when(
              data: (users) {
                if (users.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text('👥',
                              style: TextStyle(fontSize: 36)),
                          const SizedBox(height: 16),
                          Text(
                            "You're not following anyone yet.\nFollow people from Discover first.",
                            style: DairaText.caption,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return ListView.separated(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8),
                  itemCount: users.length,
                  separatorBuilder: (_, __) => const Divider(
                      height: 1,
                      thickness: 0.5,
                      color: DairaTheme.borderFaint,
                      indent: 70),
                  itemBuilder: (_, i) {
                    final user    = users[i];
                    final selected =
                        _selectedUids.contains(user.uid);
                    return ListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 4),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          if (selected) {
                            _selectedUids.remove(user.uid);
                          } else {
                            _selectedUids.add(user.uid);
                          }
                        });
                      },
                      leading: UserAvatar(
                        avatarUrl: user.avatarUrl,
                        username: user.username,
                        size: 44,
                      ),
                      title: Text(user.displayName,
                          style: DairaText.displayName
                              .copyWith(fontSize: 14)),
                      subtitle: Text('@${user.username}',
                          style: DairaText.username
                              .copyWith(fontSize: 12)),
                      trailing: AnimatedContainer(
                        duration:
                            const Duration(milliseconds: 200),
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: selected
                              ? DairaTheme.accent
                              : Colors.transparent,
                          border: Border.all(
                            color: selected
                                ? DairaTheme.accent
                                : DairaTheme.border,
                            width: 1.5,
                          ),
                        ),
                        child: selected
                            ? const Icon(Icons.check_rounded,
                                color: Colors.white, size: 14)
                            : null,
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(
                  child: CircularProgressIndicator(
                      color: DairaTheme.accent, strokeWidth: 2)),
              error: (_, __) => const Center(
                  child: Text('Could not load.',
                      style: TextStyle(
                          color: DairaTheme.textSecondary))),
            ),
          ),

          // Bottom CTA
          Padding(
            padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                20 + MediaQuery.of(context).padding.bottom),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _selectedUids.isEmpty
                      ? DairaTheme.surfaceAlt
                      : DairaTheme.accent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                onPressed: _selectedUids.isEmpty || _sending
                    ? null
                    : _sendInvites,
                child: Text(
                  _selectedUids.isEmpty
                      ? 'Select people to invite'
                      : 'Send invite to ${_selectedUids.length} ${_selectedUids.length == 1 ? 'person' : 'people'}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Pending invites screen ───────────────────────────────────────────────────
// Shows all pending challenge invites the current user has received.
// Access from the notifications screen or profile.
class PendingInvitesScreen extends ConsumerWidget {
  const PendingInvitesScreen({super.key});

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
        title: Text('Challenge invites',
            style: Theme.of(context).appBarTheme.titleTextStyle),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('group_invites')
            .where('toUid', isEqualTo: uid)
            .where('status', isEqualTo: 'pending')
            .orderBy('createdAt', descending: true)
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
                    const Text('📭',
                        style: TextStyle(fontSize: 44)),
                    const SizedBox(height: 20),
                    Text('No pending invites.',
                        style: DairaText.caption,
                        textAlign: TextAlign.center),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            physics: const BouncingScrollPhysics(),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const Divider(
                height: 1,
                thickness: 0.5,
                color: DairaTheme.borderFaint),
            itemBuilder: (_, i) =>
                _InviteRow(doc: docs[i]),
          );
        },
      ),
    );
  }
}

class _InviteRow extends ConsumerStatefulWidget {
  final DocumentSnapshot doc;
  const _InviteRow({required this.doc});

  @override
  ConsumerState<_InviteRow> createState() => _InviteRowState();
}

class _InviteRowState extends ConsumerState<_InviteRow> {
  bool _responding = false;

  Future<void> _respond(String status) async {
    setState(() => _responding = true);
    try {
      await FirebaseFirestore.instance
          .collection('group_invites')
          .doc(widget.doc.id)
          .update({'status': status});

      if (status == 'accepted') {
        // Join the challenge
        final data = widget.doc.data() as Map<String, dynamic>;
        final challenge = await ref
            .read(challengeServiceProvider)
            .getChallenge(data['challengeId'] as String);
        if (challenge != null) {
          final user = ref.read(currentUserProvider).asData?.value;
          await ref
              .read(challengeServiceProvider)
              .joinChallenge(challenge, user?.username);
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Challenge accepted! 🎉'),
            backgroundColor: DairaTheme.successGreen,
            behavior: SnackBarBehavior.floating,
          ));
        }
      }
    } catch (_) {
      if (mounted) setState(() => _responding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data          = widget.doc.data() as Map<String, dynamic>;
    final fromUsername  = data['fromUsername'] as String? ?? '';
    final challengeName = data['challengeName'] as String? ?? '';
    final expiresAt     = (data['expiresAt'] as Timestamp?)?.toDate();
    final expired       = expiresAt != null &&
        DateTime.now().isAfter(expiresAt);

    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: 16, vertical: 14),
      child: Row(
        children: [
          // Icon
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: DairaTheme.accentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.groups_rounded,
                color: DairaTheme.accent, size: 22),
          ),
          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(
                        text: '@$fromUsername ',
                        style: DairaText.displayName
                            .copyWith(fontSize: 14),
                      ),
                      TextSpan(
                        text: 'challenged you to ',
                        style: DairaText.caption
                            .copyWith(
                                color: DairaTheme.textPrimary,
                                fontSize: 14),
                      ),
                      TextSpan(
                        text: challengeName,
                        style: DairaText.displayName
                            .copyWith(
                                fontSize: 14,
                                color: DairaTheme.accent),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  expired
                      ? 'Expired'
                      : 'Expires in ${_hoursLeft(expiresAt!)}h',
                  style: DairaText.timestamp.copyWith(
                      color: expired
                          ? Colors.redAccent
                          : DairaTheme.textTertiary),
                ),
              ],
            ),
          ),

          if (!expired && !_responding) ...[
            const SizedBox(width: 8),
            // Decline
            GestureDetector(
              onTap: () => _respond('declined'),
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: DairaTheme.surfaceAlt,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: DairaTheme.border, width: 0.5),
                ),
                child: Text('Decline',
                    style: DairaText.username
                        .copyWith(fontSize: 13)),
              ),
            ),
            const SizedBox(width: 8),
            // Accept
            GestureDetector(
              onTap: () => _respond('accepted'),
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: DairaTheme.accent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text('Accept',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    )),
              ),
            ),
          ] else if (_responding)
            const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    color: DairaTheme.accent, strokeWidth: 2)),
        ],
      ),
    );
  }

  int _hoursLeft(DateTime expiry) {
    return expiry.difference(DateTime.now()).inHours.clamp(0, 48);
  }
}
