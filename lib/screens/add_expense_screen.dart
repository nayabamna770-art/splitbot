import 'package:flutter/cupertino.dart';

/// Add / edit expense (PRD FR-1..FR-3, FR-16): amount, description, payer,
/// participants, and split strategy. Must support all five strategies —
/// EQUAL, EXACT, PERCENT, SHARES, ADJUSTMENT — with the same validation
/// rules as the backend split engine (EXACT sums to total, PERCENT sums to
/// 100, remainder cents to the payer; root ARCHITECTURE.md §4).
///
/// Presented modally (full-screen Cupertino sheet); strategy selection via
/// CupertinoSegmentedControl or an iOS-style picker.
///
/// TODO(Phase 3): form, per-strategy input UIs, client-side validation,
/// insert via PostgREST.
class AddExpenseScreen extends StatelessWidget {
  const AddExpenseScreen({super.key, this.groupId, this.expenseId});

  /// Group the expense belongs to.
  final String? groupId;

  /// Non-null when editing an existing expense.
  final String? expenseId;

  @override
  Widget build(BuildContext context) {
    return const CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text('Add Expense')),
      child: Center(child: Text('Add expense — coming soon')),
    );
  }
}
