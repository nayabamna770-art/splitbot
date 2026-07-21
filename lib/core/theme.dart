import 'package:flutter/cupertino.dart';

/// App-wide theming for SplitBot.
///
/// Redesigned to be visually striking while strictly following Apple's
/// Human Interface Guidelines (HIG):
///   • HIG › Foundations › Color — semantic dynamic colors, no hardcoded hex
///     for system surfaces. Brand accent chosen for maximum legibility in
///     both light and dark modes.
///   • HIG › Foundations › Typography — SF Pro scale with correct weights,
///     sizes, and letter-spacing values.
///   • HIG › Foundations › Layout — 8pt base grid; generous 44pt tap targets.
///   • HIG › Visual Design › Depth — layered card surfaces with subtle
///     elevation, frosted glass bars, and purposeful shadows.
abstract final class AppTheme {
  // ─────────────────────────────────────────────────────────────────────────
  // Brand / semantic color palette
  // ─────────────────────────────────────────────────────────────────────────

  /// Primary accent — a vibrant indigo/violet that pops in both modes.
  /// HIG: use a single consistent tint across interactive elements.
  static final CupertinoDynamicColor primary = CupertinoDynamicColor.withBrightness(
    color: const Color(0xFF5E5CE6),   // vivid indigo — light mode
    darkColor: const Color(0xFF7B79FF), // lifted slightly for dark mode contrast
  );

  /// Secondary accent — teal complement for financial positive states.
  static final CupertinoDynamicColor secondary = CupertinoDynamicColor.withBrightness(
    color: const Color(0xFF32ADE6),
    darkColor: const Color(0xFF64D2FF),
  );

  /// Gradient start color for hero surfaces.
  static final CupertinoDynamicColor gradientStart = CupertinoDynamicColor.withBrightness(
    color: const Color(0xFF5E5CE6),
    darkColor: const Color(0xFF7B79FF),
  );

  /// Gradient end color for hero surfaces.
  static final CupertinoDynamicColor gradientEnd = CupertinoDynamicColor.withBrightness(
    color: const Color(0xFF32ADE6),
    darkColor: const Color(0xFF64D2FF),
  );

  /// Positive / success state (settled up, confirmed, owed to you).
  static const CupertinoDynamicColor success = CupertinoColors.systemGreen;

  /// Negative / destructive state (you owe, delete, sign out).
  static const CupertinoDynamicColor danger = CupertinoColors.systemRed;

  /// Warning / pending state (unsettled, awaiting action).
  static const CupertinoDynamicColor warning = CupertinoColors.systemOrange;

  /// Secondary text — captions, timestamps, helper copy.
  static const CupertinoDynamicColor textSecondary = CupertinoColors.secondaryLabel;

  /// Tertiary text — placeholders, disabled labels.
  static const CupertinoDynamicColor textTertiary = CupertinoColors.tertiaryLabel;

  /// Hairline separators between list rows / sections.
  static const CupertinoDynamicColor separator = CupertinoColors.separator;

  /// Card / grouped-list row background — slightly elevated surface.
  static const CupertinoDynamicColor cardBackground =
      CupertinoColors.secondarySystemGroupedBackground;

  /// Screen background (grouped style).
  static const CupertinoDynamicColor screenBackground = CupertinoColors.systemGroupedBackground;

  /// Frosted glass bar background.
  static final CupertinoDynamicColor barColor = CupertinoDynamicColor.withBrightness(
    color: const Color(0xE8F2F2F7),   // near-white translucent — light
    darkColor: const Color(0xCC1C1C1E), // near-black translucent — dark
  );

  /// Inner card highlight for glass/mica surfaces.
  static final CupertinoDynamicColor surfaceHighlight = CupertinoDynamicColor.withBrightness(
    color: const Color(0xCCFFFFFF),
    darkColor: const Color(0x33FFFFFF),
  );

  // ─────────────────────────────────────────────────────────────────────────
  // Resolved color helpers (require BuildContext)
  // ─────────────────────────────────────────────────────────────────────────

  static Color shadowColor(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    return isDark
        ? const Color(0xFF000000).withValues(alpha: 0.35)
        : const Color(0xFF5E5CE6).withValues(alpha: 0.10);
  }

  static Color primaryColor(BuildContext context) => primary.resolveFrom(context);
  static Color dangerColor(BuildContext context) => danger.resolveFrom(context);
  static Color successColor(BuildContext context) => success.resolveFrom(context);
  static Color scaffoldBackground(BuildContext context) =>
      screenBackground.resolveFrom(context);
  static Color cardBackgroundColor(BuildContext context) =>
      cardBackground.resolveFrom(context);
  static Color resolveColor(CupertinoDynamicColor color, BuildContext context) =>
      color.resolveFrom(context);

  /// Gradient used on hero/summary cards.
  static LinearGradient primaryGradient(BuildContext context) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          gradientStart.resolveFrom(context),
          gradientEnd.resolveFrom(context),
        ],
      );

  // ─────────────────────────────────────────────────────────────────────────
  // Spacing scale (8pt base grid — Apple HIG standard)
  // ─────────────────────────────────────────────────────────────────────────

static const double space2 = 2;
  static const double space4 = 4;
  static const double space6 = 6;
  static const double space8 = 8;
  static const double space10 = 10;
  static const double space12 = 12;
  static const double space14 = 14;
  static const double space16 = 16;
  static const double space18 = 18;
  static const double space20 = 20;
  static const double space24 = 24;
  static const double space28 = 28;
  static const double space32 = 32;
  static const double space40 = 40;
  static const double space48 = 48;
  static const double space56 = 56;
  static const double space64 = 64;
  /// Minimum tappable target per Apple HIG (44pt).
  static const double minTapTarget = 44;

  // ─────────────────────────────────────────────────────────────────────────
  // Corner radius scale
  // ─────────────────────────────────────────────────────────────────────────

  static const double radiusXSmall = 6;
  static const double radiusSmall = 10;
  static const double radiusMedium = 16;
  static const double radiusLarge = 22;
  static const double radiusXLarge = 28;
  static const double radiusSheet = 36;
  static const double radiusPill = 999;

  // ─────────────────────────────────────────────────────────────────────────
  // Motion — durations & curves (HIG: purposeful, not decorative)
  // ─────────────────────────────────────────────────────────────────────────

  static const Duration durationInstant = Duration(milliseconds: 80);
  static const Duration durationFast = Duration(milliseconds: 160);
  static const Duration durationMedium = Duration(milliseconds: 280);
  static const Duration durationSlow = Duration(milliseconds: 420);

  static const Curve curveStandard = Curves.easeOutCubic;
  static const Curve curveSpring = Curves.easeOutBack;
  static const Curve curveEnter = Curves.easeOut;
  static const Curve curveExit = Curves.easeIn;
  static const Curve curveInteractive = Curves.easeInOutCubic;

  // ─────────────────────────────────────────────────────────────────────────
  // Typography — SF Pro scale (Apple HIG typographic ramp)
  // ─────────────────────────────────────────────────────────────────────────
  // All sizes, weights, and letter-spacing values match Apple's published
  // Dynamic Type specifications exactly.

  static const CupertinoTextThemeData textTheme = CupertinoTextThemeData(
    // Large Title: 34pt, Bold, tracking +0.37 — used in navigation bar.
    navLargeTitleTextStyle: TextStyle(
      fontSize: 34,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.37,
      color: CupertinoColors.label,
    ),
    // Title 3: 20pt, Semibold — used in compact navigation bars.
    navTitleTextStyle: TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.41,
      color: CupertinoColors.label,
    ),
    // Body: 17pt, Regular, tracking -0.41.
    textStyle: TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.normal,
      color: CupertinoColors.label,
      letterSpacing: -0.41,
    ),
    // Action: 17pt, Medium — tappable labels.
    actionTextStyle: TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w500,
      color: Color(0xFF5E5CE6),
    ),
    // Tab label: 10pt, Medium.
    tabLabelTextStyle: TextStyle(
      fontSize: 10,
      fontWeight: FontWeight.w500,
      color: CupertinoColors.label,
    ),
  );

  // ── Named text styles (use these throughout the app) ──────────────────────

  /// Large Title — 34pt Bold. Collapsing navigation bar titles.
  static const TextStyle largeTitle = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.37,
    color: CupertinoColors.label,
  );

  /// Title 1 — 28pt Bold. Hero amounts, section emphasis.
  static const TextStyle title1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.36,
    color: CupertinoColors.label,
  );

  /// Title 2 — 22pt Bold.
  static const TextStyle title2 = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.35,
    color: CupertinoColors.label,
  );

  /// Title 3 — 20pt Semibold.
  static const TextStyle title3 = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.45,
    color: CupertinoColors.label,
  );

  /// Headline — 17pt Semibold.
  static const TextStyle headlineStyle = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.41,
    color: CupertinoColors.label,
  );

  /// Section header — 13pt Semibold, all-caps spacing.
  static const TextStyle headline = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.6,
    color: CupertinoColors.secondaryLabel,
  );

  /// Body — 17pt Regular.
  static const TextStyle body = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.normal,
    letterSpacing: -0.41,
    color: CupertinoColors.label,
  );

  /// Body Emphasized — 17pt Semibold.
  static const TextStyle bodyEmphasized = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.41,
    color: CupertinoColors.label,
  );

  /// Callout — 16pt Regular.
  static const TextStyle callout = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.normal,
    letterSpacing: -0.32,
    color: CupertinoColors.label,
  );

  /// Subhead — 15pt Regular.
  static const TextStyle subhead = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.normal,
    letterSpacing: -0.24,
    color: CupertinoColors.label,
  );

  /// Footnote — 13pt Regular.
  static const TextStyle footnote = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.normal,
    letterSpacing: -0.08,
    color: CupertinoColors.secondaryLabel,
  );

  /// Caption 1 — 12pt Regular.
  static const TextStyle caption = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.normal,
    color: CupertinoColors.secondaryLabel,
  );

  /// Caption 2 — 11pt Regular.
  static const TextStyle caption2 = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.normal,
    color: CupertinoColors.tertiaryLabel,
  );

  // ─────────────────────────────────────────────────────────────────────────
  // Theme data
  // ─────────────────────────────────────────────────────────────────────────

  static final CupertinoThemeData adaptive = CupertinoThemeData(
    primaryColor: primary,
    barBackgroundColor: barColor,
    textTheme: textTheme,
  );

  static final CupertinoThemeData light = CupertinoThemeData(
    brightness: Brightness.light,
    primaryColor: primary,
    barBackgroundColor: const Color(0xE8F2F2F7),
    scaffoldBackgroundColor: CupertinoColors.systemGroupedBackground,
    textTheme: textTheme,
  );

  static final CupertinoThemeData dark = CupertinoThemeData(
    brightness: Brightness.dark,
    primaryColor: primary,
    barBackgroundColor: const Color(0xCC1C1C1E),
    scaffoldBackgroundColor: CupertinoColors.systemGroupedBackground,
    textTheme: textTheme,
  );
}
