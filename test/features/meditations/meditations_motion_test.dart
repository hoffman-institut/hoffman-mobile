import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoffman/core/router/index.dart';
import 'package:hoffman/core/widgets/index.dart';
import 'package:hoffman/features/auth/index.dart';
import 'package:hoffman/features/meditations/index.dart';

import '../../helpers/app_harness.dart';
import 'meditations_harness.dart';

/// The first card of the meditations list (home has such cards too).
final Finder _cards = find.descendant(
  of: find.byType(MeditationsScreen),
  matching: find.byType(MeditationCard),
);
final Finder _card = _cards.first;

/// Opacity the first meditation card is painted with: the fades of its
/// entrance, of the loaded content and of the tab switch.
double _cardOpacity(WidgetTester tester) => tester
    .widgetList<FadeTransition>(
      find.ancestor(of: _card, matching: find.byType(FadeTransition)),
    )
    .fold(1, (o, f) => o * f.opacity.value);

void main() {
  group('list motion (meditations)', () {
    testWidgets('the loaded list fades in once; a refresh does not replay '
        'it', (tester) async {
      final harness = MeditationsHarness();
      final container = await pumpApp(tester, harness.env);

      container.read(appRouterProvider).go(AppRoutes.meditations);
      final seen = <double>[];
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        if (_cards.evaluate().isNotEmpty) {
          seen.add(_cardOpacity(tester));
        }
      }
      // It appeared gradually and ended fully shown, with nothing left
      // running (pumpAndSettle cannot hang on it).
      expect(seen.first, lessThan(1));
      expect(seen.last, 1);
      expect(find.byType(StaggeredEntranceItem), findsWidgets);
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);

      // Reload in place (what a pull to refresh does): same state, no
      // entrance again.
      final userId = container.read(signedInUserIdProvider)!;
      container.invalidate(meditationCatalogProvider(userId));
      for (var i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        expect(_cardOpacity(tester), 1, reason: 'frame $i');
      }
      expect(harness.backend.requestsTo(getMeditations), hasLength(2));
    });
  });
}
