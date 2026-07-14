import 'package:flutter/cupertino.dart';

/// Group list screen (PRD FR-16): all groups the signed-in user belongs to,
/// with a one-line net-balance summary per group. Tapping a group pushes
/// [GroupDashboardScreen] via a CupertinoPageRoute (iOS swipe-back applies).
///
/// TODO(Phase 3): fetch groups from Supabase, per-group balance summary,
/// create-group flow.
class GroupsScreen extends StatelessWidget {
  const GroupsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const CupertinoPageScaffold(
      child: CustomScrollView(
        slivers: [
          CupertinoSliverNavigationBar(largeTitle: Text('Groups')),
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: Text('Groups — coming soon')),
          ),
        ],
      ),
    );
  }
}
