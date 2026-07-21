import 'package:flutter/cupertino.dart';
import '../core/theme.dart';

/// Redesigned user avatar — soft gradient fallback with initials, subtle
/// border, and crisp shadow. Follows HIG guidance on visual identity.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.url,
    this.name,
    this.size = 36,
    this.fallbackIcon = CupertinoIcons.person_crop_circle_fill,
  });

  final String? url;
  final String? name;
  final double size;
  final IconData fallbackIcon;

  String? get _initials {
    final n = name?.trim();
    if (n == null || n.isEmpty) return null;
    final parts = n.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return null;
    final first = parts.first[0];
    final last = parts.length > 1 ? parts.last[0] : '';
    return (first + last).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final tint = AppTheme.primary.resolveFrom(context);
    final initials = _initials;

    // ── Fallback (gradient circle with initials or icon) ──────────────────
    Widget fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            tint.withValues(alpha: 0.25),
            tint.withValues(alpha: 0.10),
          ],
        ),
      ),
      alignment: Alignment.center,
      child: initials != null
          ? Text(
              initials,
              style: TextStyle(
                fontSize: size * 0.36,
                fontWeight: FontWeight.w600,
                color: tint,
                letterSpacing: -0.5,
              ),
            )
          : Icon(fallbackIcon, size: size * 0.58, color: tint),
    );

    // ── Real photo ────────────────────────────────────────────────────────
    Widget content;
    if (url == null || url!.isEmpty) {
      content = fallback;
    } else {
      content = ClipOval(
        child: Image.network(
          url!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback,
          frameBuilder: (context, child, frame, _) {
            if (frame == null) return fallback;
            return AnimatedOpacity(
              opacity: 1,
              duration: AppTheme.durationFast,
              child: child,
            );
          },
        ),
      );
    }

    return Semantics(
      label: name != null ? '$name\u2019s avatar' : 'Avatar',
      image: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: CupertinoColors.separator.resolveFrom(context),
            width: 0.5,
          ),
        ),
        child: ClipOval(child: content),
      ),
    );
  }
}
