import 'package:flutter/cupertino.dart';

/// App-wide theming for SplitBot.
///
/// Design language: Cupertino-first (iOS-native look and feel on both
/// platforms). See frontend/DESIGN.md for the full rationale and rules.
abstract final class AppTheme {
  /// Brand tint used as the Cupertino primary color.
  static const Color primary = CupertinoColors.activeGreen;

  /// Default app theme: no fixed brightness, so Cupertino resolves colors
  /// from the system light/dark setting (DESIGN.md requires both).
  static const CupertinoThemeData adaptive = CupertinoThemeData(
    primaryColor: primary,
  );

  static const CupertinoThemeData light = CupertinoThemeData(
    brightness: Brightness.light,
    primaryColor: primary,
  );

  static const CupertinoThemeData dark = CupertinoThemeData(
    brightness: Brightness.dark,
    primaryColor: primary,
  );
}
