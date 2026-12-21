import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hoffman/core/router/index.dart';
import 'package:hoffman/core/theme/index.dart';

/// Two tabs as [FadeThroughPage]s and a detail screen pushed over `/a`
/// with a platform page. The app's detail routes are plain `builder`s,
/// which go_router 18.0.1 turns into a `NoTransitionPage` (its MaterialApp
/// check looks for `material_ui`'s class); an explicit [MaterialPage] here
/// makes the push actually animate.
typedef TabPageBuilder = Page<void> Function(
  BuildContext context,
  GoRouterState state,
  Widget child,
);

/// Like the app router's tab routes.
Page<void> _fadeThroughTab(
  BuildContext context,
  GoRouterState state,
  Widget child,
) => FadeThroughPage<void>(
  key: state.pageKey,
  duration: AppMotion.of(context).medium,
  child: child,
);

GoRouter _router({TabPageBuilder tabPage = _fadeThroughTab}) => GoRouter(
  initialLocation: '/a',
  routes: [
    ShellRoute(
      builder: (context, state, child) => Scaffold(body: child),
      routes: [
        for (final tab in ['a', 'b'])
          GoRoute(
            path: '/$tab',
            pageBuilder: (context, state) =>
                tabPage(context, state, Center(child: Text('tab $tab'))),
          ),
        GoRoute(
          path: '/a/detail',
          pageBuilder: (context, state) => MaterialPage<void>(
            key: state.pageKey,
            child: const Center(child: Text('detail')),
          ),
        ),
      ],
    ),
  ],
);

/// Opacity [text] is painted with, from the route fades above it.
double _opacity(WidgetTester tester, String text) => tester
    .widgetList<FadeTransition>(
      find.ancestor(of: find.text(text), matching: find.byType(FadeTransition)),
    )
    .fold(1, (o, f) => o * f.opacity.value);

void main() {
  group('FadeThroughPage', () {
    testWidgets('switching tabs fades the old one out, then the new one in', (
      tester,
    ) async {
      final router = _router();
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));

      router.go('/b');
      await tester.pump(); // go_router resolves the location
      await tester.pump(); // the new tab is pushed
      expect(_opacity(tester, 'tab a'), 1);
      expect(_opacity(tester, 'tab b'), 0);

      // 0–35%: the old tab fades out, the new one is not shown yet.
      await tester.pump(const Duration(milliseconds: 50));
      expect(_opacity(tester, 'tab a'), inExclusiveRange(0, 1));
      expect(_opacity(tester, 'tab b'), 0);

      // 35–100%: the old tab is gone, the new one fades in.
      await tester.pump(const Duration(milliseconds: 100));
      expect(_opacity(tester, 'tab a'), 0);
      expect(_opacity(tester, 'tab b'), inExclusiveRange(0, 1));

      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.text('tab a'), findsNothing);
      expect(_opacity(tester, 'tab b'), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('under a pushed screen the tab behaves as the '
        'NoTransitionPage it replaced', (tester) async {
      /// Opacity of `tab a`, frame by frame, while a platform page is
      /// pushed over it and popped.
      Future<List<double>> trace(TabPageBuilder tabPage) async {
        final router = _router(tabPage: tabPage);
        await tester.pumpWidget(MaterialApp.router(routerConfig: router));
        await tester.pumpAndSettle();
        final frames = <double>[];
        Future<void> record() async {
          for (var i = 0; i < 25; i++) {
            await tester.pump(const Duration(milliseconds: 40));
            frames.add(_opacity(tester, 'tab a'));
          }
        }

        unawaited(router.push('/a/detail'));
        await tester.pump();
        await tester.pump();
        final detail = ModalRoute.of(tester.element(find.text('detail')))!;
        expect(detail.animation!.isAnimating, isTrue);
        await record();
        router.pop();
        await record();
        await tester.pumpWidget(const SizedBox());
        router.dispose();
        return frames;
      }

      final original = await trace(
        (context, state, child) =>
            NoTransitionPage<void>(key: state.pageKey, child: child),
      );
      final fadeThrough = await trace(_fadeThroughTab);
      expect(fadeThrough, original);
    });

    testWidgets('reduced motion switches tabs at once', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final router = _router();
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));

      router.go('/b');
      await tester.pump();
      await tester.pump();
      expect(find.text('tab a'), findsNothing);
      expect(_opacity(tester, 'tab b'), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });
}
