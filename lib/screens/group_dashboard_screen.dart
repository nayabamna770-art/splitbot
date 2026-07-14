import 'package:flutter/cupertino.dart';

/// Group dashboard (PRD FR-16): per-member net balances plus the simplified
/// debt graph ("A pays B 400") computed on read — never stored (root
/// ARCHITECTURE.md §4). Entry points to the expense list, add-expense, and
/// settle-up flows.
///
/// Live-updates via the realtime service so WhatsApp-logged expenses appear
/// without refresh (PRD FR-17).
///
/// TODO(Phase 3): balances, simplified debts, realtime subscription.
class GroupDashboardScreen extends StatelessWidget {
  const GroupDashboardScreen({super.key, this.groupId});

  /// Supabase `groups.id` of the group being shown.
  final String? groupId;

  @override
  Widget build(BuildContext context) {
    return const CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text('Group')),
      child: Center(child: Text('Group dashboard — coming soon')),
    );
  }
}
