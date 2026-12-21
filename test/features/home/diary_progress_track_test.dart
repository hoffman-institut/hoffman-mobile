import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoffman/core/theme/index.dart';
import 'package:hoffman/features/home/index.dart';

import '../../core/widgets/pump_themed.dart';

Widget _track(double value, {int totalDays = 100}) => SizedBox(
  width: 300,
  child: DiaryProgressTrack(totalDays: totalDays, value: value),
);

double _fill(WidgetTester tester) => tester
    .widget<FractionallySizedBox>(
      find.descendant(
        of: find.byType(DiaryProgressTrack),
        matching: find.byType(FractionallySizedBox),
      ),
    )
    .widthFactor!;

void main() {
  group('DiaryProgressTrack fill', () {
    testWidgets('fills up to the value in 400ms when shown', (tester) async {
      await pumpThemed(tester, _track(0.25));
      expect(_fill(tester), 0);

      await tester.pump(const Duration(milliseconds: 200));
      expect(_fill(tester), inExclusiveRange(0, 0.25));

      await tester.pump(const Duration(milliseconds: 200));
      expect(_fill(tester), 0.25);
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('a rebuild with the same value does not animate', (
      tester,
    ) async {
      await pumpThemed(tester, _track(0.25));
      await tester.pumpAndSettle();

      // Same value, another label: rebuilt, but the bar stays put.
      await pumpThemed(tester, _track(0.25, totalDays: 99));
      expect(find.text(HomeText.ofTotal(99)), findsOneWidget);
      expect(_fill(tester), 0.25);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('a new value animates from the current one', (tester) async {
      await pumpThemed(tester, _track(0.25));
      await tester.pumpAndSettle();

      await pumpThemed(tester, _track(0.5));
      expect(_fill(tester), 0.25);
      await tester.pump(const Duration(milliseconds: 200));
      expect(_fill(tester), inExclusiveRange(0.25, 0.5));
      await tester.pumpAndSettle();
      expect(_fill(tester), 0.5);
    });

    testWidgets('out-of-range values end clamped', (tester) async {
      await pumpThemed(tester, _track(1.7));
      await tester.pumpAndSettle();
      expect(_fill(tester), 1);
    });

    testWidgets('reduced motion shows the value at once', (tester) async {
      await pumpThemed(
        tester,
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: _track(0.6),
        ),
      );
      expect(_fill(tester), 0.6);
      expect(tester.hasRunningAnimations, isFalse);
    });

    test('the fill uses the long duration', () {
      expect(AppMotion.long, const Duration(milliseconds: 400));
    });
  });
}
