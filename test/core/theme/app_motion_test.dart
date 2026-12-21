import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoffman/core/theme/index.dart';

void main() {
  group('AppMotion', () {
    test('durations are 200–400ms and the curves are the neutral ones', () {
      expect(AppMotion.short, const Duration(milliseconds: 200));
      expect(AppMotion.medium, const Duration(milliseconds: 300));
      expect(AppMotion.long, const Duration(milliseconds: 400));
      expect(AppMotion.standard, Curves.easeInOut);
      expect(AppMotion.decelerate, Curves.easeOutCubic);
    });

    test('the staggered entrance of 8 cards lasts at most 600ms', () {
      expect(AppMotion.staggerMaxItems, 8);
      expect(AppMotion.staggerStep.inMilliseconds, inInclusiveRange(40, 50));
      expect(AppMotion.entranceOffset, inInclusiveRange(8, 12));
      final total =
          AppMotion.staggerStep * (AppMotion.staggerMaxItems - 1) +
          AppMotion.medium;
      expect(total, lessThanOrEqualTo(const Duration(milliseconds: 600)));
    });

    test('reduced motion zeroes every duration', () {
      final reduced = AppMotion.durations(reduceMotion: true);
      expect(reduced.short, Duration.zero);
      expect(reduced.medium, Duration.zero);
      expect(reduced.long, Duration.zero);
      expect(reduced.staggerStep, Duration.zero);
      expect(reduced.isReduced, isTrue);

      final normal = AppMotion.durations(reduceMotion: false);
      expect(normal.short, AppMotion.short);
      expect(normal.medium, AppMotion.medium);
      expect(normal.long, AppMotion.long);
      expect(normal.staggerStep, AppMotion.staggerStep);
      expect(normal.isReduced, isFalse);
    });

    testWidgets('of() follows MediaQuery.disableAnimations', (tester) async {
      late AppMotionDurations durations;
      Widget probe({required bool disableAnimations}) => MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Builder(
          builder: (context) {
            durations = AppMotion.of(context);
            return const SizedBox();
          },
        ),
      );

      await tester.pumpWidget(probe(disableAnimations: true));
      expect(durations.medium, Duration.zero);
      expect(durations.long, Duration.zero);

      await tester.pumpWidget(probe(disableAnimations: false));
      expect(durations.medium, AppMotion.medium);
      expect(durations.long, AppMotion.long);
    });

    testWidgets('of() without a MediaQuery animates', (tester) async {
      late AppMotionDurations durations;
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            durations = AppMotion.of(context);
            return const SizedBox();
          },
        ),
      );
      expect(durations, AppMotionDurations.standard);
    });
  });
}
