/// Barrel file for SplitBot data models.
///
/// Planned models (mirroring the Supabase schema in root ARCHITECTURE.md §5):
/// - `AppUser`      -> `users` table
/// - `Group`        -> `groups` table
/// - `GroupMember`  -> `group_memberships` table
/// - `Expense`      -> `expenses` table (split_strategy enum: EQUAL, EXACT,
///                     PERCENT, SHARES, ADJUSTMENT)
/// - `ExpenseSplit` -> `expense_splits` table
/// - `Settlement`   -> `settlements` table
///
/// Money amounts arrive from PostgREST as strings/nums for NUMERIC columns —
/// parse carefully, never store money as binary doubles for arithmetic
/// (root PRD.md NFR-2).
///
/// TODO(Phase 3): implement the model classes and export them here.
library;
