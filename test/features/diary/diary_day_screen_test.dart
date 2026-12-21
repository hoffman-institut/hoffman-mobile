import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoffman/core/router/index.dart';
import 'package:hoffman/core/widgets/index.dart';
import 'package:hoffman/features/auth/index.dart';
import 'package:hoffman/features/diary/index.dart';
import 'package:hoffman/features/meditations/index.dart';

import '../../helpers/app_harness.dart';
import 'diary_harness.dart';

Finder get _field => fieldIn(DiaryDayScreen.answerFieldKey);
Finder get _save => buttonIn(DiaryDayScreen.saveKey);

bool _saveEnabled(WidgetTester tester) =>
    tester.widget<AppButton>(_save).onPressed != null;

String? _saveError(WidgetTester tester) {
  final finder = find.byKey(DiaryDayScreen.saveErrorKey);
  return finder.evaluate().isEmpty ? null : tester.widget<Text>(finder).data;
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.ensureVisible(_field);
  await tester.enterText(_field, text);
  await tester.pumpAndSettle();
}

void main() {
  group('ТЗ 5.8 — экран дня', () {
    testWidgets('the active day: header, title, the task exactly as sent, '
        'the answer field and "Сохранить"', (tester) async {
      await openDiary(tester, diaryEnv(), AppRoutes.diaryDay(25));

      expect(find.byType(DiaryDayScreen), findsOneWidget);
      expect(find.byType(AppTabBar), findsOneWidget);
      expect(find.text('День 25'), findsOneWidget);
      expect(find.text('Тема 25'), findsOneWidget);
      final header = tester.widget<DiaryDayHeader>(find.byType(DiaryDayHeader));
      expect((header.totalDays, header.progress), (100, 0.25));

      // Line breaks, the line of dots and QR-CODE are left as they are.
      final task = tester.widget<SelectableText>(
        find.descendant(
          of: find.byKey(DiaryDayScreen.taskKey),
          matching: find.byType(SelectableText),
        ),
      );
      expect(task.data, taskText(25));

      expect(_field, findsOneWidget);
      expect(find.byKey(DiaryDayScreen.answerKey), findsNothing);
      await tester.ensureVisible(find.byKey(DiaryDayScreen.saveKey));
      expectGridButton(tester, find.byKey(DiaryDayScreen.saveKey));
      // Nothing to save yet; blanks do not count.
      expect(_saveEnabled(tester), isFalse);
      await _type(tester, '   \n ');
      expect(_saveEnabled(tester), isFalse);
    });

    testWidgets('a long task scrolls with the screen', (tester) async {
      final long = List.generate(80, (i) => 'Строка ${i + 1}').join('\n');
      await openDiary(
        tester,
        diaryEnv({
          getDay(25): FakeResponse(200, {
            'data': {...dayJson(25, 'active'), 'task_text': long},
          }),
        }),
        AppRoutes.diaryDay(25),
      );

      expect(find.text('Строка 80', findRichText: true), findsNothing);
      await tester.ensureVisible(find.byKey(DiaryDayScreen.saveKey));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(DiaryDayScreen.saveKey).hitTestable(), findsOneWidget);
    });

    testWidgets('saving: POST with X-Timezone, then the answer is read only '
        'and the list and home reload', (tester) async {
      final env = diaryEnv({
        postAnswer(25): savedResponse('Мой ответ\nв две строки'),
      });
      await openDiary(tester, env, AppRoutes.diaryDay(25));
      final daysBefore = env.backend.requestsTo(getDays).length;
      final homeBefore = env.backend.requestsTo(getHome).length;

      await _type(tester, 'Мой ответ\nв две строки');
      expect(_saveEnabled(tester), isTrue);
      await tapAndSettle(tester, _save);

      final request = env.backend.requestsTo(postAnswer(25)).single;
      expect(request.data, {'answer': 'Мой ответ\nв две строки'});
      expect(request.headers['X-Timezone'], testTimezone);

      expect(find.text(DiaryText.saved), findsOneWidget);
      expect(_field, findsNothing);
      expect(find.byKey(DiaryDayScreen.saveKey), findsNothing);
      final answer = find.descendant(
        of: find.byKey(DiaryDayScreen.answerKey),
        matching: find.byType(SelectableText),
      );
      expect(
        tester.widget<SelectableText>(answer).data,
        'Мой ответ\nв две '
        'строки',
      );
      expect(_saveError(tester), isNull);
      // The list moves on to day 26; home, under this screen, reloads as
      // soon as it is back in view.
      expect(env.backend.requestsTo(getDays).length, greaterThan(daysBefore));
      await tapAndSettle(tester, find.byIcon(MeditationTopBar.backIcon));
      expect(env.backend.requestsTo(getHome).length, greaterThan(homeBefore));
    });

    testWidgets('one request per save, however many taps', (tester) async {
      final env = diaryEnv({
        postAnswer(25): const FakeResponse(
          201,
          {
            'data': {
              'answer_text': 'Ответ',
              'completed_date': '2026-12-21',
              'completed_at': '2026-12-21T12:00:00+03:00',
            },
          },
          {},
          Duration(seconds: 1),
        ),
      });
      await openDiary(tester, env, AppRoutes.diaryDay(25));
      await _type(tester, 'Ответ');
      await tester.ensureVisible(_save);

      await tester.tap(_save);
      await tester.pump();
      expect(_saveEnabled(tester), isFalse);
      await tester.tap(_save, warnIfMissed: false);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(env.backend.requestsTo(postAnswer(25)), hasLength(1));
      expect(find.byKey(DiaryDayScreen.answerKey), findsOneWidget);
    });

    group('save errors are told in Russian and keep the typed answer', () {
      for (final (name, response, message) in [
        (
          '422 ALREADY_COMPLETED_TODAY',
          alreadyCompletedToday,
          'Сегодня день уже пройден, следующий откроется завтра',
        ),
        ('403 DAY_LOCKED', dayLocked, DiaryText.dayLockedOnSave),
        ('500', FakeResponse.error(500, 'SERVER_ERROR'), DiaryText.saveFailed),
        (
          '422 VALIDATION_ERROR',
          FakeResponse.error(
            422,
            'VALIDATION_ERROR',
            fields: {
              'timezone': ['The timezone field must be a valid timezone.'],
            },
          ),
          DiaryText.invalidAnswer,
        ),
      ]) {
        testWidgets(name, (tester) async {
          await openDiary(
            tester,
            diaryEnv({postAnswer(25): response}),
            AppRoutes.diaryDay(25),
          );
          await _type(tester, 'Мой ответ');
          await tapAndSettle(tester, _save);

          expect(_saveError(tester), message);
          expect(
            tester.widget<TextField>(_field).controller?.text,
            'Мой ответ',
          );
          expect(find.byKey(DiaryDayScreen.answerKey), findsNothing);
          // Can be tried again.
          expect(_saveEnabled(tester), isTrue);
        });
      }

      testWidgets('offline', (tester) async {
        final env = diaryEnv({postAnswer(25): savedResponse('x')});
        await openDiary(tester, env, AppRoutes.diaryDay(25));
        await _type(tester, 'Мой ответ');
        env.backend.offline = true;
        await tapAndSettle(tester, _save);

        expect(_saveError(tester), AuthErrorText.network);
        expect(tester.widget<TextField>(_field).controller?.text, 'Мой ответ');
      });

      testWidgets('the timezone cannot be read: nothing is sent', (
        tester,
      ) async {
        final env = diaryEnv({
          postAnswer(25): savedResponse('x'),
        }, () async => throw Exception('no timezone'));
        await openDiary(tester, env, AppRoutes.diaryDay(25));
        await _type(tester, 'Мой ответ');
        await tapAndSettle(tester, _save);

        expect(_saveError(tester), DiaryText.timezoneUnavailable);
        expect(env.backend.requestsTo(postAnswer(25)), isEmpty);
      });

      testWidgets('403 ACCESS_DENIED: the day turns into the locked section '
          'screen', (tester) async {
        final env = diaryEnv({postAnswer(25): accessDenied});
        await openDiary(tester, env, AppRoutes.diaryDay(25));
        env.backend.routes[getDay(25)] = accessDenied;
        await _type(tester, 'Мой ответ');
        await tapAndSettle(tester, _save);

        expect(find.byKey(MeditationLockedView.viewKey), findsOneWidget);
        expect(
          find.text(LockedOverlayText.graduatesOnlySectionTitle),
          findsOneWidget,
        );
      });
    });

    testWidgets('a completed day is read only: the saved answer, no field, '
        'no button', (tester) async {
      final env = diaryEnv();
      await openDiary(tester, env, AppRoutes.diaryDay(24));

      expect(find.text('День 24'), findsOneWidget);
      expect(find.byKey(DiaryDayScreen.taskKey), findsOneWidget);
      expect(find.byKey(DiaryDayScreen.answerKey), findsOneWidget);
      expect(find.text('Вчерашний ответ'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.byKey(DiaryDayScreen.saveKey), findsNothing);
      expect(env.backend.requestsTo(postAnswer(24)), isEmpty);
    });

    testWidgets('the previous day was completed today: the active day waits '
        'until tomorrow', (tester) async {
      await openDiary(
        tester,
        diaryEnv({
          getDay(24): dayResponse(
            24,
            'completed',
            answer: entryJson('Ответ', completedDate: localDate(testNow)),
          ),
        }),
        AppRoutes.diaryDay(25),
      );

      expect(find.byKey(MeditationLockedView.viewKey), findsOneWidget);
      expect(find.text(LockedOverlayText.lockedDayTitle), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('the previous day failing to load does not block the active '
        'one', (tester) async {
      await openDiary(
        tester,
        diaryEnv({getDay(24): FakeResponse.error(500, 'SERVER_ERROR')}),
        AppRoutes.diaryDay(25),
      );

      expect(_field, findsOneWidget);
    });

    testWidgets('a day ahead (403 DAY_LOCKED): "Этот день заблокирован. '
        'Попробуйте завтра", no task', (tester) async {
      final container = await openDiary(
        tester,
        diaryEnv(),
        AppRoutes.diaryDay(26),
      );

      expect(find.byKey(MeditationLockedView.viewKey), findsOneWidget);
      expect(find.text(LockedOverlayText.lockedDayTitle), findsOneWidget);
      expect(find.text(taskText(26)), findsNothing);
      expect(find.byType(TextField), findsNothing);

      await tapAndSettle(tester, find.byIcon(MeditationTopBar.backIcon));
      expect(currentPath(container), AppRoutes.home);
    });

    testWidgets('not a confirmed graduate (403 ACCESS_DENIED): the locked '
        'section screen with its text', (tester) async {
      await openDiary(
        tester,
        diaryEnv({getDay(25): accessDenied}),
        AppRoutes.diaryDay(25),
      );

      expect(find.byKey(MeditationLockedView.viewKey), findsOneWidget);
      expect(
        find.text(LockedOverlayText.graduatesOnlySectionTitle),
        findsOneWidget,
      );
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('an unknown day: not found', (tester) async {
      await openDiary(
        tester,
        diaryEnv({getDay(101): FakeResponse.error(404, 'NOT_FOUND')}),
        AppRoutes.diaryDay(101),
      );

      expect(find.text(DiaryText.notFound), findsOneWidget);
    });

    testWidgets('offline: the network message, retry loads the day', (
      tester,
    ) async {
      final env = diaryEnv();
      final container = await pumpApp(tester, env);
      env.backend.offline = true;
      final router = container.read(appRouterProvider);
      unawaited(router.push(AppRoutes.diaryDay(25)));
      await tester.pumpAndSettle();

      expect(find.text(AuthErrorText.network), findsOneWidget);
      expect(_field, findsNothing);

      env.backend.offline = false;
      await tapAndSettle(tester, find.text('Повторить'));

      expect(_field, findsOneWidget);
    });
  });
}
