import 'package:flutter/cupertino.dart';

import '../screens/group_dashboard_screen.dart';
import '../services/auth_service.dart';
import '../services/supabase_service.dart';

/// Navigates to the relevant screen for a tapped push notification's data
/// payload (see backend app/routers/expenses.py/settlements.py, which send
/// `{"type": "expense"|"settlement", "group_id": ...}`). Currently every
/// notification type points at the same place — the group dashboard —
/// since that's where balances/activity for it live.
Future<void> handleNotificationTap(
  Map<String, String> data,
  GlobalKey<NavigatorState> navigatorKey,
) async {
  final groupId = data['group_id'];
  if (groupId == null) return;
  // Tapping a notification while signed out would push a screen the RLS
  // layer will just reject every query for — skip; the user will see it
  // normally once they sign in.
  if (AuthService.currentSession == null) return;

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
      builder: (_) => GroupDashboardScreen(groupId: groupId, groupName: groupName),
    ),
  );
}
