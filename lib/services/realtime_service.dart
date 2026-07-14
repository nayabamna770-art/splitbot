import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_service.dart';

/// Realtime subscriptions so open screens live-update when expenses or
/// settlements change from ANY surface — including the WhatsApp bot writing
/// through the backend (root PRD.md FR-17).
///
/// Deliberately dumb: it doesn't try to merge partial payloads into local
/// state, it just calls [onChange] and lets the screen refetch from the
/// backend/Supabase. Simpler and correct; the group-scale data volumes here
/// don't warrant anything cleverer.
class GroupRealtimeSubscription {
  GroupRealtimeSubscription(this.groupId, this.onChange) {
    _channel = SupabaseService.client
        .channel('public:group:$groupId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'expenses',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'group_id',
            value: groupId,
          ),
          callback: (_) => onChange(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'settlements',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'group_id',
            value: groupId,
          ),
          callback: (_) => onChange(),
        )
        .subscribe();
  }

  final String groupId;
  final void Function() onChange;
  late final RealtimeChannel _channel;

  Future<void> dispose() => SupabaseService.client.removeChannel(_channel);
}
