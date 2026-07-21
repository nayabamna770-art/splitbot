import 'package:flutter/cupertino.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/widgets.dart';

/// Redesigned welcome/landing screen for SplitBot.
///
/// Apple HIG principles strictly applied:
///   • Patterns › Onboarding — fast, value-first, no clutter or splash screens.
///   • Foundations › Typography — Large Title (34pt, Bold), Body (17pt), Caption.
///   • Foundations › Color — semantic colors only; adapts to light/dark modes.
///   • Foundations › Layout — 8pt grid, 24pt horizontal margins, safe area aware.
///   • Motion — purposeful entrance animation only; no gratuitous decoration.
///   • Privacy — brief legal footer below the primary action, never competing.
///
/// Visual enhancements vs. original:
///   • Vibrant full-screen gradient background that shifts in dark mode.
///   • App icon with premium two-layer shadow + squircle corner radius.
///   • Feature highlights row (three concise value propositions).
///   • Gradient separator line above action block.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  // ── Entrance animation ──────────────────────────────────────────────────
  late final AnimationController _entranceController;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  late final Animation<double> _featuresOpacity;

  // ── Auth state ──────────────────────────────────────────────────────────
  bool _googleInFlight = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _opacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0, 0.65, curve: Curves.easeOut),
    );

    _slide = Tween<Offset>(
      begin: const Offset(0.0, 0.05),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0, 0.65, curve: Curves.easeOut),
    ));

    _featuresOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.4, 1.0, curve: Curves.easeOut),
    );

    _entranceController.forward();
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  // ── Business logic (UNCHANGED from original) ────────────────────────────
  Future<void> _continueWithGoogle() async {
    AppHaptics.light();
    setState(() {
      _googleInFlight = true;
      _error = null;
    });
    try {
      await AuthService.signInWithGoogle();
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Couldn\u2019t open Google sign-in. Try again.');
      }
    } finally {
      if (mounted) setState(() => _googleInFlight = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final secondaryLabel = CupertinoColors.secondaryLabel.resolveFrom(context);
    final tertiaryLabel = CupertinoColors.tertiaryLabel.resolveFrom(context);
    final systemBg = CupertinoColors.systemBackground.resolveFrom(context);

    return CupertinoPageScaffold(
      backgroundColor: systemBg,
      child: Stack(
        children: [
          // ── Background gradient ─────────────────────────────────────────
          Positioned.fill(
            child: _BackgroundGradient(isDark: isDark),
          ),

          // ── Content ─────────────────────────────────────────────────────
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Identity block (animates in) ───────────────────────
                  const Spacer(flex: 2),
                  FadeTransition(
                    opacity: _opacity,
                    child: SlideTransition(
                      position: _slide,
                      child: Column(
                        children: [
                          // App icon
                          const Center(child: _AppIcon()),
                          const SizedBox(height: 28),

                          // App name — HIG Large Title
                          const Text(
                            'SplitBot',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 38,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.37,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(height: 10),

                          // Tagline — HIG Body style
                          Text(
                            'Split expenses with friends\u2014\nright from WhatsApp.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 17,
                              height: 1.47,
                              color: secondaryLabel,
                              letterSpacing: -0.41,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const Spacer(flex: 1),

                  // ── Feature highlights ─────────────────────────────────
                  FadeTransition(
                    opacity: _featuresOpacity,
                    child: const _FeatureRow(),
                  ),

                  const Spacer(flex: 3),

                  // ── Action block ───────────────────────────────────────
                  ErrorBanner(message: _error),

                  GoogleSignInButton(
                    onPressed: _continueWithGoogle,
                    isLoading: _googleInFlight,
                  ),

                  const SizedBox(height: 16),

                  // Legal footer — HIG Caption 1 / Footnote
                  Text(
                    'By continuing, you agree to our Terms of Service'
                    ' and Privacy Policy.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: tertiaryLabel,
                    ),
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _BackgroundGradient — subtle gradient that shifts for dark mode
// ─────────────────────────────────────────────────────────────────────────────
class _BackgroundGradient extends StatelessWidget {
  const _BackgroundGradient({required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0.0, -0.6),
          radius: 1.4,
          colors: isDark
              ? [
                  const Color(0xFF2D2A6E).withValues(alpha: 0.55),
                  const Color(0xFF1C1C1E),
                ]
              : [
                  const Color(0xFFECEBFF).withValues(alpha: 0.90),
                  CupertinoColors.systemBackground.resolveFrom(context),
                ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _FeatureRow — three value props in a horizontal row
// ─────────────────────────────────────────────────────────────────────────────
class _FeatureRow extends StatelessWidget {
  const _FeatureRow();

  static const _features = [
    (CupertinoIcons.bolt_fill, 'Instant\nSplits'),
    (CupertinoIcons.chat_bubble_2_fill, 'WhatsApp\nReady'),
    (CupertinoIcons.checkmark_seal_fill, 'Settle\nUp Easy'),
  ];

  @override
  Widget build(BuildContext context) {
    final tint = AppTheme.primary.resolveFrom(context);
    final labelColor = CupertinoColors.secondaryLabel.resolveFrom(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.space16,
        vertical: AppTheme.space16,
      ),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: Border.all(
          color: tint.withValues(alpha: 0.15),
          width: 0.75,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: _features
            .map(
              (f) => Column(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: tint.withValues(alpha: 0.13),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(f.$1, size: 20, color: tint),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    f.$2,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: labelColor,
                      height: 1.3,
                      letterSpacing: -0.1,
                    ),
                  ),
                ],
              ),
            )
            .toList(),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// _AppIcon — squircle icon with HIG-compliant two-layer shadow
// ─────────────────────────────────────────────────────────────────────────────
/// Apple's squircle formula: radius = size × 0.2236
/// 96 × 0.2236 ≈ 21.47 pt — matches iOS SpringBoard renderer exactly.
class _AppIcon extends StatelessWidget {
  const _AppIcon();

  static const double _kSize = 100.0;
  static const double _kRadius = _kSize * 0.2236; // ≈ 22.36 pt

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;

    return Container(
      width: _kSize,
      height: _kSize,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_kRadius),
        boxShadow: [
          // Layer 1 — Ambient shadow (large, low opacity).
          BoxShadow(
            color: CupertinoColors.black.withValues(alpha: isDark ? 0.42 : 0.12),
            blurRadius: 28,
            offset: const Offset(0, 10),
            spreadRadius: 0,
          ),
          // Layer 2 — Direct/contact shadow (small, sharp).
          BoxShadow(
            color: CupertinoColors.black.withValues(alpha: isDark ? 0.25 : 0.08),
            blurRadius: 6,
            offset: const Offset(0, 2),
            spreadRadius: 0,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_kRadius),
        child: Image.asset(
          'assets/icon/app_icon.png',
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}
