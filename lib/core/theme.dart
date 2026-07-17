import 'package:flutter/cupertino.dart';

/// App-wide theming for SplitBot.
///
/// Design language: Cupertino-first (iOS-native look and feel on both
/// platforms). See frontend/DESIGN.md for the full rationale and rules.
abstract final class AppTheme {
  /// Brand tint used as the Cupertino primary color.
  static const Color primary = CupertinoColors.activeGreen;

  static const barColor = CupertinoDynamicColor.withBrightness(
    color: Color(0xCCF9F9F9), // Translucent light
    darkColor: Color(0xB31D1D1D), // Translucent dark
  );

  static const CupertinoThemeData adaptive = CupertinoThemeData(
    primaryColor: primary,
    barBackgroundColor: barColor,
  );

  static const CupertinoThemeData light = CupertinoThemeData(
    brightness: Brightness.light,
    primaryColor: primary,
    barBackgroundColor: Color(0xCCF9F9F9),
  );

  static const CupertinoThemeData dark = CupertinoThemeData(
    brightness: Brightness.dark,
    primaryColor: primary,
    barBackgroundColor: Color(0xB31D1D1D),
  );
}
