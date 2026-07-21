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
library;

export 'empty_state.dart';
export 'error_banner.dart';
export 'ui_helpers.dart';
export 'google_sign_in_button.dart';
export 'user_avatar.dart';
export 'spring_bottom_sheet.dart';
export 'spring_disclosure_panel.dart';
export 'liquid_glass_blur.dart';
