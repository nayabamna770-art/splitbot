import 'package:flutter/cupertino.dart';
import 'package:intl/intl.dart';

import '../core/category_icons.dart';
import '../core/currency.dart';
import '../core/haptics.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/groups_service.dart';
import '../services/user_service.dart';
import '../widgets/widgets.dart';
import 'group_dashboard_screen.dart';

/// Activity tab: a single chronological feed of every expense and
/// settlement across all of the signed-in user's groups (GET /activity).
class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  Future<(List<ActivityItem>, List<Group>)>? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    if (!mounted) return;
    setState(() {
      _data = _fetch();
    });
  }

  Future<(List<ActivityItem>, List<Group>)> _fetch() async {
    final myId = await UserService.currentPublicUserId();
    if (myId == null) return (const <ActivityItem>[], const <Group>[]);
    final results = await (ApiService.getActivity(myId), GroupsService.myGroups()).wait;
    return results;
  }

  void _openGroup(String groupId, List<Group> groups) {
    AppHaptics.light();
    Group? group;
    for (final g in groups) {
      if (g.id == groupId) {
        group = g;
        break;
      }
    }
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => GroupDashboardScreen(
          groupId: groupId,
          groupName: group?.groupName ?? 'Group',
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
          const CupertinoSliverNavigationBar(largeTitle: Text('Activity')),
          CupertinoSliverRefreshControl(
            onRefresh: () async {
              AppHaptics.medium();
              _load();
              await _data;
            },
          ),
          SliverToBoxAdapter(
            child: FutureBuilder<(List<ActivityItem>, List<Group>)>(
              future: _data,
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
                    child: Center(child: Text('Couldn’t load activity: ${snapshot.error}')),
                  );
                }
                final (items, groups) = snapshot.data!;
                if (items.isEmpty) {
                  return EmptyState(
                    icon: CupertinoIcons.list_bullet,
                    message: 'No activity yet.\nExpenses and settlements will show up here.',
                  );
                }
                return CupertinoListSection.insetGrouped(
                  children: [
                    for (final item in items)
                      CupertinoListTile.notched(
                        leading: Icon(
                          item.type == 'settlement'
                              ? CupertinoIcons.checkmark_seal_fill
                              : iconForCategory(item.category),
                          color: item.type == 'settlement'
                              ? CupertinoColors.systemGreen.resolveFrom(context)
                              : CupertinoColors.activeBlue.resolveFrom(context),
                        ),
                        title: Text(
                          item.type == 'settlement'
                              ? 'Settlement in ${item.groupName}'
                              : item.description ?? 'Expense',
                        ),
                        subtitle: Text(
                          '${item.groupName} · ${DateFormat.yMMMd().add_jm().format(item.createdAt.toLocal())}',
                        ),
                        additionalInfo: Text(formatMoney(item.amount, item.currency)),
                        trailing: const CupertinoListTileChevron(),
                        onTap: () => _openGroup(item.groupId, groups),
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
