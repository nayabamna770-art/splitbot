import 'package:flutter/cupertino.dart';

import '../models/models.dart';
import '../services/groups_service.dart';
import 'group_dashboard_screen.dart';

/// Group list screen (PRD FR-16): all groups the signed-in user belongs to.
/// Tapping a group pushes [GroupDashboardScreen]. The "+" button creates a
/// new group (name only — currency defaults server-side to PKR).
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
    final controller = TextEditingController();
    final name = await showCupertinoDialog<String>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('New Group'),
        content: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: CupertinoTextField(
            controller: controller,
            placeholder: 'Group name',
            autofocus: true,
            onSubmitted: (v) => Navigator.of(context).pop(v),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty || !mounted) return;

    try {
      await GroupsService.createGroup(name.trim());
      if (mounted) _load();
    } catch (e) {
      if (mounted) {
        await showCupertinoDialog<void>(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: const Text('Couldn’t create group'),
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
          CupertinoSliverRefreshControl(onRefresh: () async => _load()),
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
                  return const Padding(
                    padding: EdgeInsets.only(top: 60),
                    child: Center(
                      child: Text(
                        'No groups yet.\nTap + to create one.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                return CupertinoListSection.insetGrouped(
                  children: [
                    for (final group in groups)
                      CupertinoListTile.notched(
                        title: Text(group.groupName),
                        trailing: const CupertinoListTileChevron(),
                        onTap: () => Navigator.of(context).push(
                          CupertinoPageRoute<void>(
                            builder: (_) => GroupDashboardScreen(
                              groupId: group.id,
                              groupName: group.groupName,
                            ),
                          ),
                        ),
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
