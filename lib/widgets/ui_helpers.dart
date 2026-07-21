import 'package:flutter/cupertino.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import 'user_avatar.dart';

// ─────────────────────────────────────────────────────────────────────────────
// CupertinoSeparator
// ─────────────────────────────────────────────────────────────────────────────

/// Hairline divider matching iOS grouped lists.
class CupertinoSeparator extends StatelessWidget {
  const CupertinoSeparator({super.key, this.indent = 0});

  final double indent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: indent),
      child: Container(
        height: 0.5,
        color: AppTheme.separator.resolveFrom(context),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SectionCard — redesigned with richer visual depth
// ─────────────────────────────────────────────────────────────────────────────

/// Rounded grouped card with optional uppercase header. Redesigned to feature
/// a more polished surface with subtle inner border highlight (mica/glass
/// appearance) following Apple HIG depth principles.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    this.header,
    this.footer,
    required this.child,
    this.padding,
    this.animate = true,
    this.gradient,
    this.accentColor,
  });

  final String? header;
  final String? footer;
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final bool animate;

  /// Optional gradient background — used for hero/summary cards.
  final Gradient? gradient;

  /// Optional accent for the header label.
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final isDark = CupertinoTheme.brightnessOf(context) == Brightness.dark;

    final card = Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppTheme.space16,
        vertical: AppTheme.space6,
      ),
      decoration: BoxDecoration(
        gradient: gradient,
        color: gradient == null ? AppTheme.cardBackgroundColor(context) : null,
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: Border.all(
          color: isDark
              ? const Color(0xFF38383A)
              : const Color(0xFFE5E5EA),
          width: 0.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.shadowColor(context),
            blurRadius: 20,
            offset: const Offset(0, 4),
            spreadRadius: 0,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        child: Padding(
          padding: padding ?? const EdgeInsets.all(AppTheme.space16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (header != null) ...[
                Text(
                  header!,
                  style: AppTheme.headline.copyWith(
                    color: accentColor ?? AppTheme.textSecondary.resolveFrom(context),
                  ),
                ),
                const SizedBox(height: AppTheme.space8),
              ],
              child,
              if (footer != null) ...[
                const SizedBox(height: AppTheme.space8),
                Text(footer!, style: AppTheme.caption),
              ],
            ],
          ),
        ),
      ),
    );

    if (!animate) return card;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: AppTheme.durationMedium,
      curve: AppTheme.curveEnter,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 8),
          child: child,
        ),
      ),
      child: card,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// HeroBalanceCard — gradient summary card for dashboard
// ─────────────────────────────────────────────────────────────────────────────

/// A full-width gradient card for displaying a hero amount (e.g. total group
/// balance). Uses the primary brand gradient as the background.
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.child,
    this.padding,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppTheme.space16,
        vertical: AppTheme.space8,
      ),
      padding: padding ?? const EdgeInsets.all(AppTheme.space20),
      decoration: BoxDecoration(
        gradient: AppTheme.primaryGradient(context),
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.resolveFrom(context).withValues(alpha: 0.40),
            blurRadius: 24,
            offset: const Offset(0, 8),
            spreadRadius: 0,
          ),
        ],
      ),
      child: child,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// AvatarCard — redesigned avatar picker with ring and camera badge
// ─────────────────────────────────────────────────────────────────────────────

/// Tappable circular avatar with white ring, soft shadow, and camera badge.
class AvatarCard extends StatefulWidget {
  const AvatarCard({
    super.key,
    required this.onTap,
    this.url,
    this.name,
    this.size = 96,
    this.loading = false,
    this.semanticLabel = 'Group avatar, double tap to change',
    this.fallbackIcon = CupertinoIcons.person_3_fill,
  });

  final VoidCallback? onTap;
  final String? url;
  final String? name;
  final double size;
  final bool loading;
  final String semanticLabel;
  final IconData fallbackIcon;

  @override
  State<AvatarCard> createState() => _AvatarCardState();
}

class _AvatarCardState extends State<AvatarCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pressController = AnimationController(
    vsync: this,
    duration: AppTheme.durationFast,
  );

  @override
  void dispose() {
    _pressController.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails _) {
    if (widget.onTap == null || widget.loading) return;
    _pressController.forward();
  }

  void _onTapUp(TapUpDetails _) => _pressController.reverse();
  void _onTapCancel() => _pressController.reverse();

  void _onTap() {
    if (widget.onTap == null || widget.loading) return;
    AppHaptics.light();
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final scale = Tween<double>(begin: 1, end: 0.95).animate(
      CurvedAnimation(parent: _pressController, curve: AppTheme.curveStandard),
    );

    return Semantics(
      label: widget.semanticLabel,
      button: true,
      child: GestureDetector(
        onTapDown: _onTapDown,
        onTapUp: _onTapUp,
        onTapCancel: _onTapCancel,
        onTap: _onTap,
        child: AnimatedBuilder(
          animation: scale,
          builder: (context, child) =>
              Transform.scale(scale: scale.value, child: child),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppTheme.primaryGradient(context),
                  boxShadow: [
                    BoxShadow(
                      color:
                          AppTheme.primary.resolveFrom(context).withValues(alpha: 0.35),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(3),
                child: ClipOval(
                  child: widget.loading
                      ? Container(
                          color: AppTheme.cardBackground.resolveFrom(context),
                          child: const Center(child: CupertinoActivityIndicator()),
                        )
                      : UserAvatar(
                          url: widget.url,
                          name: widget.name,
                          size: widget.size,
                          fallbackIcon: widget.fallbackIcon,
                        ),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.all(AppTheme.space6),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor(context),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: CupertinoColors.systemBackground.resolveFrom(context),
                      width: 2.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primary.resolveFrom(context).withValues(alpha: 0.40),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: const Icon(
                    CupertinoIcons.camera_fill,
                    size: 13,
                    color: CupertinoColors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PillButton — custom pill-shaped action button with icon + label
// ─────────────────────────────────────────────────────────────────────────────

/// Pill-shaped button with optional leading icon. Can use solid fill or
/// tinted transparent fill. Respects HIG 44pt minimum tap target.
class PillButton extends StatefulWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.filled = true,
    this.color,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool filled;
  final Color? color;
  final String? semanticLabel;

  @override
  State<PillButton> createState() => _PillButtonState();
}

class _PillButtonState extends State<PillButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final accent = widget.color ?? AppTheme.primaryColor(context);
    final bg = widget.filled ? accent : accent.withValues(alpha: 0.14);
    final fg = widget.filled ? CupertinoColors.white : accent;

    return Semantics(
      label: widget.semanticLabel ?? widget.label,
      button: true,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          AppHaptics.light();
          widget.onPressed?.call();
        },
        child: AnimatedScale(
          scale: _pressed ? 0.96 : 1.0,
          duration: AppTheme.durationInstant,
          curve: AppTheme.curveStandard,
          child: AnimatedOpacity(
            opacity: widget.onPressed == null ? 0.5 : (_pressed ? 0.88 : 1.0),
            duration: AppTheme.durationInstant,
            child: Container(
              constraints: const BoxConstraints(minHeight: AppTheme.minTapTarget),
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.space20,
                vertical: AppTheme.space12,
              ),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                boxShadow: widget.filled
                    ? [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.30),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.icon != null) ...[
                    Icon(widget.icon, color: fg, size: 17),
                    const SizedBox(width: AppTheme.space8),
                  ],
                  Text(
                    widget.label,
                    style: TextStyle(
                      color: fg,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// FloatingActionButtonCupertino — iOS-style FAB
// ─────────────────────────────────────────────────────────────────────────────

/// iOS-style circular FAB with gradient background and branded shadow.
class FloatingActionButtonCupertino extends StatefulWidget {
  const FloatingActionButtonCupertino({
    super.key,
    required this.onPressed,
    this.icon = CupertinoIcons.add,
    this.semanticLabel = 'Add',
  });

  final VoidCallback onPressed;
  final IconData icon;
  final String semanticLabel;

  @override
  State<FloatingActionButtonCupertino> createState() =>
      _FloatingActionButtonCupertinoState();
}

class _FloatingActionButtonCupertinoState
    extends State<FloatingActionButtonCupertino> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.semanticLabel,
      button: true,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          AppHaptics.light();
          widget.onPressed();
        },
        child: AnimatedScale(
          scale: _pressed ? 0.92 : 1,
          duration: AppTheme.durationFast,
          curve: AppTheme.curveSpring,
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppTheme.primaryGradient(context),
              boxShadow: [
                BoxShadow(
                  color:
                      AppTheme.primary.resolveFrom(context).withValues(alpha: 0.45),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: const Icon(
              CupertinoIcons.add,
              color: CupertinoColors.white,
              size: 26,
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// MemberRow — redesigned member list row
// ─────────────────────────────────────────────────────────────────────────────

/// Minimum-height tappable row for member lists. Follows HIG 44pt tap target.
class MemberRow extends StatelessWidget {
  const MemberRow({
    super.key,
    required this.name,
    required this.avatarUrl,
    this.subtitle,
    required this.trailing,
    required this.onTap,
    this.semanticLabel,
  });

  final String name;
  final String? avatarUrl;
  final String? subtitle;
  final Widget trailing;
  final VoidCallback onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel ?? name,
      button: true,
      child: CupertinoButton(
        padding: const EdgeInsets.symmetric(vertical: AppTheme.space6),
        onPressed: onTap,
        child: SizedBox(
          height: AppTheme.minTapTarget,
          child: Row(
            children: [
              UserAvatar(url: avatarUrl, name: name, size: 40),
              const SizedBox(width: AppTheme.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(name, style: AppTheme.bodyEmphasized),
                    if (subtitle != null)
                      Text(subtitle!, style: AppTheme.caption),
                  ],
                ),
              ),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// CategoryChip — small tinted badge
// ─────────────────────────────────────────────────────────────────────────────

/// Small pill chip for category labels or badges.
class CategoryChip extends StatelessWidget {
  const CategoryChip({
    super.key,
    required this.label,
    this.icon,
    this.color,
  });

  final String label;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? AppTheme.primaryColor(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.space8,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: accent),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: accent,
              letterSpacing: -0.1,
            ),
          ),
        ],
      ),
    );
  }
}

