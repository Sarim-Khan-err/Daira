import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../theme.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';
import '../../services/moderation_service.dart';

class CommentsSheet extends ConsumerStatefulWidget {
  final ActivityPost post;
  const CommentsSheet({super.key, required this.post});

  @override
  ConsumerState<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends ConsumerState<CommentsSheet> {
  final _controller = TextEditingController();
  final _focusNode   = FocusNode();
  bool _posting      = false;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _postComment() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _posting) return;

    final user = ref.read(currentUserProvider).asData?.value;
    if (user == null) return;

    setState(() => _posting = true);
    try {
      final result = await ref.read(feedServiceProvider).addComment(
          widget.post.id, text, user);

      if (result == '__support__') {
        // Self-harm keywords detected — show support message
        if (mounted) {
          showDialog(
            context: context,
            builder: (_) => AlertDialog(
              backgroundColor: DairaTheme.surface,
              title: const Text('Are you okay?',
                  style: TextStyle(color: DairaTheme.textPrimary)),
              content: const Text(
                'It sounds like you might be going through something difficult.\n\n'
                'Please reach out to someone you trust, or contact a crisis helpline:\n\n'
                '📞 Umang helpline (Pakistan): 0317-4288665\n'
                '📞 Rozan Counseling: 051-2890505',
                style: TextStyle(color: DairaTheme.textSecondary, height: 1.5),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('OK', style: TextStyle(color: DairaTheme.accent)),
                ),
              ],
            ),
          );
        }
      } else if (result != null) {
        // Content blocked
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(result),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ));
        }
      } else {
        // Success
        _controller.clear();
      }
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final commentsAsync = ref.watch(commentsProvider(widget.post.id));
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: const BoxDecoration(
        color: DairaTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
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
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Title
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Row(
              children: [
                Text('Comments', style: DairaText.challengeTitle),
              ],
            ),
          ),

          const Divider(height: 1, thickness: 0.5, color: DairaTheme.borderFaint),

          // Comments list
          SizedBox(
            height: 320,
            child: commentsAsync.when(
              data: (comments) {
                if (comments.isEmpty) {
                  return Center(
                    child: Text('No comments yet.\nBe the first!',
                        style: DairaText.caption, textAlign: TextAlign.center),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: comments.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) => _CommentRow(comment: comments[i]),
                );
              },
              loading: () => const Center(
                  child: CircularProgressIndicator(
                      color: DairaTheme.accent, strokeWidth: 2)),
              error: (_, __) => Center(child: Text('Could not load comments.',
                  style: DairaText.caption)),
            ),
          ),

          const Divider(height: 1, thickness: 0.5, color: DairaTheme.borderFaint),

          // Input row
          Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + keyboardHeight),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    autofocus: true,
                    style: const TextStyle(color: DairaTheme.textPrimary, fontSize: 15),
                    decoration: const InputDecoration(
                      hintText: 'Add a comment…',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                    onSubmitted: (_) => _postComment(),
                  ),
                ),
                _posting
                    ? const SizedBox(
                        width: 20, height: 20,
                        child: CircularProgressIndicator(
                            color: DairaTheme.accent, strokeWidth: 2),
                      )
                    : GestureDetector(
                        onTap: _postComment,
                        child: const Text('Post',
                            style: TextStyle(
                              color: DairaTheme.accent,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            )),
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CommentRow extends StatelessWidget {
  final Comment comment;
  const _CommentRow({required this.comment});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        UserAvatar(
          avatarUrl: comment.authorAvatarUrl,
          username: comment.authorUsername,
          size: 32,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: '${comment.authorUsername}  ',
                      style: DairaText.displayName.copyWith(fontSize: 13),
                    ),
                    TextSpan(
                      text: comment.text,
                      style: DairaText.caption.copyWith(
                          color: DairaTheme.textPrimary, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 3),
              Text(timeago.format(comment.createdAt), style: DairaText.timestamp),
            ],
          ),
        ),
      ],
    );
  }
}
