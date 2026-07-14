/// Barrel file for shared SplitBot widgets.
///
/// Candidates as screens get built (keep them Cupertino-styled per
/// frontend/DESIGN.md):
/// - `BalanceTile`      — member name + signed net amount (green owed to you,
///                        red you owe)
/// - `ExpenseRow`       — list row for an expense
/// - `MemberAvatar`     — initials/avatar circle
/// - `AmountText`       — currency-formatted money display
/// - `EmptyState`       — icon + hint for empty lists
///
/// TODO(Phase 3): implement and export shared widgets here.
library;

export 'auth_text_field.dart';
export 'error_banner.dart';
export 'google_sign_in_button.dart';
