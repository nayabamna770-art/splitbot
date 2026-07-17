import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter/cupertino.dart';

import '../core/haptics.dart';
import '../models/models.dart';
import '../services/balances_service.dart';
import '../services/friends_service.dart';
import '../services/groups_service.dart';
import '../services/user_service.dart';
import '../widgets/widgets.dart';
import 'group_dashboard_screen.dart';

/// Friends (PRD scope extension, 2026-07-14 — owner wants a Splitwise-style
/// friend-request system instead of open/UUID-based group joining): your
/// accepted friends, incoming requests to accept/decline, outgoing requests
/// you can cancel, and a search sheet to send new requests by email/phone.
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

  // Keeps the last-loaded lists visible during a refresh instead of
  // blanking the screen behind a second spinner on top of
  // CupertinoSliverRefreshControl's own one (see groups_screen.dart).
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
      } catch (_) {
        // Balances are supplementary — friend list still renders without them.
      }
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
      backgroundColor: CupertinoColors.systemGroupedBackground.resolveFrom(
        context,
      ),
      child: CustomScrollView(
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: const Text('Friends'),
            trailing: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: _openAddFriend,
              child: const Icon(CupertinoIcons.person_add_solid),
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
                    padding: EdgeInsets.only(top: 60),
                    child: Center(child: CupertinoActivityIndicator()),
                  );
                }
                if (_error != null && _data == null) {
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Text('Couldn’t load friends: $_error'),
                    ),
                  );
                }
                final (allFriends, allIncoming, allOutgoing, balances) = _data!;
                final friends = allFriends.where((r) => !_pendingDeletions.contains(r.id)).toList();
                final incoming = allIncoming.where((r) => !_pendingDeletions.contains(r.id)).toList();
                final outgoing = allOutgoing.where((r) => !_pendingDeletions.contains(r.id)).toList();

                if (friends.isEmpty && incoming.isEmpty && outgoing.isEmpty) {
                  return EmptyState(
                    icon: CupertinoIcons.person_2,
                    message:
                        'No friends yet.\nSearch by email or phone to send a request.',
                    actionLabel: 'Add Friend',
                    onAction: _openAddFriend,
                  );
                }

                return Column(
                  children: [
                    if (incoming.isNotEmpty)
                      CupertinoListSection.insetGrouped(
                        header: const Text('REQUESTS'),
                        children: [
                          for (final r in incoming)
                            CupertinoListTile.notched(
                              leading: UserAvatar(url: r.otherUser.avatarUrl),
                              title: Text(r.otherUser.displayName),
                              subtitle: Text(r.otherUser.email ?? ''),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CupertinoButton(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    onPressed: () => _respond(r, true),
                                    child: const Text('Accept'),
                                  ),
                                  CupertinoButton(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    onPressed: () => _respond(r, false),
                                    child: Text(
                                      'Decline',
                                      style: TextStyle(
                                        color: CupertinoColors.systemRed
                                            .resolveFrom(context),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    if (outgoing.isNotEmpty)
                      CupertinoListSection.insetGrouped(
                        header: const Text('SENT'),
                        children: [
                          for (final r in outgoing)
                            CupertinoListTile.notched(
                              leading: UserAvatar(url: r.otherUser.avatarUrl),
                              title: Text(r.otherUser.displayName),
                              subtitle: const Text('Pending'),
                              trailing: CupertinoButton(
                                padding: EdgeInsets.zero,
                                onPressed: haptic(() => _removeOrCancel(r)),
                                child: const Text('Cancel'),
                              ),
                            ),
                        ],
                      ),
                    if (friends.isNotEmpty)
                      CupertinoListSection.insetGrouped(
                        header: const Text('FRIENDS'),
                        children: [
                          for (final r in friends)
                            Dismissible(
                              key: Key(r.id),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 20),
                                color: CupertinoColors.destructiveRed,
                                child: const Icon(
                                  CupertinoIcons.delete,
                                  color: CupertinoColors.white,
                                ),
                              ),
                              confirmDismiss: (_) async {
                                AppHaptics.light();
                                await _removeOrCancelOptimistically(r);
                                return true;
                              },
                              child: GestureDetector(
                                onLongPress: () => _confirmRemove(r),
                                child: CupertinoListTile.notched(
                                  leading: UserAvatar(url: r.otherUser.avatarUrl),
                                  title: Text(r.otherUser.displayName),
                                  subtitle: Text(r.otherUser.email ?? ''),
                                  additionalInfo: _balanceLabel(
                                    context,
                                    balances[r.otherUser.id],
                                  ),
                                  trailing: const CupertinoListTileChevron(),
                                  onTap: () => _openFriend(r.otherUser),
                                ),
                              ),
                            ),
                        ],
                      ),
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
      return Text(
        'settled up',
        style: TextStyle(
          fontSize: 13,
          color: CupertinoColors.tertiaryLabel.resolveFrom(context),
        ),
      );
    }
    final owesYou = amount > Decimal.zero;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          owesYou ? 'owes you' : 'you owe',
          style: TextStyle(
            fontSize: 11,
            color: CupertinoColors.tertiaryLabel.resolveFrom(context),
          ),
        ),
        Text(
          amount.abs().toStringAsFixed(2),
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: owesYou
                ? CupertinoColors.systemGreen.resolveFrom(context)
                : CupertinoColors.systemRed.resolveFrom(context),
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
      Navigator.of(context, rootNavigator: true).pop(); // dismiss the spinner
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
      Navigator.of(context, rootNavigator: true).pop(); // dismiss the spinner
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
          'They’ll be removed from any groups you both share the next time membership changes — existing shared groups are unaffected.',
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
            title: const Text('Couldn’t send request'),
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
      backgroundColor: CupertinoColors.systemGroupedBackground.resolveFrom(
        context,
      ),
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
          child: const Text('Done'),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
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
                  ? EmptyState(
                      icon: CupertinoIcons.search,
                      message: 'Type an email or phone number to find someone.',
                    )
                  : FutureBuilder<List<AppUser>>(
                      future: _results,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const Center(
                            child: CupertinoActivityIndicator(),
                          );
                        }
                        final results = snapshot.data ?? [];
                        if (results.isEmpty) {
                          return EmptyState(
                            icon: CupertinoIcons.person_badge_minus,
                            message: 'No matches.',
                          );
                        }
                        return ListView(
                          children: [
                            CupertinoListSection.insetGrouped(
                              children: [
                                for (final u in results)
                                  CupertinoListTile.notched(
                                    title: Text(u.displayName),
                                    subtitle: Text(
                                      u.email ?? u.whatsappPhone ?? '',
                                    ),
                                    trailing: _sentTo.contains(u.id)
                                        ? const Text('Sent')
                                        : CupertinoButton(
                                            padding: EdgeInsets.zero,
                                            onPressed: () => _send(u),
                                            child: const Text('Add'),
                                          ),
                                  ),
                              ],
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
