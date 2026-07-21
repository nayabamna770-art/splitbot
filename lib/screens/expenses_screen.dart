import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:intl/intl.dart';

import '../core/category_icons.dart';
import '../core/currency.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/expenses_service.dart';
import '../services/groups_service.dart';
import '../services/realtime_service.dart';
import '../core/route_transition_mixin.dart';
import '../widgets/widgets.dart';
import 'add_expense_screen.dart';
import 'expense_comments_screen.dart';

String _payerSummary(Expense expense, Map<String, String> nameOf) {
  final payers = expense.payments;
  if (payers.length <= 1) {
    return '${nameOf[expense.payerId] ?? expense.payerId} paid';
  }
  final first = nameOf[payers.first.userId] ?? payers.first.userId;
  final rest = payers.length - 1;
  final others =
      rest == 1 ? (nameOf[payers[1].userId] ?? payers[1].userId) : '$rest others';
  return '$first and $others paid';
}

/// Expense list — redesigned with category icon tiles, a polished search bar,
/// and a rich detail screen with a gradient amount hero.
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({
    super.key,
    required this.groupId,
    required this.groupName,
    this.currency = 'PKR',
  });

  final String groupId;
  final String groupName;
  final String currency;

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen>
    with RouteTransitionMixin<ExpensesScreen> {
  (List<Expense>, List<AppUser>)? _data;
  (List<Expense>, List<AppUser>)? _pendingData;
  Object? _pendingError;
  bool _loading = true;
  Object? _error;
  GroupRealtimeSubscription? _sub;
  String _query = '';
  final Set<String> _pendingDeletions = {};

  Future<void> _deleteExpenseOptimistically(Expense expense) async {
    setState(() {
      _pendingDeletions.add(expense.id);
    });
    try {
      await ExpensesService.deleteExpense(expense.id);
      AppHaptics.medium();
    } catch (e) {
      AppHaptics.error();
      setState(() {
        _pendingDeletions.remove(expense.id);
      });
      if (mounted) {
        showCupertinoDialog<void>(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: const Text('Delete Failed'),
            content: Text('Could not delete expense: $e'),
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
      final data = await (
        ExpensesService.listExpenses(widget.groupId),
        GroupsService.members(widget.groupId),
      ).wait;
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

  Future<void> _openDetail(Expense expense, Map<String, String> nameOf) async {
    AppHaptics.light();
    await Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) => _ExpenseDetailScreen(
          expense: expense,
          groupId: widget.groupId,
          currency: widget.currency,
          nameOf: nameOf,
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
          const CupertinoSliverNavigationBar(largeTitle: Text('Expenses')),
          CupertinoSliverRefreshControl(
            onRefresh: () async {
              AppHaptics.medium();
              await _load();
            },
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.space16,
                vertical: AppTheme.space8,
              ),
              child: CupertinoSearchTextField(
                placeholder: 'Search expenses',
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Builder(
              builder: (context) {
                if (_loading && _data == null) {
                  return const Padding(
                    padding: EdgeInsets.only(top: 80),
                    child:
                        Center(child: CupertinoActivityIndicator(radius: 14)),
                  );
                }
                if (_error != null && _data == null) {
                  return EmptyState(
                    icon: CupertinoIcons.exclamationmark_triangle,
                    title: 'Couldn\u2019t load expenses',
                    message: 'Check your connection and try again.',
                    actionLabel: 'Retry',
                    onAction: _load,
                  );
                }
                final (allExpenses, members) = _data!;
                final nameOf = {for (final m in members) m.id: m.displayName};

                if (allExpenses.isEmpty) {
                  return const EmptyState(
                    icon: CupertinoIcons.doc_text,
                    title: 'No expenses yet',
                    message:
                        'Add one from the group dashboard to get started.',
                  );
                }

                final q = _query.trim().toLowerCase();
                var expenses = q.isEmpty
                    ? allExpenses
                    : allExpenses.where((e) {
                        final category =
                            ExpenseCategoryJson.fromWire(e.category)
                                .label
                                .toLowerCase();
                        return e.description.toLowerCase().contains(q) ||
                            category.contains(q);
                      }).toList();

                expenses = expenses
                    .where((e) => !_pendingDeletions.contains(e.id))
                    .toList();

                if (expenses.isEmpty) {
                  return EmptyState(
                    icon: CupertinoIcons.search,
                    title: 'No matches',
                    message: 'Nothing found for \u201c$_query\u201d.',
                  );
                }

                return Column(
                  children: [
                    SectionCard(
                      padding: const EdgeInsets.symmetric(
                          vertical: AppTheme.space4),
                      child: Column(
                        children: [
                          for (var i = 0; i < expenses.length; i++)
                            Dismissible(
                              key: Key(expenses[i].id),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(
                                    right: AppTheme.space20),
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
                                await _deleteExpenseOptimistically(
                                    expenses[i]);
                                return true;
                              },
                              child: _ExpenseRow(
                                expense: expenses[i],
                                nameOf: nameOf,
                                currency: widget.currency,
                                onTap: () =>
                                    _openDetail(expenses[i], nameOf),
                              ),
                            ),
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
// _ExpenseRow — redesigned expense list row
// ─────────────────────────────────────────────────────────────────────────────
class _ExpenseRow extends StatefulWidget {
  const _ExpenseRow({
    required this.expense,
    required this.nameOf,
    required this.currency,
    required this.onTap,
  });

  final Expense expense;
  final Map<String, String> nameOf;
  final String currency;
  final VoidCallback onTap;

  @override
  State<_ExpenseRow> createState() => _ExpenseRowState();
}

class _ExpenseRowState extends State<_ExpenseRow> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tint = AppTheme.primaryColor(context);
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
              // ── Category icon tile ─────────────────────────────────
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.12),
                  borderRadius:
                      BorderRadius.circular(AppTheme.radiusSmall),
                ),
                child: Icon(
                  iconForCategory(widget.expense.category),
                  size: 22,
                  color: tint,
                ),
              ),
              const SizedBox(width: AppTheme.space12),

              // ── Description + payer ────────────────────────────────
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.expense.description,
                      style: AppTheme.bodyEmphasized.copyWith(fontSize: 15),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          _payerSummary(widget.expense, widget.nameOf),
                          style: AppTheme.caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          ' \u00b7 ${DateFormat.MMMd().format(widget.expense.createdAt.toLocal())}',
                          style: AppTheme.caption2,
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: AppTheme.space8),

              // ── Amount ─────────────────────────────────────────────
              Text(
                formatMoney(widget.expense.totalAmount, widget.currency),
                style: AppTheme.bodyEmphasized.copyWith(
                  fontSize: 15,
                  letterSpacing: -0.3,
                ),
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

// ─────────────────────────────────────────────────────────────────────────────
// _ExpenseDetailScreen
// ─────────────────────────────────────────────────────────────────────────────
class _ExpenseDetailScreen extends StatefulWidget {
  const _ExpenseDetailScreen({
    required this.expense,
    required this.groupId,
    required this.currency,
    required this.nameOf,
  });

  final Expense expense;
  final String groupId;
  final String currency;
  final Map<String, String> nameOf;

  @override
  State<_ExpenseDetailScreen> createState() =>
      _ExpenseDetailScreenState();
}

class _ExpenseDetailScreenState extends State<_ExpenseDetailScreen> {
  bool _deleting = false;

  Future<void> _confirmDelete() async {
    AppHaptics.light();
    final confirmed = await showCupertinoModalPopup<bool>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Delete this expense?'),
        actions: [
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    AppHaptics.medium();
    setState(() => _deleting = true);
    try {
      await ExpensesService.deleteExpense(widget.expense.id);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _deleting = false);
        await showCupertinoDialog<void>(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: const Text('Couldn\u2019t delete expense'),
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

  Future<void> _edit() async {
    AppHaptics.light();
    await Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => AddExpenseScreen(
          groupId: widget.groupId,
          currency: widget.currency,
          expenseId: widget.expense.id,
        ),
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final expense = widget.expense;
    final nameOf = widget.nameOf;
    final tint = AppTheme.primaryColor(context);

    return CupertinoPageScaffold(
      backgroundColor: AppTheme.scaffoldBackground(context),
      navigationBar: CupertinoNavigationBar(
        middle: Text(expense.description),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: _edit,
          child: Text(
            'Edit',
            style: TextStyle(
              color: tint,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            children: [
              const SizedBox(height: AppTheme.space8),

              // ── Gradient amount hero ──────────────────────────────
              HeroCard(
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: CupertinoColors.white.withValues(alpha: 0.20),
                        borderRadius: BorderRadius.circular(
                            AppTheme.radiusSmall),
                      ),
                      child: Icon(
                        iconForCategory(expense.category),
                        size: 26,
                        color: CupertinoColors.white,
                      ),
                    ),
                    const SizedBox(width: AppTheme.space16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            formatMoney(
                                expense.totalAmount, widget.currency),
                            style: const TextStyle(
                              color: CupertinoColors.white,
                              fontSize: 30,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.37,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            ExpenseCategoryJson.fromWire(expense.category)
                                .label,
                            style: const TextStyle(
                              color: CupertinoColors.white,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // ── Expense details ───────────────────────────────────
              SectionCard(
                header: 'EXPENSE',
                padding: const EdgeInsets.symmetric(
                    vertical: AppTheme.space4),
                child: Column(
                  children: [
                    if (expense.payments.length <= 1)
                      _DetailRow(
                        icon: CupertinoIcons.person_fill,
                        label: 'Paid by',
                        value: nameOf[expense.payerId] ?? expense.payerId,
                      )
                    else
                      for (final p in expense.payments)
                        _DetailRow(
                          icon: CupertinoIcons.person_fill,
                          label: p == expense.payments.first
                              ? 'Paid by ${nameOf[p.userId] ?? p.userId}'
                              : nameOf[p.userId] ?? p.userId,
                          value:
                              formatMoney(p.amountPaid, widget.currency),
                        ),
                    const CupertinoSeparator(indent: 48),
                    _DetailRow(
                      icon: CupertinoIcons.square_split_2x1,
                      label: 'Split',
                      value: expense.splitStrategy.label,
                    ),
                    const CupertinoSeparator(indent: 48),
                    _DetailRow(
                      icon: iconForCategory(expense.category),
                      label: 'Category',
                      value: ExpenseCategoryJson.fromWire(expense.category)
                          .label,
                    ),
                  ],
                ),
              ),

              // ── Receipt ───────────────────────────────────────────
              if (expense.receiptUrl != null)
                SectionCard(
                  header: 'RECEIPT',
                  child: ClipRRect(
                    borderRadius:
                        BorderRadius.circular(AppTheme.radiusMedium),
                    child: CachedNetworkImage(
                      imageUrl: expense.receiptUrl!,
                      height: 180,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      fadeInDuration: AppTheme.durationFast,
                      placeholder: (context, url) => const SizedBox(
                        height: 180,
                        child: Center(
                            child: CupertinoActivityIndicator()),
                      ),
                      errorWidget: (context, url, error) => const Padding(
                        padding: EdgeInsets.all(AppTheme.space16),
                        child: Text('Couldn\u2019t load receipt image.'),
                      ),
                    ),
                  ),
                ),

              // ── Comments ──────────────────────────────────────────
              SectionCard(
                padding: const EdgeInsets.symmetric(
                    vertical: AppTheme.space4),
                child: CupertinoButton(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.space16,
                    vertical: AppTheme.space12,
                  ),
                  onPressed: () {
                    AppHaptics.light();
                    Navigator.of(context).push(
                      CupertinoPageRoute<void>(
                        builder: (_) => ExpenseCommentsScreen(
                            expenseId: expense.id),
                      ),
                    );
                  },
                  child: SizedBox(
                    height: AppTheme.minTapTarget,
                    child: Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: tint.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(
                                AppTheme.radiusXSmall),
                          ),
                          child: Icon(
                            CupertinoIcons.chat_bubble_2_fill,
                            size: 15,
                            color: tint,
                          ),
                        ),
                        const SizedBox(width: AppTheme.space12),
                        const Expanded(
                          child: Text('Comments',
                              style: AppTheme.body),
                        ),
                        Icon(
                          CupertinoIcons.chevron_right,
                          size: 14,
                          color: AppTheme.textTertiary.resolveFrom(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // ── Split detail ──────────────────────────────────────
              SectionCard(
                header: 'SPLIT DETAIL',
                padding: const EdgeInsets.symmetric(
                    vertical: AppTheme.space4),
                child: Column(
                  children: [
                    for (var i = 0;
                        i < expense.splits.length;
                        i++) ...[
                      _SplitDetailRow(
                        name: nameOf[expense.splits[i].userId] ??
                            expense.splits[i].userId,
                        amount: formatMoney(
                          expense.splits[i].calculatedAmountOwed,
                          widget.currency,
                        ),
                      ),
                      if (i < expense.splits.length - 1)
                        const CupertinoSeparator(indent: 52),
                    ],
                  ],
                ),
              ),

              // ── Delete ────────────────────────────────────────────
              SectionCard(
                padding: const EdgeInsets.symmetric(
                    vertical: AppTheme.space4),
                child: CupertinoButton(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.space16,
                    vertical: AppTheme.space12,
                  ),
                  onPressed: _deleting ? null : _confirmDelete,
                  child: SizedBox(
                    height: AppTheme.minTapTarget,
                    child: Row(
                      children: [
                        if (_deleting)
                          const Expanded(
                            child: Center(
                                child: CupertinoActivityIndicator()),
                          )
                        else ...[
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: AppTheme.dangerColor(context)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(
                                  AppTheme.radiusXSmall),
                            ),
                            child: Icon(
                              CupertinoIcons.delete,
                              size: 15,
                              color: AppTheme.dangerColor(context),
                            ),
                          ),
                          const SizedBox(width: AppTheme.space12),
                          Text(
                            'Delete Expense',
                            style: TextStyle(
                              color: AppTheme.dangerColor(context),
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: AppTheme.space24),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _DetailRow — info row in expense detail
// ─────────────────────────────────────────────────────────────────────────────
class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.space16,
        vertical: AppTheme.space12,
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: AppTheme.primaryColor(context).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppTheme.radiusXSmall),
            ),
            child: Icon(icon, size: 15,
                color: AppTheme.primaryColor(context)),
          ),
          const SizedBox(width: AppTheme.space12),
          Expanded(child: Text(label, style: AppTheme.body)),
          Flexible(
            child: Text(
              value,
              style: AppTheme.bodyEmphasized.copyWith(fontSize: 15),
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _SplitDetailRow — per-person split row
// ─────────────────────────────────────────────────────────────────────────────
class _SplitDetailRow extends StatelessWidget {
  const _SplitDetailRow({
    required this.name,
    required this.amount,
  });

  final String name;
  final String amount;

  @override
  Widget build(BuildContext context) {
    final tint = AppTheme.primaryColor(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.space16,
        vertical: AppTheme.space12,
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : '?',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: tint,
              ),
            ),
          ),
          const SizedBox(width: AppTheme.space12),
          Expanded(child: Text(name, style: AppTheme.body)),
          Text(
            amount,
            style: AppTheme.bodyEmphasized.copyWith(fontSize: 15),
          ),
        ],
      ),
    );
  }
}