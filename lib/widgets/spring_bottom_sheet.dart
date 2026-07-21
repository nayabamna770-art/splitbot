import 'package:flutter/cupertino.dart';
import 'package:flutter/physics.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import 'liquid_glass_blur.dart';

class CupertinoSpringBottomSheet extends StatefulWidget {
  const CupertinoSpringBottomSheet({
    super.key,
    required this.child,
    this.title,
  });

  final Widget child;
  final String? title;

  static Future<T?> show<T>(BuildContext context, {required Widget child, String? title}) {
    return Navigator.of(context, rootNavigator: true).push<T>(
      PageRouteBuilder<T>(
        opaque: false,
        barrierDismissible: true,
        barrierColor: CupertinoColors.black.withValues(alpha: 0.4),
        pageBuilder: (context, animation, secondaryAnimation) =>
            CupertinoSpringBottomSheet(title: title, child: child),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final offsetAnimation = animation.drive(
            Tween<Offset>(
              begin: const Offset(0.0, 1.0),
              end: Offset.zero,
            ),
          );
          return SlideTransition(position: offsetAnimation, child: child);
        },
      ),
    );
  }

  @override
  State<CupertinoSpringBottomSheet> createState() => _CupertinoSpringBottomSheetState();
}

class _CupertinoSpringBottomSheetState extends State<CupertinoSpringBottomSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  double _dragOffset = 0.0;
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(vsync: this);
    _controller.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    if (_isDismissing) return;
    setState(() {
      _dragOffset += details.primaryDelta!;
      if (_dragOffset < 0.0) _dragOffset = 0.0;
    });
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    if (_isDismissing) return;
    final velocity = details.primaryVelocity ?? 0.0;
    if (velocity > 300.0 || _dragOffset > 150.0) {
      _isDismissing = true;
      AppHaptics.light();
      final spring = SpringDescription(mass: 1.0, stiffness: 180.0, damping: 22.0);
      final simulation = SpringSimulation(
        spring,
        _dragOffset,
        MediaQuery.of(context).size.height,
        velocity,
      );
      _controller.animateWith(simulation).then((_) {
        if (mounted) Navigator.of(context).pop();
      });
    } else {
      final spring = SpringDescription(mass: 1.0, stiffness: 220.0, damping: 18.0);
      final simulation = SpringSimulation(
        spring,
        _dragOffset,
        0.0,
        velocity,
      );
      _controller.animateWith(simulation).then((_) {
        if (mounted) {
          setState(() {
            _dragOffset = 0.0;
          });
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentOffset = _controller.isAnimating ? _controller.value : _dragOffset;
    final theme = CupertinoTheme.of(context);
    final isDark = theme.brightness == Brightness.dark ||
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;

    return Align(
      alignment: Alignment.bottomCenter,
      child: Transform.translate(
        offset: Offset(0.0, currentOffset),
        child: GestureDetector(
          onVerticalDragUpdate: _onVerticalDragUpdate,
          onVerticalDragEnd: _onVerticalDragEnd,
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppTheme.radiusSheet),
            ),
            child: LiquidGlassBlur(
              child: Container(
                decoration: BoxDecoration(
                  color: (isDark
                          ? CupertinoColors.black
                          : CupertinoColors.white)
                      .withValues(alpha: 0.35),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppTheme.radiusSheet),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: CupertinoColors.black.withValues(alpha: isDark ? 0.3 : 0.1),
                      blurRadius: 10,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: AppTheme.space8),
                          width: 40,
                          height: 5,
                          decoration: BoxDecoration(
                            color: CupertinoColors.systemGrey3.resolveFrom(context),
                            borderRadius: BorderRadius.circular(2.5),
                          ),
                        ),
                      ),
                      if (widget.title != null) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppTheme.space16,
                            0,
                            AppTheme.space16,
                            AppTheme.space12,
                          ),
                          child: Text(
                            widget.title!,
                            textAlign: TextAlign.center,
                            style: AppTheme.bodyEmphasized.copyWith(
                              fontSize: 18,
                              color: theme.textTheme.textStyle.color,
                            ),
                          ),
                        ),
                        Container(
                          height: 0.5,
                          color: AppTheme.separator.resolveFrom(context),
                        ),
                      ],
                      Flexible(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: widget.child,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}