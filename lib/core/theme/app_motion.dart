import 'package:flutter/widgets.dart';

/// Motion tokens: the only durations and curves the app animates with.
///
/// Nothing bounces or flies in: fades, a 0.96 → 1 scale of the splash logo
/// and a small rise of list cards. There is no Figma mockup for motion;
/// ТЗ 5.1.1 only asks for the logo animation of the splash.
///
/// Widgets read the durations through [of], which zeroes them when the
/// system asks to reduce motion ([MediaQuery.disableAnimationsOf]): screens
/// then switch without animation.
abstract final class AppMotion {
  static const Duration short = Duration(milliseconds: 200);
  static const Duration medium = Duration(milliseconds: 300);
  static const Duration long = Duration(milliseconds: 400);

  /// For changes on screen: fades between two states, page switches.
  static const Curve standard = Curves.easeInOut;

  /// For things that appear and settle: the logo, cards, progress fill.
  static const Curve decelerate = Curves.easeOutCubic;

  /// Delay between two cards of a list appearing one after another.
  static const Duration staggerStep = Duration(milliseconds: 40);

  /// Only the first cards of a list are staggered; the rest are static.
  static const int staggerMaxItems = 8;

  /// How far a card rises while it appears, in logical pixels.
  static const double entranceOffset = 10;

  /// The durations for the current [MediaQuery]: all zero when animations
  /// are disabled.
  static AppMotionDurations of(BuildContext context) => durations(
    reduceMotion: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
  );

  static AppMotionDurations durations({required bool reduceMotion}) =>
      reduceMotion ? AppMotionDurations.none : AppMotionDurations.standard;
}

/// [AppMotion]'s durations, as resolved by [AppMotion.of].
enum AppMotionDurations {
  standard(
    short: AppMotion.short,
    medium: AppMotion.medium,
    long: AppMotion.long,
    staggerStep: AppMotion.staggerStep,
  ),
  none(
    short: Duration.zero,
    medium: Duration.zero,
    long: Duration.zero,
    staggerStep: Duration.zero,
  );

  AppMotionDurations({
    required this.short,
    required this.medium,
    required this.long,
    required this.staggerStep,
  });

  final Duration short;
  final Duration medium;
  final Duration long;
  final Duration staggerStep;

  bool get isReduced => this == none;
}
