import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:intl/intl.dart';

import '../core/category_icons.dart';
import '../core/currency.dart';
import '../core/haptics.dart';
import '../models/models.dart';
import '../services/expenses_service.dart';
import '../services/groups_service.dart';
import '../services/realtime_service.dart';
import '../core/route_transition_mixin.dart';
import '../widgets/widgets.dart';
import 'add_expense_screen.dart';
import 'expense_comments_screen.dart';

/// "Alice paid" / "Alice and Bob paid" / "Alice and 2 others paid" — reads
/// naturally whether one or several people fronted the expense.
String _payerSummary(Expense expense, Map<String, String> nameOf) {
  final payers = expense.payments;
  if (payers.length <= 1) {
    return '${nameOf[expense.payerId] ?? expense.payerId} paid';
  }
  final first = nameOf[payers.first.userId] ?? payers.first.userId;
  final rest = payers.length - 1;
  final others = rest == 1
      ? (nameOf[payers[1].userId] ?? payers[1].userId)
      : '$rest others';
  return '$first and $others paid';
}

/// Expense list + detail (PRD FR-4, FR-16): chronological expenses for a
/// group, each row showing description, payer, and total. Tapping a row
/// shows the full split detail; edit/delete happens from there (PRD FR-3).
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

  // Keeps the last-loaded list visible during a refresh instead of
  // blanking the screen behind a second spinner on top of
  // CupertinoSliverRefreshControl's own one (see groups_screen.dart).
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
      backgroundColor: CupertinoColors.systemGroupedBackground.resolveFrom(
        context,
      ),
      child: CustomScrollView(
        slivers: [
          CupertinoSliverNavigationBar(largeTitle: const Text('Expenses')),
          CupertinoSliverRefreshControl(
            onRefresh: () async {
              AppHaptics.medium();
              await _load();
            },
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                    padding: EdgeInsets.only(top: 60),
                    child: Center(child: CupertinoActivityIndicator()),
                  );
                }
                if (_error != null && _data == null) {
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Text('Couldn’t load expenses: $_error'),
                    ),
                  );
                }
                final (allExpenses, members) = _data!;
                final nameOf = {for (final m in members) m.id: m.displayName};

                if (allExpenses.isEmpty) {
                  return EmptyState(
                    icon: CupertinoIcons.doc_text,
                    message: 'No expenses yet.',
                  );
                }

                final q = _query.trim().toLowerCase();
                var expenses = q.isEmpty
                    ? allExpenses
                    : allExpenses.where((e) {
                        final category = ExpenseCategoryJson.fromWire(
                          e.category,
                        ).label.toLowerCase();
                        return e.description.toLowerCase().contains(q) ||
                            category.contains(q);
                      }).toList();

                // Optimistic UI: Filter out pending deletions
                expenses = expenses.where((e) => !_pendingDeletions.contains(e.id)).toList();

                if (expenses.isEmpty) {
                  return EmptyState(
                    icon: CupertinoIcons.search,
                    message: 'No expenses match “$_query”.',
                  );
                }

                return CupertinoListSection.insetGrouped(
                  children: [
                    for (final expense in expenses)
                      Dismissible(
                        key: Key(expense.id),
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
                          await _deleteExpenseOptimistically(expense);
                          return true;
                        },
                        child: CupertinoListTile.notched(
                          leading: Icon(iconForCategory(expense.category)),
                          title: Text(expense.description),
                          subtitle: Text(
                            '${_payerSummary(expense, nameOf)} · '
                            '${DateFormat.yMMMd().format(expense.createdAt.toLocal())}',
                          ),
                          additionalInfo: Text(
                            formatMoney(expense.totalAmount, widget.currency),
                          ),
                          trailing: const CupertinoListTileChevron(),
                          onTap: () => _openDetail(expense, nameOf),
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
  State<_ExpenseDetailScreen> createState() => _ExpenseDetailScreenState();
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
            title: const Text('Couldn’t delete expense'),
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
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground.resolveFrom(
        context,
      ),
      navigationBar: CupertinoNavigationBar(
        middle: Text(expense.description),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: _edit,
          child: const Text('Edit'),
        ),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            children: [
              CupertinoListSection.insetGrouped(
                header: const Text('EXPENSE'),
                children: [
                  CupertinoListTile.notched(
                    title: const Text('Total'),
                    additionalInfo: Text(
                      formatMoney(expense.totalAmount, widget.currency),
                    ),
                  ),
                  if (expense.payments.length <= 1)
                    CupertinoListTile.notched(
                      title: const Text('Paid by'),
                      additionalInfo: Text(
                        nameOf[expense.payerId] ?? expense.payerId,
                      ),
                    )
                  else
                    for (final p in expense.payments)
                      CupertinoListTile.notched(
                        title: Text(
                          p == expense.payments.first
                              ? 'Paid by ${nameOf[p.userId] ?? p.userId}'
                              : nameOf[p.userId] ?? p.userId,
                        ),
                        additionalInfo: Text(
                          formatMoney(p.amountPaid, widget.currency),
                        ),
                      ),
                  CupertinoListTile.notched(
                    title: const Text('Split'),
                    additionalInfo: Text(expense.splitStrategy.label),
                  ),
                  CupertinoListTile.notched(
                    leading: Icon(iconForCategory(expense.category)),
                    title: const Text('Category'),
                    additionalInfo: Text(
                      ExpenseCategoryJson.fromWire(expense.category).label,
                    ),
                  ),
                ],
              ),
              if (expense.receiptUrl != null)
                CupertinoListSection.insetGrouped(
                  header: const Text('RECEIPT'),
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: CachedNetworkImage(
                        imageUrl: expense.receiptUrl!,
                        height: 180,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => const SizedBox(
                          height: 180,
                          child: Center(child: CupertinoActivityIndicator()),
                        ),
                        errorWidget: (context, url, error) => const Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('Couldn’t load receipt image.'),
                        ),
                      ),
                    ),
                  ],
                ),
              CupertinoListSection.insetGrouped(
                children: [
                  CupertinoListTile.notched(
                    leading: const Icon(CupertinoIcons.chat_bubble_2),
                    title: const Text('Comments'),
                    trailing: const CupertinoListTileChevron(),
                    onTap: () {
                      AppHaptics.light();
                      Navigator.of(context).push(
                        CupertinoPageRoute<void>(
                          builder: (_) =>
                              ExpenseCommentsScreen(expenseId: expense.id),
                        ),
                      );
                    },
                  ),
                ],
              ),
              CupertinoListSection.insetGrouped(
                header: const Text('SPLIT DETAIL'),
                children: [
                  for (final split in expense.splits)
                    CupertinoListTile.notched(
                      title: Text(nameOf[split.userId] ?? split.userId),
                      additionalInfo: Text(
                        formatMoney(split.calculatedAmountOwed, widget.currency),
                      ),
                    ),
                ],
              ),
              CupertinoListSection.insetGrouped(
                children: [
                  CupertinoListTile.notched(
                    title: _deleting
                        ? const Center(child: CupertinoActivityIndicator())
                        : Text(
                            'Delete Expense',
                            style: TextStyle(
                              color: CupertinoColors.systemRed.resolveFrom(
                                context,
                              ),
                            ),
                          ),
                    onTap: _deleting ? null : _confirmDelete,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
