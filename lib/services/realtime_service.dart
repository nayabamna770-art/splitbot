/// Realtime subscription service (stub).
///
/// Responsibility: keep open screens live-updated when expenses/settlements
/// are inserted from ANY surface — including the WhatsApp bot writing through
/// the backend (root PRD.md FR-17).
///
/// Implementation notes (supabase_flutter v2 API — do NOT copy CONCEPT.MD's
/// outdated `channel().on(RealtimeListenTypes...)` snippet):
///
/// ```dart
/// final channel = SupabaseService.client
///     .channel('public:expenses:group=$groupId')
///     .onPostgresChanges(
///       event: PostgresChangeEvent.insert,
///       schema: 'public',
///       table: 'expenses',
///       filter: PostgresChangeFilter(
///         type: PostgresChangeFilterType.eq,
///         column: 'group_id',
///         value: groupId,
///       ),
///       callback: (payload) { /* refresh balances / prepend expense */ },
///     )
///     .subscribe();
/// ```
///
/// Remember to `SupabaseService.client.removeChannel(channel)` on dispose.
///
/// TODO(Phase 3): implement per-group subscriptions for `expenses` and
/// `settlements`, exposed as streams the screens can listen to.
library;
