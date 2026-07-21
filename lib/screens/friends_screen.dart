import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter/cupertino.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/balances_service.dart';
import '../services/friends_service.dart';
import '../services/groups_service.dart';
import '../services/user_service.dart';
import '../widgets/ui_helpers.dart';
import '../widgets/widgets.dart';
import 'group_dashboard_screen.dart';

/// Friends screen — redesigned with polished friend rows, balance chips,
/// and a vibrant friend-request section.
class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

typedef _FriendsData = (
  List<FriendRequest>,
  List<FriendRequest>,
  List<FriendRequest>,
  Map<String, Decimal>,
);

class _FriendsScreenState extends State<FriendsScreen> {
  _FriendsData? _data;
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_data == null && mounted) setState(() => _loading = true);
    try {
      final data = await _fetch();
      if (!mounted) return;
      setState(() {
        _data = data;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<_FriendsData> _fetch() async {
    final results = await (
      FriendsService.friends(),
      FriendsService.incomingRequests(),
      FriendsService.outgoingRequests(),
    ).wait;
    var balances = <String, Decimal>{};
    final myId = await UserService.currentPublicUserId();
    if (myId != null) {
      try {
        balances = (await BalancesService.getFriendBalances(myId)).balances;
      } catch (_) {}
    }
    return (results.$1, results.$2, results.$3, balances);
  }

  Future<void> _openAddFriend() async {
    AppHaptics.light();
    final sent = await Navigator.of(context, rootNavigator: true).push<bool>(
      CupertinoPageRoute<bool>(
        fullscreenDialog: true,
        builder: (_) => const _AddFriendScreen(),
      ),
    );
    if (sent == true) unawaited(_load());
  }

  Future<void> _respond(FriendRequest request, bool accept) async {
    AppHaptics.light();
    try {
      if (accept) {
        await FriendsService.acceptRequest(request.id);
      } else {
        await FriendsService.declineRequest(request.id);
      }
      unawaited(_load());
    } catch (e) {
      if (mounted) _showError(context, e);
    }
  }

  final Set<String> _pendingDeletions = {};

  Future<void> _removeOrCancelOptimistically(FriendRequest request) async {
    setState(() {
      _pendingDeletions.add(request.id);
    });
    try {
      await FriendsService.removeOrCancel(request.id);
      AppHaptics.medium();
    } catch (e) {
      AppHaptics.error();
      setState(() {
        _pendingDeletions.remove(request.id);
      });
      if (mounted) _showError(context, e);
    }
  }

  Future<void> _removeOrCancel(FriendRequest request) async {
    try {
      await FriendsService.removeOrCancel(request.id);
      unawaited(_load());
    } catch (e) {
      if (mounted) _showError(context, e);
    }
  }

  static void _showError(BuildContext context, Object e) {
    showCupertinoDialog<void>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Something went wrong'),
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

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: AppTheme.scaffoldBackground(context),
      child: CustomScrollView(
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: const Text('Friends'),
            trailing: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: _openAddFriend,
              child: Semantics(
                label: 'Add friend',
                button: true,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor(context).withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    CupertinoIcons.person_badge_plus,
                    color: AppTheme.primaryColor(context),
                    size: 18,
                  ),
                ),
              ),
            ),
          ),
          CupertinoSliverRefreshControl(
            onRefresh: () async {
              AppHaptics.medium();
              await _load();
            },
          ),
          SliverToBoxAdapter(
            child: Builder(
              builder: (context) {
                if (_loading && _data == null) {
                  return const Padding(
                    padding: EdgeInsets.only(top: 80),
                    child: Center(
                      child: CupertinoActivityIndicator(radius: 14),
                    ),
                  );
                }
                if (_error != null && _data == null) {
                  return EmptyState(
                    icon: CupertinoIcons.exclamationmark_triangle,
                    title: 'Couldn\u2019t load friends',
                    message: 'Check your connection and try again.',
                    actionLabel: 'Retry',
                    onAction: _load,
                  );
                }
                final (allFriends, allIncoming, allOutgoing, balances) =
                    _data!;
                final friends = allFriends
                    .where((r) => !_pendingDeletions.contains(r.id))
                    .toList();
                final incoming = allIncoming
                    .where((r) => !_pendingDeletions.contains(r.id))
                    .toList();
                final outgoing = allOutgoing
                    .where((r) => !_pendingDeletions.contains(r.id))
                    .toList();

                if (friends.isEmpty &&
                    incoming.isEmpty &&
                    outgoing.isEmpty) {
                  return EmptyState(
                    icon: CupertinoIcons.person_2,
                    title: 'No friends yet',
                    message:
                        'Search by email or phone to send a request.',
                    actionLabel: 'Add Friend',
                    onAction: _openAddFriend,
                  );
                }

                return Column(
                  children: [
                    const SizedBox(height: AppTheme.space8),

                    // ── Incoming requests ─────────────────────────────────
                    if (incoming.isNotEmpty)
                      SectionCard(
                        header: 'REQUESTS',
                        padding: const EdgeInsets.symmetric(
                            vertical: AppTheme.space4),
                        child: Column(
                          children: [
                            for (var i = 0; i < incoming.length; i++) ...[
                              _FriendRequestRow(
                                request: incoming[i],
                                onAccept: () => _respond(incoming[i], true),
                                onDecline: () =>
                                    _respond(incoming[i], false),
                              ),
                              if (i < incoming.length - 1)
                                const CupertinoSeparator(indent: 52),
                            ],
                          ],
                        ),
                      ),

                    // ── Outgoing requests ─────────────────────────────────
                    if (outgoing.isNotEmpty)
                      SectionCard(
                        header: 'SENT',
                        padding: const EdgeInsets.symmetric(
                            vertical: AppTheme.space4),
                        child: Column(
                          children: [
                            for (var i = 0; i < outgoing.length; i++) ...[
                              _OutgoingRequestRow(
                                request: outgoing[i],
                                onCancel: () =>
                                    _removeOrCancel(outgoing[i]),
                              ),
                              if (i < outgoing.length - 1)
                                const CupertinoSeparator(indent: 52),
                            ],
                          ],
                        ),
                      ),

                    // ── Friends list ──────────────────────────────────────
                    if (friends.isNotEmpty)
                      SectionCard(
                        header: 'FRIENDS',
                        padding: const EdgeInsets.symmetric(
                            vertical: AppTheme.space4),
                        child: Column(
                          children: [
                            for (var i = 0; i < friends.length; i++)
                              Dismissible(
                                key: Key(friends[i].id),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(
                                    right: AppTheme.space20,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.dangerColor(context),
                                    borderRadius: BorderRadius.circular(
                                        AppTheme.radiusMedium),
                                  ),
                                  child: const Icon(
                                    CupertinoIcons.delete,
                                    color: CupertinoColors.white,
                                  ),
                                ),
                                confirmDismiss: (_) async {
                                  AppHaptics.light();
                                  await _removeOrCancelOptimistically(
                                      friends[i]);
                                  return true;
                                },
                                child: GestureDetector(
                                  onLongPress: () =>
                                      _confirmRemove(friends[i]),
                                  child: _FriendRow(
                                    request: friends[i],
                                    balanceLabel: _balanceLabel(
                                      context,
                                      balances[friends[i].otherUser.id],
                                    ),
                                    onTap: () =>
                                        _openFriend(friends[i].otherUser),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),

                    const SizedBox(height: AppTheme.space8),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _balanceLabel(BuildContext context, Decimal? amount) {
    if (amount == null || amount == Decimal.zero) {
      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.space8,
          vertical: 3,
        ),
        decoration: BoxDecoration(
          color: AppTheme.textTertiary
              .resolveFrom(context)
              .withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        ),
        child: Text(
          'Settled',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppTheme.textTertiary.resolveFrom(context),
          ),
        ),
      );
    }
    final owesYou = amount > Decimal.zero;
    final tint = owesYou
        ? AppTheme.successColor(context)
        : AppTheme.dangerColor(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          owesYou ? 'owes you' : 'you owe',
          style: TextStyle(
            fontSize: 11,
            color: AppTheme.textTertiary.resolveFrom(context),
          ),
        ),
        Text(
          amount.abs().toStringAsFixed(2),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: tint,
          ),
        ),
      ],
    );
  }

  Future<void> _openFriend(AppUser friend) async {
    AppHaptics.light();
    showCupertinoDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CupertinoActivityIndicator()),
    );
    try {
      final group = await GroupsService.getOrCreateDirectGroup(friend.id);
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      Navigator.of(context).push(
        CupertinoPageRoute<void>(
          builder: (_) => GroupDashboardScreen(
            groupId: group.id,
            groupName: friend.displayName,
            currency: group.currency,
            isDirect: true,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      _showError(context, e);
    }
  }

  Future<void> _confirmRemove(FriendRequest r) async {
    AppHaptics.light();
    final confirmed = await showCupertinoModalPopup<bool>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text('Remove ${r.otherUser.displayName} as a friend?'),
        message: const Text(
          'They\u2019ll be removed from any groups you both share the next time membership changes.',
        ),
        actions: [
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (confirmed == true) {
      AppHaptics.medium();
      _removeOrCancelOptimistically(r);
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _FriendRequestRow — incoming request with Accept / Decline
// ─────────────────────────────────────────────────────────────────────────────
class _FriendRequestRow extends StatelessWidget {
  const _FriendRequestRow({
    required this.request,
    required this.onAccept,
    required this.onDecline,
  });

  final FriendRequest request;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final tint = AppTheme.primaryColor(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.space16,
        vertical: AppTheme.space10,
      ),
      child: Row(
        children: [
          UserAvatar(
            url: request.otherUser.avatarUrl,
            name: request.otherUser.displayName,
            size: 40,
          ),
          const SizedBox(width: AppTheme.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(request.otherUser.displayName,
                    style: AppTheme.bodyEmphasized),
                Text(
                  request.otherUser.email ?? '',
                  style: AppTheme.caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          // Decline button
          GestureDetector(
            onTap: onDecline,
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppTheme.dangerColor(context).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                CupertinoIcons.xmark,
                size: 15,
                color: AppTheme.dangerColor(context),
              ),
            ),
          ),
          const SizedBox(width: AppTheme.space8),
          // Accept button
          GestureDetector(
            onTap: onAccept,
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                gradient: AppTheme.primaryGradient(context),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: tint.withValues(alpha: 0.35),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                CupertinoIcons.checkmark,
                size: 15,
                color: CupertinoColors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

extension _Sp10 on AppTheme {
  static const double space10 = 10;
}

// ─────────────────────────────────────────────────────────────────────────────
// _OutgoingRequestRow — sent request with Cancel
// ─────────────────────────────────────────────────────────────────────────────
class _OutgoingRequestRow extends StatelessWidget {
  const _OutgoingRequestRow({
    required this.request,
    required this.onCancel,
  });

  final FriendRequest request;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.space16,
        vertical: AppTheme.space10,
      ),
      child: SizedBox(
        height: AppTheme.minTapTarget,
        child: Row(
          children: [
            UserAvatar(
              url: request.otherUser.avatarUrl,
              name: request.otherUser.displayName,
              size: 40,
            ),
            const SizedBox(width: AppTheme.space12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(request.otherUser.displayName,
                      style: AppTheme.bodyEmphasized),
                  Container(
                    margin: const EdgeInsets.only(top: 3),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.warning
                          .resolveFrom(context)
                          .withValues(alpha: 0.14),
                      borderRadius:
                          BorderRadius.circular(AppTheme.radiusPill),
                    ),
                    child: Text(
                      'Pending',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.warning.resolveFrom(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: haptic(onCancel),
              child: Text(
                'Cancel',
                style: TextStyle(
                  color: AppTheme.dangerColor(context),
                  fontWeight: FontWeight.w500,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _FriendRow — friend list row with balance chip
// ─────────────────────────────────────────────────────────────────────────────
class _FriendRow extends StatelessWidget {
  const _FriendRow({
    required this.request,
    required this.balanceLabel,
    required this.onTap,
  });

  final FriendRequest request;
  final Widget balanceLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.space16,
        vertical: AppTheme.space10,
      ),
      onPressed: onTap,
      child: SizedBox(
        height: 52,
        child: Row(
          children: [
            UserAvatar(
              url: request.otherUser.avatarUrl,
              name: request.otherUser.displayName,
              size: 42,
            ),
            const SizedBox(width: AppTheme.space12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(request.otherUser.displayName,
                      style: AppTheme.bodyEmphasized),
                  Text(
                    request.otherUser.email ?? '',
                    style: AppTheme.caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            balanceLabel,
            const SizedBox(width: AppTheme.space8),
            Icon(
              CupertinoIcons.chevron_right,
              size: 14,
              color: AppTheme.textTertiary.resolveFrom(context),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _AddFriendScreen
// ─────────────────────────────────────────────────────────────────────────────
class _AddFriendScreen extends StatefulWidget {
  const _AddFriendScreen();

  @override
  State<_AddFriendScreen> createState() => _AddFriendScreenState();
}

class _AddFriendScreenState extends State<_AddFriendScreen> {
  final _controller = TextEditingController();
  Future<List<AppUser>>? _results;
  final _sentTo = <String>{};

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _search(String query) {
    setState(() {
      _results = FriendsService.searchUsers(query);
    });
  }

  Future<void> _send(AppUser user) async {
    AppHaptics.light();
    try {
      await FriendsService.sendRequest(user.id);
      if (mounted) setState(() => _sentTo.add(user.id));
    } catch (e) {
      if (mounted) {
        await showCupertinoDialog<void>(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: const Text('Couldn\u2019t send request'),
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
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: AppTheme.scaffoldBackground(context),
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Add Friend'),
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: haptic(
            () => Navigator.of(context).pop(_sentTo.isNotEmpty),
          ),
          child: const Text('Cancel'),
        ),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: haptic(
            () => Navigator.of(context).pop(_sentTo.isNotEmpty),
          ),
          child: Text(
            'Done',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: AppTheme.primaryColor(context),
            ),
          ),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppTheme.space16),
              child: CupertinoSearchTextField(
                controller: _controller,
                placeholder: 'Search by email or phone',
                autofocus: true,
                onChanged: _search,
                onSubmitted: _search,
              ),
            ),
            Expanded(
              child: _results == null
                  ? const EmptyState(
                      icon: CupertinoIcons.search,
                      message:
                          'Type an email or phone number to find someone.',
                    )
                  : FutureBuilder<List<AppUser>>(
                      future: _results,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState !=
                            ConnectionState.done) {
                          return const Center(
                            child: CupertinoActivityIndicator(),
                          );
                        }
                        final results = snapshot.data ?? [];
                        if (results.isEmpty) {
                          return const EmptyState(
                            icon: CupertinoIcons.person_badge_minus,
                            message: 'No matches.',
                          );
                        }
                        return ListView(
                          children: [
                            SectionCard(
                              padding: const EdgeInsets.symmetric(
                                vertical: AppTheme.space4,
                              ),
                              child: Column(
                                children: [
                                  for (var i = 0;
                                      i < results.length;
                                      i++) ...[
                                    _SearchResultRow(
                                      user: results[i],
                                      sent: _sentTo.contains(
                                          results[i].id),
                                      onAdd: () => _send(results[i]),
                                    ),
                                    if (i < results.length - 1)
                                      const CupertinoSeparator(indent: 52),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchResultRow extends StatelessWidget {
  const _SearchResultRow({
    required this.user,
    required this.sent,
    required this.onAdd,
  });

  final AppUser user;
  final bool sent;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final tint = AppTheme.primaryColor(context);
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.space16,
        vertical: AppTheme.space10,
      ),
      onPressed: sent ? null : onAdd,
      child: SizedBox(
        height: AppTheme.minTapTarget,
        child: Row(
          children: [
            UserAvatar(
              url: user.avatarUrl,
              name: user.displayName,
              size: 40,
            ),
            const SizedBox(width: AppTheme.space12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(user.displayName, style: AppTheme.bodyEmphasized),
                  Text(
                    user.email ?? user.whatsappPhone ?? '',
                    style: AppTheme.caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (sent)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    CupertinoIcons.checkmark_circle_fill,
                    size: 18,
                    color: AppTheme.successColor(context),
                  ),
                  const SizedBox(width: AppTheme.space4),
                  Text(
                    'Sent',
                    style: TextStyle(
                      color: AppTheme.successColor(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTheme.space12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                ),
                child: Text(
                  'Add',
                  style: TextStyle(
                    color: tint,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
