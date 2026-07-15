import 'package:flutter/cupertino.dart';

import '../core/haptics.dart';
import '../models/models.dart';
import '../services/groups_service.dart';
import '../widgets/widgets.dart';
import 'create_group_screen.dart';
import 'group_dashboard_screen.dart';

/// Group list screen (PRD FR-16): all groups the signed-in user belongs to.
/// Tapping a group pushes [GroupDashboardScreen]. The "+" button presents
/// [CreateGroupScreen] as an iOS-style modal sheet — name + pick members
/// from your friends.
class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  List<Group>? _groups;
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Load groups. Shows full-screen spinner only on first load (when _groups is null).
  /// On refresh, the CupertinoSliverRefreshControl handles the spinner UI.
  Future<void> _load() async {
    // Only show full-screen spinner on the very first load (when _groups is null).
    // On refresh (when _groups already has data), the CupertinoSliverRefreshControl
    // shows its own spinner, so we don't touch _loading.
    if (_groups == null && mounted) setState(() => _loading = true);

    try {
      final groups = await GroupsService.myGroups();
      if (!mounted) return;
      setState(() {
        // Direct (friend-to-friend) groups are hidden here — reached from
        // the Friends tab instead, see backend/migrations/009_direct_groups.sql.
        _groups = groups.where((g) => !g.isDirect).toList();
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

  Future<void> _createGroup() async {
    AppHaptics.light();
    final created = await Navigator.of(context, rootNavigator: true).push<bool>(
      CupertinoPageRoute<bool>(
        fullscreenDialog: true,
        builder: (_) => const CreateGroupScreen(),
      ),
    );
    if (created == true && mounted) _load();
  }

  void _openGroup(Group group) {
    AppHaptics.light();
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => GroupDashboardScreen(
          groupId: group.id,
          groupName: group.groupName,
          currency: group.currency,
        ),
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
            largeTitle: const Text('Groups'),
            trailing: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: _createGroup,
              child: const Icon(CupertinoIcons.add_circled_solid),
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
                if (_loading && _groups == null) {
                  return const Padding(
                    padding: EdgeInsets.only(top: 60),
                    child: Center(child: CupertinoActivityIndicator()),
                  );
                }
                if (_error != null && _groups == null) {
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(child: Text('Couldn’t load groups: $_error')),
                  );
                }
                final groups = _groups ?? [];
                if (groups.isEmpty) {
                  return EmptyState(
                    icon: CupertinoIcons.person_3,
                    message:
                        'No groups yet.\nTap + to create one with your friends.',
                    actionLabel: 'New Group',
                    onAction: _createGroup,
                  );
                }
                return CupertinoListSection.insetGrouped(
                  children: [
                    for (final group in groups)
                      CupertinoListTile.notched(
                        leading: UserAvatar(
                          url: group.avatarUrl,
                          fallbackIcon: CupertinoIcons.person_3_fill,
                        ),
                        title: Text(group.groupName),
                        trailing: const CupertinoListTileChevron(),
                        onTap: () => _openGroup(group),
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
}
