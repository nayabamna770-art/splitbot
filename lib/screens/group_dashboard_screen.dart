import 'package:decimal/decimal.dart';
import 'package:flutter/cupertino.dart';

import '../core/api_logger.dart';
import '../core/currency.dart';
import '../core/env.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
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

/// Group dashboard — redesigned with a hero balance summary card, richer
/// member balance rows, and a striking suggested-settlements section.
///
/// HIG compliance: large title nav bar, 44pt tap targets, semantic labels,
/// system dynamic colors, CupertinoSliverRefreshControl.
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
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: AppTheme.scaffoldBackground(context),
      child: CustomScrollView(
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: Text(widget.groupName),
            trailing: widget.isDirect
                ? null
                : CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: _openSettings,
                    child: Semantics(
                      label: 'Group settings',
                      button: true,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor(context).withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          CupertinoIcons.gear_alt,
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
          SliverToBoxAdapter(child: _buildBody(context)),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (!Env.isApiConfigured) {
      return const EmptyState(
        icon: CupertinoIcons.wifi_slash,
        title: 'Backend not configured',
        message: 'See lib/core/env.dart (API_BASE_URL).',
      );
    }

    if (_loading && _data == null) {
      return const Padding(
        padding: EdgeInsets.only(top: 80),
        child: Center(child: CupertinoActivityIndicator(radius: 14)),
      );
    }
    if (_error != null && _data == null) {
      return EmptyState(
        icon: CupertinoIcons.exclamationmark_triangle,
        title: 'Couldn\u2019t load balances',
        message: 'Check your connection and try again.',
        actionLabel: 'Retry',
        onAction: _load,
      );
    }

    final (balances, members) = _data!;
    final nameOf = {for (final m in members) m.id: m.displayName};

    // Compute total net balance across all members
    final totalAmount = balances.balances.values.fold<Decimal>(
      Decimal.zero,
      (sum, b) => sum + b,
    );

    return Column(
      children: [
        const SizedBox(height: AppTheme.space8),

        // ── Hero gradient summary card ────────────────────────────────────
        HeroCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    CupertinoIcons.money_dollar_circle_fill,
                    color: CupertinoColors.white,
                    size: 22,
                  ),
                  const SizedBox(width: AppTheme.space8),
                  const Text(
                    'Group Balance',
                    style: TextStyle(
                      color: CupertinoColors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTheme.space12),
              Text(
                balances.balances.isEmpty
                    ? 'All settled up!'
                    : formatMoney(totalAmount.abs(), widget.currency),
                style: const TextStyle(
                  color: CupertinoColors.white,
                  fontSize: 34,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.37,
                ),
              ),
              if (balances.balances.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${balances.balances.length} member${balances.balances.length == 1 ? '' : 's'} · ${widget.currency}',
                    style: const TextStyle(
                      color: CupertinoColors.white,
                      fontSize: 13,
                    ),
                  ),
                ),
              const SizedBox(height: AppTheme.space20),
              // Action buttons
              Row(
                children: [
                  Expanded(
                    child: _DashboardButton(
                      label: 'Add Expense',
                      icon: CupertinoIcons.add_circled_solid,
                      onPressed: _openAddExpense,
                      filled: true,
                    ),
                  ),
                  const SizedBox(width: AppTheme.space12),
                  Expanded(
                    child: _DashboardButton(
                      label: 'Expenses',
                      icon: CupertinoIcons.list_bullet,
                      onPressed: _openExpenses,
                      filled: false,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // ── Balances section ──────────────────────────────────────────────
        if (balances.balances.isEmpty)
          const EmptyState(
            icon: CupertinoIcons.checkmark_seal,
            title: 'All settled up!',
            message: 'Tap Add Expense to log the first one.',
          )
        else ...[
          SectionCard(
            header: 'BALANCES',
            padding: const EdgeInsets.symmetric(vertical: AppTheme.space8),
            child: Column(
              children: [
                for (var i = 0; i < balances.balances.entries.length; i++) ...[
                  _BalanceRow(
                    name: nameOf[balances.balances.keys.elementAt(i)] ??
                        balances.balances.keys.elementAt(i),
                    amount: balances.balances.values.elementAt(i),
                    currency: widget.currency,
                  ),
                  if (i < balances.balances.length - 1)
                    const CupertinoSeparator(indent: 52),
                ],
              ],
            ),
          ),

          // ── Suggested settlements ─────────────────────────────────────
          if (balances.suggestedSettlements.isNotEmpty)
            SectionCard(
              header: 'SUGGESTED SETTLEMENTS',
              padding: const EdgeInsets.symmetric(vertical: AppTheme.space8),
              child: Column(
                children: [
                  for (var i = 0;
                      i < balances.suggestedSettlements.length;
                      i++) ...[
                    _SettlementRow(
                      settlement: balances.suggestedSettlements[i],
                      nameOf: nameOf,
                      currency: widget.currency,
                      onSettle: () =>
                          _settleSuggestion(balances.suggestedSettlements[i]),
                    ),
                    if (i < balances.suggestedSettlements.length - 1)
                      const CupertinoSeparator(indent: AppTheme.space16),
                  ],
                ],
              ),
            ),
        ],

        const SizedBox(height: AppTheme.space24),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _DashboardButton — white pill button for the hero card
// ─────────────────────────────────────────────────────────────────────────────
class _DashboardButton extends StatefulWidget {
  const _DashboardButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    required this.filled,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool filled;

  @override
  State<_DashboardButton> createState() => _DashboardButtonState();
}

class _DashboardButtonState extends State<_DashboardButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.filled
        ? CupertinoColors.white
        : CupertinoColors.white.withValues(alpha: 0.20);
    final fg = widget.filled
        ? AppTheme.primaryColor(context)
        : CupertinoColors.white;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: () {
        AppHaptics.light();
        widget.onPressed();
      },
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: AppTheme.durationInstant,
        curve: AppTheme.curveStandard,
        child: Container(
          height: AppTheme.minTapTarget,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(widget.icon, size: 16, color: fg),
              const SizedBox(width: AppTheme.space6),
              Text(
                widget.label,
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _BalanceRow — member balance list row
// ─────────────────────────────────────────────────────────────────────────────
class _BalanceRow extends StatelessWidget {
  const _BalanceRow({
    required this.name,
    required this.amount,
    required this.currency,
  });

  final String name;
  final Decimal amount;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final Color tintColor;
    if (amount == Decimal.zero) {
      tintColor = AppTheme.textTertiary.resolveFrom(context);
    } else if (amount > Decimal.zero) {
      tintColor = AppTheme.successColor(context);
    } else {
      tintColor = AppTheme.dangerColor(context);
    }

    final String statusLabel;
    if (amount == Decimal.zero) {
      statusLabel = 'settled up';
    } else if (amount > Decimal.zero) {
      statusLabel = 'owes you';
    } else {
      statusLabel = 'you owe';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.space16,
        vertical: AppTheme.space10,
      ),
      child: Row(
        children: [
          // Avatar circle
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: tintColor.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : '?',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: tintColor,
              ),
            ),
          ),
          const SizedBox(width: AppTheme.space12),
          Expanded(
            child: Text(name, style: AppTheme.bodyEmphasized),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                amount == Decimal.zero
                    ? 'Settled'
                    : formatMoney(amount.abs(), currency),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: tintColor,
                  letterSpacing: -0.3,
                ),
              ),
              Text(
                statusLabel,
                style: TextStyle(
                  fontSize: 11,
                  color: tintColor.withValues(alpha: 0.75),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

extension _Spacing on AppTheme {
  static const double space10 = 10;
}

// ─────────────────────────────────────────────────────────────────────────────
// _SettlementRow — suggested settlement row with Settle button
// ─────────────────────────────────────────────────────────────────────────────
class _SettlementRow extends StatelessWidget {
  const _SettlementRow({
    required this.settlement,
    required this.nameOf,
    required this.currency,
    required this.onSettle,
  });

  final SuggestedSettlement settlement;
  final Map<String, String> nameOf;
  final String currency;
  final VoidCallback onSettle;

  @override
  Widget build(BuildContext context) {
    final tint = AppTheme.primaryColor(context);
    final debtorName = nameOf[settlement.debtorId] ?? settlement.debtorId;
    final creditorName = nameOf[settlement.creditorId] ?? settlement.creditorId;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.space16,
        vertical: AppTheme.space12,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      debtorName,
                      style: AppTheme.bodyEmphasized.copyWith(fontSize: 15),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppTheme.space6),
                      child: Icon(
                        CupertinoIcons.arrow_right,
                        size: 13,
                        color: AppTheme.textTertiary.resolveFrom(context),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        creditorName,
                        style: AppTheme.body.copyWith(
                          fontSize: 15,
                          color: AppTheme.textSecondary.resolveFrom(context),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  formatMoney(settlement.amount, currency),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.warning.resolveFrom(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppTheme.space8),
          GestureDetector(
            onTap: onSettle,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.space14,
                vertical: AppTheme.space8,
              ),
              decoration: BoxDecoration(
                gradient: AppTheme.primaryGradient(context),
                borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                boxShadow: [
                  BoxShadow(
                    color: tint.withValues(alpha: 0.30),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Text(
                'Settle',
                style: TextStyle(
                  color: CupertinoColors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

extension _Space14 on AppTheme {
  static const double space14 = 14;
}