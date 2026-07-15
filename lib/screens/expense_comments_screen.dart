import 'package:flutter/cupertino.dart';
import 'package:intl/intl.dart';

import '../core/haptics.dart';
import '../models/models.dart';
import '../services/comments_service.dart';
import '../services/user_service.dart';
import '../widgets/widgets.dart';

/// Comment thread on a single expense (Splitwise's "add a comment" feature).
class ExpenseCommentsScreen extends StatefulWidget {
  const ExpenseCommentsScreen({super.key, required this.expenseId});

  final String expenseId;

  @override
  State<ExpenseCommentsScreen> createState() => _ExpenseCommentsScreenState();
}

class _ExpenseCommentsScreenState extends State<ExpenseCommentsScreen> {
  final _bodyController = TextEditingController();
  Future<(List<ExpenseComment>, String?)>? _data;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _bodyController.dispose();
    super.dispose();
  }

  void _load() {
    if (!mounted) return;
    setState(() {
      _data = (
        CommentsService.forExpense(widget.expenseId),
        UserService.currentPublicUserId(),
      ).wait;
    });
  }

  Future<void> _send() async {
    final body = _bodyController.text.trim();
    if (body.isEmpty) return;
    AppHaptics.light();
    setState(() => _sending = true);
    try {
      await CommentsService.add(widget.expenseId, body);
      _bodyController.clear();
      _load();
    } catch (e) {
      if (mounted) {
        await showCupertinoDialog<void>(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: const Text('Couldn’t post comment'),
            content: Text('$e'),
            actions: [
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _deleteComment(String commentId) async {
    AppHaptics.medium();
    try {
      await CommentsService.delete(commentId);
      _load();
    } catch (e) {
      if (!mounted) return;
      await showCupertinoDialog<void>(
        context: context,
        builder: (context) => CupertinoAlertDialog(
          title: const Text('Couldn’t delete comment'),
          content: Text('$e'),
          actions: [
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground.resolveFrom(
        context,
      ),
      navigationBar: const CupertinoNavigationBar(middle: Text('Comments')),
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: FutureBuilder<(List<ExpenseComment>, String?)>(
                future: _data,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CupertinoActivityIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Text('Couldn’t load comments: ${snapshot.error}'),
                    );
                  }
                  final (comments, myId) = snapshot.data!;
                  if (comments.isEmpty) {
                    return EmptyState(
                      icon: CupertinoIcons.chat_bubble_2,
                      message:
                          'No comments yet.\nBe the first to say something.',
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    children: [
                      for (final c in comments)
                        _CommentTile(
                          comment: c,
                          isMine: c.userId == myId,
                          onDelete: () => _deleteComment(c.id),
                        ),
                    ],
                  );
                },
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: CupertinoTextField(
                        controller: _bodyController,
                        placeholder: 'Add a comment…',
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _sending
                        ? const CupertinoActivityIndicator()
                        : CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: _send,
                            child: const Icon(
                              CupertinoIcons.arrow_up_circle_fill,
                              size: 30,
                            ),
                          ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({
    required this.comment,
    required this.isMine,
    required this.onDelete,
  });

  final ExpenseComment comment;
  final bool isMine;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPress: isMine ? onDelete : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        comment.author.displayName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        DateFormat.MMMd().add_jm().format(
                          comment.createdAt.toLocal(),
                        ),
                        style: TextStyle(
                          fontSize: 11,
                          color: CupertinoColors.tertiaryLabel.resolveFrom(
                            context,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(comment.body),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
