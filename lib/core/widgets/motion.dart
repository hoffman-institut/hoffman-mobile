import 'package:flutter/widgets.dart';
import 'package:hoffman/core/theme/app_motion.dart';

/// What a loaded screen shows: the key of [SliverFadeSwitcher]'s content.
enum ContentState {
  loading,
  error,
  data;

  /// Data wins over an error (a failed refresh keeps the stale data).
  static ContentState from({required bool hasData, required bool hasError}) =>
      hasData
      ? ContentState.data
      : hasError
      ? ContentState.error
      : ContentState.loading;
}

/// Fades a screen's content sliver in when its [state] changes, e.g. from
/// the spinner to the loaded list ([AppMotion.medium], [AppMotion.standard]).
///
/// Only a change of [state] animates: rebuilding with the same state, such
/// as fresh data after a pull to refresh, swaps the sliver in place. The
/// first state shows without animation. Slivers cannot be stacked, so the
/// previous state leaves at once and only the new one fades in.
class SliverFadeSwitcher extends StatelessWidget {
  const SliverFadeSwitcher({
    required this.state,
    required this.sliver,
    super.key,
  });

  final ContentState state;
  final Widget sliver;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: AppMotion.of(context).medium,
      switchInCurve: AppMotion.standard,
      switchOutCurve: AppMotion.standard,
      layoutBuilder: (current, previous) =>
          current ?? const SliverToBoxAdapter(),
      transitionBuilder: (child, animation) =>
          SliverFadeTransition(opacity: animation, sliver: child),
      child: KeyedSubtree(key: ValueKey(state), child: sliver),
    );
  }
}

/// Plays the entrance of the [StaggeredEntranceItem]s below it once, when
/// it is first built: each of the first [AppMotion.staggerMaxItems] items
/// fades in rising by [AppMotion.entranceOffset], [AppMotion.staggerStep]
/// after the one before. The whole entrance lasts at most 600ms.
///
/// Rebuilds, scrolling and items added later do not replay it: the items
/// share this widget's single animation, which runs only once.
class StaggeredEntrance extends StatefulWidget {
  const StaggeredEntrance({required this.child, super.key});

  final Widget child;

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  AppMotionDurations _durations = AppMotionDurations.none;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    _durations = AppMotion.of(context);
    final total =
        _durations.staggerStep * (AppMotion.staggerMaxItems - 1) +
        _durations.medium;
    final controller = AnimationController(vsync: this, duration: total);
    _controller = controller;
    if (_durations.isReduced) {
      controller.value = 1;
    } else {
      controller.forward();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _StaggerScope(
      animation: _controller!,
      durations: _durations,
      child: widget.child,
    );
  }
}

class _StaggerScope extends InheritedWidget {
  const _StaggerScope({
    required this.animation,
    required this.durations,
    required super.child,
  });

  final AnimationController animation;
  final AppMotionDurations durations;

  @override
  bool updateShouldNotify(_StaggerScope oldWidget) =>
      animation != oldWidget.animation || durations != oldWidget.durations;
}

/// The [index]-th item of the nearest [StaggeredEntrance]. Without one, or
/// past [AppMotion.staggerMaxItems], it shows [child] as is.
class StaggeredEntranceItem extends StatelessWidget {
  const StaggeredEntranceItem({
    required this.index,
    required this.child,
    super.key,
  });

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_StaggerScope>();
    if (scope == null ||
        scope.durations.isReduced ||
        index < 0 ||
        index >= AppMotion.staggerMaxItems) {
      return child;
    }

    final total = scope.animation.duration!.inMicroseconds;
    final start = (scope.durations.staggerStep * index).inMicroseconds;
    final end = start + scope.durations.medium.inMicroseconds;
    final progress = scope.animation.drive(
      CurveTween(
        curve: Interval(
          start / total,
          end / total,
          curve: AppMotion.decelerate,
        ),
      ),
    );

    return FadeTransition(
      opacity: progress,
      child: AnimatedBuilder(
        animation: progress,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, AppMotion.entranceOffset * (1 - progress.value)),
          child: child,
        ),
        child: child,
      ),
    );
  }
}
