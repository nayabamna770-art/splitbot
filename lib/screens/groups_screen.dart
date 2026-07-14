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
  Future<List<Group>>? _groups;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _groups = GroupsService.myGroups();
    });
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
      backgroundColor: CupertinoColors.systemGroupedBackground.resolveFrom(context),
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
              _load();
              await _groups;
            },
          ),
          SliverToBoxAdapter(
            child: FutureBuilder<List<Group>>(
              future: _groups,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.only(top: 60),
                    child: Center(child: CupertinoActivityIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(child: Text('Couldn’t load groups: ${snapshot.error}')),
                  );
                }
                final groups = snapshot.data ?? [];
                if (groups.isEmpty) {
                  return EmptyState(
                    icon: CupertinoIcons.person_3,
                    message: 'No groups yet.\nTap + to create one with your friends.',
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
