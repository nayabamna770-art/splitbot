import 'package:flutter/cupertino.dart';

/// Expense list + detail (PRD FR-4, FR-16): chronological expenses for a
/// group, each row showing description, payer, total, and the viewer's share.
/// Tapping a row shows the full split detail; edit/delete happens from here
/// (PRD FR-3), e.g. via CupertinoContextMenu / swipe actions.
///
/// TODO(Phase 3): list with realtime updates, detail view, edit/delete.
class ExpensesScreen extends StatelessWidget {
  const ExpensesScreen({super.key, this.groupId});

  /// Supabase `groups.id` whose expenses are listed.
  final String? groupId;

  @override
  Widget build(BuildContext context) {
    return const CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text('Expenses')),
      child: Center(child: Text('Expense list — coming soon')),
    );
  }
}
