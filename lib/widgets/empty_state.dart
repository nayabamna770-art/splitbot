import 'package:flutter/cupertino.dart';
import '../core/theme.dart';

/// Redesigned empty state: prominent icon in a gradient-edged circle,
/// expressive typography, and an optional branded pill action button.
///
/// Apple HIG: "Avoid displaying an empty state — design for the useful case.
/// When content is unavailable, provide an informative message and a clear
/// call to action." This widget implements that exactly.
class EmptyState extends StatefulWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.title,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String? title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  State<EmptyState> createState() => _EmptyStateState();
}

class _EmptyStateState extends State<EmptyState>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppTheme.durationSlow,
  )..forward();

  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller,
    curve: AppTheme.curveEnter,
  );

  late final Animation<double> _scale = Tween<double>(begin: 0.88, end: 1)
      .animate(CurvedAnimation(parent: _controller, curve: AppTheme.curveSpring));

  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.05),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _controller, curve: AppTheme.curveEnter));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tint = AppTheme.primary.resolveFrom(context);

    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(
        position: _slide,
        child: ScaleTransition(
          scale: _scale,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTheme.space32,
              vertical: AppTheme.space48,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ── Icon container with layered glow ──────────────────────
                Semantics(
                  label: widget.title ?? widget.message,
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppTheme.primaryGradient(context).scale(0.18),
                      boxShadow: [
                        BoxShadow(
                          color: tint.withValues(alpha: 0.20),
                          blurRadius: 24,
                          spreadRadius: 4,
                        ),
                      ],
                    ),
                    child: Icon(widget.icon, size: 42, color: tint),
                  ),
                ),

                const SizedBox(height: AppTheme.space24),

                // ── Title ─────────────────────────────────────────────────
                if (widget.title != null) ...[
                  Text(
                    widget.title!,
                    textAlign: TextAlign.center,
                    style: AppTheme.title3.copyWith(
                      color: CupertinoColors.label.resolveFrom(context),
                    ),
                  ),
                  const SizedBox(height: AppTheme.space8),
                ],

                // ── Message ───────────────────────────────────────────────
                Text(
                  widget.message,
                  textAlign: TextAlign.center,
                  style: AppTheme.callout.copyWith(
                    color: CupertinoColors.secondaryLabel.resolveFrom(context),
                    height: 1.45,
                  ),
                ),

                // ── Action button ─────────────────────────────────────────
                if (widget.actionLabel != null && widget.onAction != null) ...[
                  const SizedBox(height: AppTheme.space28),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: widget.onAction,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTheme.space24,
                        vertical: AppTheme.space12,
                      ),
                      decoration: BoxDecoration(
                        gradient: AppTheme.primaryGradient(context),
                        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                        boxShadow: [
                          BoxShadow(
                            color: tint.withValues(alpha: 0.35),
                            blurRadius: 14,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Text(
                        widget.actionLabel!,
                        style: const TextStyle(
                          color: CupertinoColors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Convenience extension — scales gradient opacity.
extension on LinearGradient {
  LinearGradient scale(double opacity) => LinearGradient(
        begin: begin,
        end: end,
        colors: colors.map((c) => c.withValues(alpha: opacity)).toList(),
      );
}

// Keep the constant accessible elsewhere.
extension _Space on AppTheme {
  static const double space28 = 28;
}