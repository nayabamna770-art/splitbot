import 'package:decimal/decimal.dart';
import 'package:flutter/cupertino.dart';

import '../core/api_logger.dart';
import '../core/currency.dart';
import '../core/env.dart';
import '../core/haptics.dart';
import '../models/models.dart';
import '../services/balances_service.dart';
import '../services/groups_service.dart';
import '../services/realtime_service.dart';
import '../core/route_transition_mixin.dart';
import '../widgets/widgets.dart';
import 'add_expense_screen.dart';
import 'expenses_screen.dart';
import 'group_settings_screen.dart';
import 'settle_up_screen.dart';

/// Group dashboard (PRD FR-16): per-member net balances plus the simplified
/// debt graph ("A pays B 400") computed on read — never stored (root
/// ARCHITECTURE.md §4). Entry points to the expense list, add-expense, and
/// settle-up flows. Live-updates via Supabase realtime (PRD FR-17).
class GroupDashboardScreen extends StatefulWidget {
  const GroupDashboardScreen({
    super.key,
    required this.groupId,
    required this.groupName,
    this.currency = 'PKR',
    this.isDirect = false,
  });

  final String groupId;
  final String groupName;
  final String currency;

  /// True for a friend-to-friend "direct" group (Splitwise's non-group
  /// expenses) — hides group-management UI that doesn't make sense for an
  /// auto-created 2-person pairing (rename/currency/members/leave/delete).
  final bool isDirect;

  @override
  State<GroupDashboardScreen> createState() => _GroupDashboardScreenState();
}

class _GroupDashboardScreenState extends State<GroupDashboardScreen>
    with RouteTransitionMixin<GroupDashboardScreen> {
  (GroupBalances, List<AppUser>)? _data;
  (GroupBalances, List<AppUser>)? _pendingData;
  Object? _pendingError;
  bool _loading = true;
  Object? _error;
  GroupRealtimeSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _load();
    _sub = GroupRealtimeSubscription(widget.groupId, _load);
  }

  @override
  void onTransitionComplete() {
    if (mounted && (_pendingData != null || _pendingError != null)) {
      setState(() {
        if (_pendingData != null) {
          _data = _pendingData;
          _error = null;
        } else {
          _error = _pendingError;
        }
        _loading = false;
      });
      _pendingData = null;
      _pendingError = null;
    }
  }

  @override
  void dispose() {
    _sub?.dispose();
    super.dispose();
  }

  // Keeps the last-loaded balances visible during a refresh instead of
  // blanking the screen behind a second spinner on top of
  // CupertinoSliverRefreshControl's own one (see groups_screen.dart).
  Future<void> _load() async {
    if (_data == null && mounted) setState(() => _loading = true);
    try {
      final data = await ApiLogger.logParallelCalls(
        operation: 'Load group dashboard',
        calls: ['getBalances', 'members'],
        call: () => (
          BalancesService.getBalances(widget.groupId),
          GroupsService.members(widget.groupId),
        ).wait,
      );
      if (!mounted) return;

      if (!transitionCompleted) {
        _pendingData = data;
        _pendingError = null;
        return;
      }

      setState(() {
        _data = data;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      if (!transitionCompleted) {
        _pendingError = e;
        _pendingData = null;
        return;
      }

      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _openAddExpense() async {
    AppHaptics.light();
    // rootNavigator: true so the modal covers the tab bar too — pushing via
    // the tab's own nested Navigator (the default) leaves the tab bar
    // visible underneath, which doesn't read as a real iOS modal sheet.
    await Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => AddExpenseScreen(
          groupId: widget.groupId,
          currency: widget.currency,
        ),
      ),
    );
    _load();
  }

  void _openExpenses() {
    AppHaptics.light();
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => ExpensesScreen(
          groupId: widget.groupId,
          groupName: widget.groupName,
          currency: widget.currency,
        ),
      ),
    );
  }

  Future<void> _openSettings() async {
    AppHaptics.light();
    final groupGone = await Navigator.of(context, rootNavigator: true)
        .push<bool>(
          CupertinoPageRoute<bool>(
            fullscreenDialog: true,
            builder: (_) => GroupSettingsScreen(
              groupId: widget.groupId,
              groupName: widget.groupName,
            ),
          ),
        );
    if (!mounted) return;
    if (groupGone == true) {
      Navigator.of(context).pop();
      return;
    }
    _load();
  }

  Future<void> _settleSuggestion(SuggestedSettlement s) async {
    AppHaptics.light();
    await Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => SettleUpScreen(
          groupId: widget.groupId,
          currency: widget.currency,
          prefillDebtorId: s.debtorId,
          prefillCreditorId: s.creditorId,
          prefillAmount: s.amount,
        ),
      ),
    );
    // Don't rely solely on the realtime channel to catch this — explicit
    // reload guarantees the dashboard reflects what was just recorded.
    _load();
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
            largeTitle: Text(widget.groupName),
            trailing: widget.isDirect
                ? null
                : CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: _openSettings,
                    child: const Icon(CupertinoIcons.gear_alt),
                  ),
          ),
          CupertinoSliverRefreshControl(
            onRefresh: () async {
              AppHaptics.medium();
              await _load();
            },
          ),
          SliverToBoxAdapter(child: _buildBody(context)),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (!Env.isApiConfigured) {
      return EmptyState(
        icon: CupertinoIcons.wifi_slash,
        message:
            'Backend not configured yet.\nSee lib/core/env.dart (API_BASE_URL).',
      );
    }

    if (_loading && _data == null) {
      return const Padding(
        padding: EdgeInsets.only(top: 60),
        child: Center(child: CupertinoActivityIndicator()),
      );
    }
    if (_error != null && _data == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Center(child: Text('Couldn’t load balances: $_error')),
      );
    }

    final (balances, members) = _data!;
    final nameOf = {for (final m in members) m.id: m.displayName};

    return Column(
      children: [
        _actionsRow(context),
        const SizedBox(height: 8),
        if (balances.balances.isEmpty)
          EmptyState(
            icon: CupertinoIcons.money_dollar_circle,
            message: 'No expenses yet.\nTap Add Expense to log the first one.',
          )
        else ...[
          CupertinoListSection.insetGrouped(
            header: const Text('BALANCES'),
            children: [
              for (final entry in balances.balances.entries)
                CupertinoListTile.notched(
                  title: Text(nameOf[entry.key] ?? entry.key),
                  trailing: _AmountText(entry.value, currency: widget.currency),
                ),
            ],
          ),
          if (balances.suggestedSettlements.isNotEmpty)
            CupertinoListSection.insetGrouped(
              header: const Text('SUGGESTED SETTLEMENTS'),
              children: [
                for (final s in balances.suggestedSettlements)
                  CupertinoListTile.notched(
                    title: Text(
                      '${nameOf[s.debtorId] ?? s.debtorId} → ${nameOf[s.creditorId] ?? s.creditorId}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _AmountText(
                          s.amount,
                          currency: widget.currency,
                          alwaysNeutral: true,
                        ),
                        const SizedBox(width: 8),
                        CupertinoButton(
                          padding: EdgeInsets.zero,
                          onPressed: () => _settleSuggestion(s),
                          child: const Text('Settle'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ],
    );
  }

  Widget _actionsRow(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: CupertinoButton.filled(
              onPressed: _openAddExpense,
              child: const Text('Add Expense'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: CupertinoButton(
              color: CupertinoColors.secondarySystemFill,
              onPressed: _openExpenses,
              child: const Text('Expenses'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Signed money amount: green if positive (owed to them), red if negative
/// (they owe), default label color for zero — per DESIGN.md's BalanceTile.
class _AmountText extends StatelessWidget {
  const _AmountText(
    this.amount, {
    required this.currency,
    this.alwaysNeutral = false,
  });

  final Decimal amount;
  final String currency;
  final bool alwaysNeutral;

  @override
  Widget build(BuildContext context) {
    final Color color;
    if (alwaysNeutral || amount == Decimal.zero) {
      color = CupertinoColors.label.resolveFrom(context);
    } else if (amount > Decimal.zero) {
      color = CupertinoColors.systemGreen.resolveFrom(context);
    } else {
      color = CupertinoColors.systemRed.resolveFrom(context);
    }
    return Text(
      formatMoney(amount, currency),
      style: TextStyle(color: color, fontWeight: FontWeight.w600),
    );
  }
}
