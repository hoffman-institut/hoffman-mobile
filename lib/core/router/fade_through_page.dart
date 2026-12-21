import 'package:flutter/widgets.dart';
import 'package:hoffman/core/theme/app_motion.dart';

/// Page of a bottom tab: switching tabs fades through, the screen left
/// fading out first, then the new one fading in ([AppMotion.medium],
/// [AppMotion.standard]); no slide, no scale.
///
/// Only between two of these pages: under a screen pushed over a tab the
/// tab behaves as the `NoTransitionPage` it replaces (no fade of its own;
/// a platform page may still apply its own transition to it). Pass
/// [Duration.zero] as [duration] to switch at once (see [AppMotion.of]).
class FadeThroughPage<T> extends Page<T> {
  const FadeThroughPage({
    required this.child,
    required this.duration,
    super.key,
  });

  final Widget child;
  final Duration duration;

  /// Share of the switch during which the old screen fades out; the new
  /// one fades in during the rest.
  static const double fadeOutEnd = 0.35;

  @override
  Route<T> createRoute(BuildContext context) => _FadeThroughRoute<T>(this);
}

class _FadeThroughRoute<T> extends PageRoute<T> {
  _FadeThroughRoute(FadeThroughPage<T> page) : super(settings: page);

  FadeThroughPage<T> get _page => settings as FadeThroughPage<T>;

  static final Animatable<double> _fadeIn = CurveTween(
    curve: const Interval(
      FadeThroughPage.fadeOutEnd,
      1,
      curve: AppMotion.standard,
    ),
  );

  static final Animatable<double> _fadeOut = Tween<double>(begin: 1, end: 0)
      .chain(
        CurveTween(
          curve: const Interval(
            0,
            FadeThroughPage.fadeOutEnd,
            curve: AppMotion.standard,
          ),
        ),
      );

  @override
  Duration get transitionDuration => _page.duration;

  @override
  Duration get reverseTransitionDuration => _page.duration;

  @override
  bool get maintainState => true;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  /// This tab's fade out: follows the secondary animation only while
  /// another tab comes over it, fully opaque under any other route.
  final ProxyAnimation _fadeOutOpacity = ProxyAnimation(
    kAlwaysCompleteAnimation,
  );

  @override
  void didChangeNext(Route<dynamic>? nextRoute) {
    super.didChangeNext(nextRoute);
    _fadeOutOpacity.parent = nextRoute is _FadeThroughRoute
        ? secondaryAnimation!.drive(_fadeOut)
        : kAlwaysCompleteAnimation;
  }

  // An old detail screen under the incoming tab stays still (it is removed
  // once the tab has faded in) instead of running its own exit.
  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) =>
      previousRoute is _FadeThroughRoute;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: _page.child,
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: _fadeOutOpacity,
      child: FadeTransition(opacity: animation.drive(_fadeIn), child: child),
    );
  }
}
