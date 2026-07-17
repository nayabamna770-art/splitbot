import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';

class LiquidGlassBlur extends StatelessWidget {
  const LiquidGlassBlur({
    super.key,
    required this.child,
    this.color,
  });

  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final isIOS = defaultTargetPlatform == TargetPlatform.iOS;
    final blurSigma = isIOS ? 20.0 : 8.0;
    final opacity = isIOS ? 0.65 : 0.88;

    final themeColor = color ?? CupertinoTheme.of(context).barBackgroundColor;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          color: themeColor.withValues(alpha: opacity),
          child: child,
        ),
      ),
    );
  }
}
