import 'package:flutter/cupertino.dart';
import 'package:intl/intl.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../services/groups_service.dart';
import '../services/realtime_service.dart';
import 'add_expense_screen.dart';

/// Expense list + detail (PRD FR-4, FR-16): chronological expenses for a
/// group, each row showing description, payer, and total. Tapping a row
/// shows the full split detail; edit/delete happens from there (PRD FR-3).
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key, required this.groupId, required this.groupName});

  final String groupId;
  final String groupName;

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  Future<(List<Expense>, List<AppUser>)>? _data;
  GroupRealtimeSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _load();
    _sub = GroupRealtimeSubscription(widget.groupId, _load);
  }

  @override
  void dispose() {
    _sub?.dispose();
    super.dispose();
  }

  void _load() {
    if (!mounted) return;
    setState(() {
      _data = (
        ApiService.listExpenses(widget.groupId),
        GroupsService.members(widget.groupId),
      ).wait;
    });
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground.resolveFrom(context),
      child: CustomScrollView(
        slivers: [
          CupertinoSliverNavigationBar(largeTitle: const Text('Expenses')),
          CupertinoSliverRefreshControl(onRefresh: () async => _load()),
          SliverToBoxAdapter(
            child: FutureBuilder<(List<Expense>, List<AppUser>)>(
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
                    child: Center(child: Text('Couldn’t load expenses: ${snapshot.error}')),
                  );
                }
                final (expenses, members) = snapshot.data!;
                final nameOf = {for (final m in members) m.id: m.displayName};

                if (expenses.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.only(top: 60),
                    child: Center(child: Text('No expenses yet.')),
                  );
                }

                return CupertinoListSection.insetGrouped(
                  children: [
                    for (final expense in expenses)
                      CupertinoListTile.notched(
                        title: Text(expense.description),
                        subtitle: Text(
                          '${nameOf[expense.payerId] ?? expense.payerId} paid · '
                          '${DateFormat.yMMMd().format(expense.createdAt.toLocal())}',
                        ),
                        trailing: Text('${expense.totalAmount.toStringAsFixed(2)} 〉'),
                        onTap: () async {
                          await Navigator.of(context).push(
                            CupertinoPageRoute<void>(
                              builder: (_) => _ExpenseDetailScreen(
                                expense: expense,
                                groupId: widget.groupId,
                                nameOf: nameOf,
                              ),
                            ),
                          );
                          _load();
                        },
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

class _ExpenseDetailScreen extends StatelessWidget {
  const _ExpenseDetailScreen({
    required this.expense,
    required this.groupId,
    required this.nameOf,
  });

  final Expense expense;
  final String groupId;
  final Map<String, String> nameOf;

  Future<void> _confirmDelete(BuildContext context) async {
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
    if (confirmed != true || !context.mounted) return;

    try {
      await ApiService.deleteExpense(expense.id);
      if (context.mounted) Navigator.of(context).pop();
    } catch (e) {
      if (context.mounted) {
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

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground.resolveFrom(context),
      navigationBar: CupertinoNavigationBar(
        middle: Text(expense.description),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () async {
            await Navigator.of(context).push(
              CupertinoPageRoute<void>(
                builder: (_) => AddExpenseScreen(groupId: groupId, expenseId: expense.id),
              ),
            );
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Edit'),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            CupertinoListSection.insetGrouped(
              header: const Text('EXPENSE'),
              children: [
                CupertinoListTile.notched(
                  title: const Text('Total'),
                  additionalInfo: Text(expense.totalAmount.toStringAsFixed(2)),
                ),
                CupertinoListTile.notched(
                  title: const Text('Paid by'),
                  additionalInfo: Text(nameOf[expense.payerId] ?? expense.payerId),
                ),
                CupertinoListTile.notched(
                  title: const Text('Split'),
                  additionalInfo: Text(expense.splitStrategy.label),
                ),
              ],
            ),
            CupertinoListSection.insetGrouped(
              header: const Text('SPLIT DETAIL'),
              children: [
                for (final split in expense.splits)
                  CupertinoListTile.notched(
                    title: Text(nameOf[split.userId] ?? split.userId),
                    additionalInfo: Text(split.calculatedAmountOwed.toStringAsFixed(2)),
                  ),
              ],
            ),
            CupertinoListSection.insetGrouped(
              children: [
                CupertinoListTile.notched(
                  title: Text(
                    'Delete Expense',
                    style: TextStyle(color: CupertinoColors.systemRed.resolveFrom(context)),
                  ),
                  onTap: () => _confirmDelete(context),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
