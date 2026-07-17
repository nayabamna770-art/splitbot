import 'package:flutter/services.dart';

/// Thin semantic wrapper around [HapticFeedback] so call sites read as
/// "what kind of interaction is this" rather than raw platform constants.
///
/// iOS convention (see DESIGN.md): light for routine taps/navigation,
/// selection for picker/segmented-control/checkbox changes, medium for
/// destructive-action confirmations and pull-to-refresh triggers.
abstract final class AppHaptics {
  static void light() => HapticFeedback.lightImpact();
  static void medium() => HapticFeedback.mediumImpact();
  static void heavy() => HapticFeedback.heavyImpact();
  static void selection() => HapticFeedback.selectionClick();
  static void warning() => HapticFeedback.vibrate();
  
  static Future<void> error() async {
    await HapticFeedback.vibrate();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await HapticFeedback.vibrate();
  }
}

/// Wraps [action] to fire a light haptic before running it — the common
/// case for buttons and tappable rows. Returns null (disabled) if [action]
/// is null, so this composes cleanly with `onPressed: haptic(_maybeNull)`.
VoidCallback? haptic(VoidCallback? action) {
  if (action == null) return null;
  return () {
    AppHaptics.light();
    action();
  };
}

/// Same as [haptic] but for destructive/confirming actions that warrant a
/// slightly stronger tap (delete, remove friend, sign out).
VoidCallback? hapticStrong(VoidCallback? action) {
  if (action == null) return null;
  return () {
    AppHaptics.medium();
    action();
  };
}
