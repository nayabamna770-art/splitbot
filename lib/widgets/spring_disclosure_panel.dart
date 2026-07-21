import 'dart:math';
import 'package:flutter/cupertino.dart';

import '../core/theme.dart';

class SpringDisclosurePanel extends StatelessWidget {
  const SpringDisclosurePanel({
    super.key,
    required this.isExpanded,
    required this.child,
    this.duration = AppTheme.durationSlow,
  });

  final bool isExpanded;
  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: duration,
      curve: const CupertinoSpringCurve(),
      alignment: Alignment.topCenter,
      child: AnimatedOpacity(
        duration: duration,
        curve: isExpanded ? AppTheme.curveEnter : AppTheme.curveExit,
        opacity: isExpanded ? 1.0 : 0.0,
        child: isExpanded
            ? child
            : const SizedBox(width: double.infinity, height: 0),
      ),
    );
  }
}

class CupertinoSpringCurve extends Curve {
  const CupertinoSpringCurve();

  @override
  double transformInternal(double t) {
    // Spring simulation curve: 1.0 - e^(-6t) * cos(12t)
    return 1.0 - exp(-6.0 * t) * cos(12.0 * t);
  }
}
