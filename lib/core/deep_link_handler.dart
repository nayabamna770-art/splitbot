import 'package:flutter/cupertino.dart';

import '../main.dart' show homeTabController;
import '../screens/group_dashboard_screen.dart';
import '../services/auth_service.dart';
import '../services/supabase_service.dart';

const _groupsTabIndex = 0;
const _friendsTabIndex = 1;

/// Navigates to the relevant screen for a tapped push notification's data
/// payload. Two shapes come from the backend:
///   - `{"type": "expense"|"settlement", "group_id": ...}` (expenses.py/
///     settlements.py) — opens that group's dashboard.
///   - `{"type": "friend_request"}` (notifications.py) — switches to the
///     Friends tab, where the new/accepted request is visible.
Future<void> handleNotificationTap(
  Map<String, String> data,
  GlobalKey<NavigatorState> navigatorKey,
) async {
  // Tapping a notification while signed out would hit screens the RLS
  // layer just rejects every query for — skip; the user sees it normally
  // once they sign in.
  if (AuthService.currentSession == null) return;

  // Any deep link should land on the tab shell, not stranded behind a
  // previously-open modal/pushed screen from before the app backgrounded.
  navigatorKey.currentState?.popUntil((route) => route.isFirst);

  final groupId = data['group_id'];
  if (groupId != null) {
    homeTabController.index = _groupsTabIndex;
    String groupName = 'Group';
    try {
      final row = await SupabaseService.client
          .from('groups')
          .select('group_name')
          .eq('id', groupId)
          .maybeSingle();
      if (row != null) groupName = row['group_name'] as String? ?? groupName;
    } catch (_) {
      // Fall back to the placeholder name — the dashboard still loads fine.
    }
    navigatorKey.currentState?.push(
      CupertinoPageRoute<void>(
        builder: (_) =>
            GroupDashboardScreen(groupId: groupId, groupName: groupName),
      ),
    );
    return;
  }

  if (data['type'] == 'friend_request') {
    homeTabController.index = _friendsTabIndex;
  }
}
