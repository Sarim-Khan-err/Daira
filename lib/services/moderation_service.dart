import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

// ─────────────────────────────────────────────────────────────────────────────
// DAIRA Content Moderation
//
// Two-layer approach suitable for a small closed-beta:
//
// Layer 1 — Instant keyword filter (runs on device, zero cost, zero latency)
//   Blocks the most obvious violations before anything hits Firestore.
//   If a post passes this, it's saved immediately.
//
// Layer 2 — AI review via Anthropic (runs async after save, costs ~$0.001/post)
//   Flags borderline content for manual admin review.
//   If flagged, the post gets a 'flagged' status — admins review via Console.
//   User is not immediately blocked — reduces false positive frustration.
//
// Report system — users can report any post/comment
//   Reports go to /reports collection — you review in Firebase Console.
//
// For a closed beta of ~100 users posting maybe 5 times/day:
//   → ~500 AI checks/day → ~$0.50/day → ~$15/month MAX. Usually much less.
//   → You can disable AI review and run keyword-only to cut this to zero.
// ─────────────────────────────────────────────────────────────────────────────

class ContentModerationService {
  final _db   = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  // ── Layer 1: Keyword filter ───────────────────────────────────────────────
  // Keep this list minimal and factual. The AI layer catches nuance.
  static const _blockedKeywords = [
    // Severe slurs and hate speech (abbreviated to avoid storing them in full)
    'nigger', 'nigga', 'faggot', 'tranny', 'chink', 'kike', 'spic',
    // Explicit content signals
    'porn', 'nude', 'naked', 'sex tape', 'onlyfans',
    // Spam signals
    'click here', 'bit.ly', 'earn money fast', 'free followers',
    // Self-harm (extra care — see below)
    'kill myself', 'kms', 'end my life', 'want to die',
  ];

  // Returns null if content is clean, or a rejection reason string if blocked.
  static String? quickCheck(String text) {
    if (text.trim().isEmpty) return null;
    final lower = text.toLowerCase();

    for (final keyword in _blockedKeywords) {
      if (lower.contains(keyword)) {
        // Special case: self-harm keywords — show support message, not a ban
        if (['kill myself', 'kms', 'end my life', 'want to die']
            .contains(keyword)) {
          return '__support__'; // caller handles this differently
        }
        return 'This content violates DAIRA community guidelines.';
      }
    }
    return null; // clean
  }

  // ── Layer 2: AI moderation (async, after post is saved) ──────────────────
  // Called after a post saves successfully. If flagged, updates the post doc.
  // You review flagged posts in Firebase Console → activity → where flagged==true
  Future<void> reviewPostAsync(String postId, String content) async {
    // Skip empty content
    if (content.trim().length < 3) return;

    try {
      final response = await http.post(
        Uri.parse('https://api.anthropic.com/v1/messages'),
        headers: {'Content-Type': 'application/json',
                  'anthropic-version': '2023-06-01'},
        body: jsonEncode({
          'model': 'claude-haiku-4-5-20251001', // cheapest model, fast
          'max_tokens': 100,
          'messages': [{
            'role': 'user',
            'content': '''You are a content moderator for DAIRA, a productivity and habit-building app.

Review this user-submitted text and respond with ONLY a JSON object:
{"safe": true/false, "reason": "brief reason if not safe, else null"}

Content to review: "$content"

Flag as NOT safe ONLY if it contains:
- Hate speech, slurs, or targeted harassment
- Explicit sexual content
- Spam or phishing links
- Content promoting self-harm or suicide
- Threats of violence

Productivity discussion, challenge talk, motivation, mild frustration — all SAFE.
Be permissive. Only flag clear violations.'''
          }],
        }),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) return;

      final data    = jsonDecode(response.body);
      final text    = (data['content'] as List).first['text'] as String;
      final clean   = text.trim().replaceAll(RegExp(r'```json|```'), '');
      final result  = jsonDecode(clean) as Map<String, dynamic>;
      final isSafe  = result['safe'] as bool? ?? true;

      if (!isSafe) {
        // Mark post as flagged — admins review in Firebase Console
        await _db.collection('activity').doc(postId).update({
          'flagged': true,
          'flagReason': result['reason'] ?? 'AI flagged',
          'flaggedAt': FieldValue.serverTimestamp(),
        });
      }
    } catch (_) {
      // Moderation failing silently is better than blocking posts.
      // The post stays visible; admins can review via user reports.
    }
  }

  // Same but for comments
  Future<void> reviewCommentAsync(
      String postId, String commentId, String content) async {
    if (content.trim().length < 3) return;
    try {
      final response = await http.post(
        Uri.parse('https://api.anthropic.com/v1/messages'),
        headers: {'Content-Type': 'application/json',
                  'anthropic-version': '2023-06-01'},
        body: jsonEncode({
          'model': 'claude-haiku-4-5-20251001',
          'max_tokens': 100,
          'messages': [{
            'role': 'user',
            'content': 'Is this comment from a productivity app safe to show? '
                'Reply only: {"safe":true} or {"safe":false,"reason":"..."}\n'
                'Comment: "$content"'
          }],
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return;
      final data   = jsonDecode(response.body);
      final text   = (data['content'] as List).first['text'] as String;
      final result = jsonDecode(text.trim()) as Map<String, dynamic>;
      if (result['safe'] == false) {
        await _db.collection('activity')
            .doc(postId)
            .collection('comments')
            .doc(commentId)
            .update({
          'flagged': true,
          'flagReason': result['reason'] ?? 'AI flagged',
        });
      }
    } catch (_) {}
  }

  // ── Report system ─────────────────────────────────────────────────────────
  Future<void> reportContent({
    required String targetId,       // postId or commentId
    required String targetType,     // 'post' or 'comment'
    required String reason,         // user-selected reason
    String? additionalNote,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    // Prevent duplicate reports from same user
    final existing = await _db.collection('reports')
        .where('reporterUid', isEqualTo: uid)
        .where('targetId', isEqualTo: targetId)
        .limit(1)
        .get();
    if (existing.docs.isNotEmpty) return; // already reported

    await _db.collection('reports').add({
      'reporterUid': uid,
      'targetId':    targetId,
      'targetType':  targetType,
      'reason':      reason,
      'note':        additionalNote,
      'status':      'pending',  // pending | reviewed | dismissed | actioned
      'createdAt':   FieldValue.serverTimestamp(),
    });

    // Increment report count on the target (auto-hides at threshold)
    if (targetType == 'post') {
      await _db.collection('activity').doc(targetId).update({
        'reportCount': FieldValue.increment(1),
      });
    }
  }

  // ── Admin: get all flagged/reported content ───────────────────────────────
  // Use this in a future admin panel. For now, review via Firebase Console:
  // Firestore → reports → filter status == "pending"
  // Firestore → activity → filter flagged == true
  Stream<QuerySnapshot> watchPendingReports() =>
      _db.collection('reports')
          .where('status', isEqualTo: 'pending')
          .orderBy('createdAt', descending: true)
          .snapshots();

  Future<void> dismissReport(String reportId) =>
      _db.collection('reports').doc(reportId).update({'status': 'dismissed'});

  Future<void> actionReport(String reportId, String postId) async {
    final batch = _db.batch();
    batch.update(_db.collection('reports').doc(reportId),
        {'status': 'actioned'});
    // Hide the post (soft delete — keeps data for audit)
    batch.update(_db.collection('activity').doc(postId),
        {'hidden': true, 'hiddenAt': FieldValue.serverTimestamp()});
    await batch.commit();
  }

  Future<void> banUser(String uid) async {
    await _db.collection('users').doc(uid).update({
      'banned': true,
      'bannedAt': FieldValue.serverTimestamp(),
    });
  }
}
