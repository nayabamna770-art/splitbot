import 'package:flutter/cupertino.dart';
import 'package:intl/intl.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/comments_service.dart';
import '../services/user_service.dart';
import '../widgets/widgets.dart';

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
            title: const Text('Couldn\u2019t post comment'),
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
          title: const Text('Couldn\u2019t delete comment'),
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
      backgroundColor: AppTheme.screenBackground.resolveFrom(context),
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
                    return EmptyState(
                      icon: CupertinoIcons.exclamationmark_triangle,
                      title: 'Couldn\u2019t load comments',
                      message: 'Check your connection and try again.',
                      actionLabel: 'Retry',
                      onAction: _load,
                    );
                  }
                  final (comments, myId) = snapshot.data!;
                  if (comments.isEmpty) {
                    return const EmptyState(
                      icon: CupertinoIcons.chat_bubble_2,
                      title: 'No comments yet',
                      message: 'Be the first to say something.',
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppTheme.space8,
                      horizontal: AppTheme.space12,
                    ),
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
                  horizontal: AppTheme.space12,
                  vertical: AppTheme.space8,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 36),
                        decoration: BoxDecoration(
                          color: AppTheme.cardBackground.resolveFrom(context),
                          borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                        ),
                        child: CupertinoTextField(
                          controller: _bodyController,
                          placeholder: 'Add a comment\u2026',
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                          decoration: const BoxDecoration(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppTheme.space16,
                            vertical: AppTheme.space8,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppTheme.space8),
                    _sending
                        ? const CupertinoActivityIndicator()
                        : CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: _send,
                            child: Icon(
                              CupertinoIcons.arrow_up_circle_fill,
                              size: 32,
                              color: AppTheme.primary.resolveFrom(context),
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
    final bubbleColor = isMine
        ? AppTheme.primary.resolveFrom(context)
        : AppTheme.cardBackground.resolveFrom(context);
    final textColor = isMine ? CupertinoColors.white : CupertinoColors.label.resolveFrom(context);

    return GestureDetector(
      onLongPress: isMine ? onDelete : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTheme.space4),
        child: Row(
          mainAxisAlignment:
              isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
          children: [
            Flexible(
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.75,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTheme.space16,
                  vertical: AppTheme.space12,
                ),
                decoration: BoxDecoration(
                  color: bubbleColor,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(AppTheme.radiusLarge),
                    topRight: const Radius.circular(AppTheme.radiusLarge),
                    bottomLeft: Radius.circular(isMine ? AppTheme.radiusLarge : AppTheme.radiusSmall),
                    bottomRight: Radius.circular(isMine ? AppTheme.radiusSmall : AppTheme.radiusLarge),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!isMine)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppTheme.space4),
                        child: Text(
                          comment.author.displayName,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            color: AppTheme.primary.resolveFrom(context),
                          ),
                        ),
                      ),
                    Text(
                      comment.body,
                      style: TextStyle(color: textColor, fontSize: 15, height: 1.3),
                    ),
                    const SizedBox(height: AppTheme.space4),
                    Text(
                      DateFormat.MMMd().add_jm().format(comment.createdAt.toLocal()),
                      style: TextStyle(
                        fontSize: 10,
                        color: isMine
                            ? CupertinoColors.white.withValues(alpha: 0.7)
                            : AppTheme.textTertiary.resolveFrom(context),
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