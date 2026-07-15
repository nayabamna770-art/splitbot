import 'package:flutter/cupertino.dart';
import 'package:intl/intl.dart';

import '../core/category_icons.dart';
import '../core/currency.dart';
import '../core/haptics.dart';
import '../models/models.dart';
import '../services/activity_service.dart';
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
  (List<ActivityItem>, List<Group>)? _data;
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // Keeps the last-loaded feed visible during a refresh instead of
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

  Future<(List<ActivityItem>, List<Group>)> _fetch() async {
    final myId = await UserService.currentPublicUserId();
    if (myId == null) return (const <ActivityItem>[], const <Group>[]);
    final results = await (
      ActivityService.getActivity(myId),
      GroupsService.myGroups(),
    ).wait;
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
      backgroundColor: CupertinoColors.systemGroupedBackground.resolveFrom(
        context,
      ),
      child: CustomScrollView(
        slivers: [
          const CupertinoSliverNavigationBar(largeTitle: Text('Activity')),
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
                      child: Text('Couldn’t load activity: $_error'),
                    ),
                  );
                }
                final (items, groups) = _data!;
                if (items.isEmpty) {
                  return EmptyState(
                    icon: CupertinoIcons.list_bullet,
                    message:
                        'No activity yet.\nExpenses and settlements will show up here.',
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
                        additionalInfo: Text(
                          formatMoney(item.amount, item.currency),
                        ),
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
