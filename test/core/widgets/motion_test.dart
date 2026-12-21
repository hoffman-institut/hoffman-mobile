import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoffman/core/theme/index.dart';
import 'package:hoffman/core/widgets/index.dart';

Key _cardKey(int i) => ValueKey('card-$i');

/// A [ContentCardList] of [count] cards under a [StaggeredEntrance].
Widget _list({
  int count = 10,
  bool disableAnimations = false,
  String label = 'card',
}) {
  return MaterialApp(
    theme: AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: Scaffold(
        body: SingleChildScrollView(
          child: StaggeredEntrance(
            child: ContentCardList(
              children: [
                for (var i = 0; i < count; i++)
                  SizedBox(
                    key: _cardKey(i),
                    height: 20,
                    child: Text('$label $i'),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Opacity the card [i] is painted with (product of the fades above it).
double _opacity(WidgetTester tester, int i) {
  return tester
      .widgetList<FadeTransition>(
        find.ancestor(
          of: find.byKey(_cardKey(i)),
          matching: find.byType(FadeTransition),
        ),
      )
      .fold(1, (o, f) => o * f.opacity.value);
}

/// Vertical shift of the card [i] by the entrance.
double _shift(WidgetTester tester, int i) {
  return tester
      .widgetList<Transform>(
        find.ancestor(
          of: find.byKey(_cardKey(i)),
          matching: find.byType(Transform),
        ),
      )
      .fold(0, (y, t) => y + t.transform.getTranslation().y);
}

void main() {
  group('StaggeredEntrance', () {
    testWidgets('cards fade in rising, one after another, within 600ms', (
      tester,
    ) async {
      await tester.pumpWidget(_list());

      // First frame: every staggered card is hidden and 10px lower.
      for (var i = 0; i < AppMotion.staggerMaxItems; i++) {
        expect(_opacity(tester, i), 0, reason: 'card $i');
        expect(_shift(tester, i), AppMotion.entranceOffset, reason: 'card $i');
      }

      await tester.pump(const Duration(milliseconds: 100));
      // Earlier cards are further along than later ones.
      expect(_opacity(tester, 0), greaterThan(_opacity(tester, 1)));
      expect(_opacity(tester, 1), greaterThan(_opacity(tester, 2)));
      expect(_opacity(tester, 7), 0);

      await tester.pump(const Duration(milliseconds: 500));
      for (var i = 0; i < AppMotion.staggerMaxItems; i++) {
        expect(_opacity(tester, i), 1, reason: 'card $i');
        expect(_shift(tester, i), 0, reason: 'card $i');
      }
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('only the first 8 cards are animated', (tester) async {
      await tester.pumpWidget(_list());

      expect(_opacity(tester, 8), 1);
      expect(_opacity(tester, 9), 1);
      expect(_shift(tester, 8), 0);
    });

    testWidgets('a rebuild does not replay the entrance', (tester) async {
      await tester.pumpWidget(_list());
      await tester.pumpAndSettle();

      // New data, same list: rebuilt, not re-entered.
      await tester.pumpWidget(_list(label: 'fresh', count: 12));
      expect(find.text('fresh 0'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
      for (var i = 0; i < 12; i++) {
        expect(_opacity(tester, i), 1, reason: 'card $i');
        expect(_shift(tester, i), 0, reason: 'card $i');
      }
    });

    testWidgets('a rebuild mid-entrance continues it, not restarts it', (
      tester,
    ) async {
      await tester.pumpWidget(_list());
      await tester.pump(const Duration(milliseconds: 200));
      final before = _opacity(tester, 0);

      await tester.pumpWidget(_list(label: 'fresh'));
      expect(_opacity(tester, 0), greaterThanOrEqualTo(before));

      await tester.pump(const Duration(milliseconds: 400));
      expect(_opacity(tester, 7), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('reduced motion shows the cards at once', (tester) async {
      await tester.pumpWidget(_list(disableAnimations: true));

      expect(tester.hasRunningAnimations, isFalse);
      for (var i = 0; i < 10; i++) {
        expect(_opacity(tester, i), 1, reason: 'card $i');
        expect(_shift(tester, i), 0, reason: 'card $i');
      }
    });

    testWidgets('without a StaggeredEntrance the cards are static', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ContentCardList(
            children: [SizedBox(key: _cardKey(0), height: 20)],
          ),
        ),
      );

      expect(_opacity(tester, 0), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('SliverFadeSwitcher', () {
    Widget screen(ContentState state, {String text = 'content'}) {
      return MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverFadeSwitcher(
                state: state,
                sliver: SliverToBoxAdapter(
                  child: Text(state == ContentState.data ? text : 'spinner'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    double opacity(WidgetTester tester, String text) => tester
        .widgetList<SliverFadeTransition>(
          find.ancestor(
            of: find.text(text),
            matching: find.byType(SliverFadeTransition),
          ),
        )
        .fold(1, (o, f) => o * f.opacity.value);

    testWidgets('fades the content in when the state changes', (tester) async {
      await tester.pumpWidget(screen(ContentState.loading));
      // The first state shows at once.
      expect(opacity(tester, 'spinner'), 1);

      await tester.pumpWidget(screen(ContentState.data));
      expect(find.text('spinner'), findsNothing);
      expect(opacity(tester, 'content'), 0);

      await tester.pump(const Duration(milliseconds: 150));
      expect(opacity(tester, 'content'), inExclusiveRange(0, 1));

      await tester.pump(const Duration(milliseconds: 150));
      expect(opacity(tester, 'content'), 1);
      // Done: the tickers stop on their next frame.
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('new data in the same state does not animate', (tester) async {
      await tester.pumpWidget(screen(ContentState.data));
      await tester.pumpWidget(screen(ContentState.data, text: 'refreshed'));

      expect(find.text('refreshed'), findsOneWidget);
      expect(opacity(tester, 'refreshed'), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    test('ContentState.from: data wins over an error', () {
      expect(
        ContentState.from(hasData: true, hasError: true),
        ContentState.data,
      );
      expect(
        ContentState.from(hasData: false, hasError: true),
        ContentState.error,
      );
      expect(
        ContentState.from(hasData: false, hasError: false),
        ContentState.loading,
      );
    });
  });
}
