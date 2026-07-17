import 'package:flutter/cupertino.dart';

/// A mixin that helps StatefulWidgets defer heavy operations or state changes
/// until the page transition animation (entrance animation) is fully completed.
///
/// This is crucial for maintaining a buttery smooth 120Hz/144Hz refresh rate
/// during Cupertino push/pop slide transitions, preventing jank caused by
/// mid-animation build/layout passes of large lists.
mixin RouteTransitionMixin<T extends StatefulWidget> on State<T> {
  bool _transitionCompleted = false;

  /// Whether the entrance transition has finished.
  bool get transitionCompleted => _transitionCompleted;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _checkTransition();
  }

  void _checkTransition() {
    if (_transitionCompleted) return;
    final route = ModalRoute.of(context);
    if (route == null || route.animation == null) {
      _transitionCompleted = true;
      onTransitionComplete();
      return;
    }

    if (route.animation!.isCompleted) {
      _transitionCompleted = true;
      onTransitionComplete();
    } else {
      route.animation!.addStatusListener(_handleStatus);
    }
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed || status == AnimationStatus.dismissed) {
      final route = ModalRoute.of(context);
      route?.animation?.removeStatusListener(_handleStatus);
      if (mounted) {
        setState(() {
          _transitionCompleted = true;
        });
        onTransitionComplete();
      }
    }
  }

  /// Callback invoked exactly when the entrance animation finishes.
  /// Override this in your State class to trigger deferred UI builds or updates.
  void onTransitionComplete() {}

  @override
  void dispose() {
    final route = ModalRoute.of(context);
    route?.animation?.removeStatusListener(_handleStatus);
    super.dispose();
  }
}
