import 'package:flutter/cupertino.dart';
import 'package:intl/intl.dart';

import '../core/category_icons.dart';
import '../core/currency.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/activity_service.dart';
import '../services/groups_service.dart';
import '../services/user_service.dart';
import '../widgets/widgets.dart';
import 'group_dashboard_screen.dart';

/// Activity tab — redesigned with a per-date-grouped feed, rich icon tiles,
/// and a compact summary header.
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
      backgroundColor: AppTheme.scaffoldBackground(context),
      child: CustomScrollView(
        slivers: [
          const CupertinoSliverNavigationBar(
            largeTitle: Text('Activity'),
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
                        child: CupertinoActivityIndicator(radius: 14)),
                  );
                }
                if (_error != null && _data == null) {
                  return EmptyState(
                    icon: CupertinoIcons.exclamationmark_triangle,
                    title: 'Couldn\u2019t load activity',
                    message: 'Check your connection and try again.',
                    actionLabel: 'Retry',
                    onAction: _load,
                  );
                }
                final (items, groups) = _data!;
                if (items.isEmpty) {
                  return const EmptyState(
                    icon: CupertinoIcons.bolt_circle,
                    title: 'No activity yet',
                    message:
                        'Expenses and settlements will show up here.',
                  );
                }

                // Group items by date
                final byDate = <String, List<ActivityItem>>{};
                for (final item in items) {
                  final key = DateFormat.yMMMMd()
                      .format(item.createdAt.toLocal());
                  byDate.putIfAbsent(key, () => []).add(item);
                }

                return Column(
                  children: [
                    const SizedBox(height: AppTheme.space8),
                    for (final entry in byDate.entries)
                      SectionCard(
                        header: entry.key.toUpperCase(),
                        padding:
                            const EdgeInsets.symmetric(vertical: AppTheme.space4),
                        child: Column(
                          children: [
                            for (var i = 0;
                                i < entry.value.length;
                                i++) ...[
                              _ActivityRow(
                                item: entry.value[i],
                                onTap: () => _openGroup(
                                    entry.value[i].groupId, groups),
                              ),
                              if (i < entry.value.length - 1)
                                const CupertinoSeparator(indent: 68),
                            ],
                          ],
                        ),
                      ),
                    const SizedBox(height: AppTheme.space16),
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

// ─────────────────────────────────────────────────────────────────────────────
// _ActivityRow — rich activity feed item
// ─────────────────────────────────────────────────────────────────────────────
class _ActivityRow extends StatefulWidget {
  const _ActivityRow({required this.item, required this.onTap});

  final ActivityItem item;
  final VoidCallback onTap;

  @override
  State<_ActivityRow> createState() => _ActivityRowState();
}

class _ActivityRowState extends State<_ActivityRow> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isSettlement = widget.item.type == 'settlement';
    final tint = isSettlement
        ? AppTheme.successColor(context)
        : AppTheme.primaryColor(context);

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedOpacity(
        opacity: _pressed ? 0.70 : 1.0,
        duration: AppTheme.durationInstant,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.space16,
            vertical: AppTheme.space12,
          ),
          child: Row(
            children: [
              // ── Icon tile ────────────────────────────────────────────
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                ),
                child: Icon(
                  isSettlement
                      ? CupertinoIcons.checkmark_seal_fill
                      : iconForCategory(widget.item.category),
                  size: 22,
                  color: tint,
                ),
              ),

              const SizedBox(width: AppTheme.space12),

              // ── Description ─────────────────────────────────────────
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isSettlement
                          ? 'Settlement in ${widget.item.groupName}'
                          : widget.item.description ?? 'Expense',
                      style: AppTheme.bodyEmphasized.copyWith(fontSize: 15),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        // Group chip
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor(context)
                                .withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(
                                AppTheme.radiusPill),
                          ),
                          child: Text(
                            widget.item.groupName,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.primaryColor(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppTheme.space4),
                        Text(
                          DateFormat.jm().format(
                              widget.item.createdAt.toLocal()),
                          style: AppTheme.caption2,
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: AppTheme.space8),

              // ── Amount ───────────────────────────────────────────────
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatMoney(widget.item.amount, widget.item.currency),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: isSettlement
                          ? AppTheme.successColor(context)
                          : CupertinoColors.label.resolveFrom(context),
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),

              const SizedBox(width: AppTheme.space4),
              Icon(
                CupertinoIcons.chevron_right,
                size: 14,
                color: AppTheme.textTertiary.resolveFrom(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}