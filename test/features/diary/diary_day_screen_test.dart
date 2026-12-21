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

Finder _fieldN(int field) => fieldIn(DiaryDayScreen.answerFieldKey(field));
Finder get _field => _fieldN(1);
Finder get _save => buttonIn(DiaryDayScreen.saveKey);

String? _text(WidgetTester tester, int field) =>
    tester.widget<TextField>(_fieldN(field)).controller?.text;

/// Day 25 of [multiFieldBlocks]: a paragraph, a field, a paragraph, a field,
/// a closing paragraph.
final List<Map<String, Object?>> multiFieldBlocks = [
  textBlock('Вспомните утро.\n\n..........................'),
  answerBlock(1),
  textBlock('\nЧто вы почувствовали?\n'),
  answerBlock(2),
  textBlock('Спасибо.'),
];

String _paragraph(WidgetTester tester, int index) => tester
    .widget<SelectableText>(
      find.descendant(
        of: find.byKey(DiaryDayScreen.textBlockKey(index)),
        matching: find.byType(SelectableText),
      ),
    )
    .data!;

bool _saveEnabled(WidgetTester tester) =>
    tester.widget<AppButton>(_save).onPressed != null;

String? _saveError(WidgetTester tester) {
  final finder = find.byKey(DiaryDayScreen.saveErrorKey);
  return finder.evaluate().isEmpty ? null : tester.widget<Text>(finder).data;
}

Future<void> _type(WidgetTester tester, String text, {int field = 1}) async {
  await tester.ensureVisible(_fieldN(field));
  await tester.enterText(_fieldN(field), text);
  await tester.pumpAndSettle();
}

void main() {
  group('ТЗ 5.8 — экран дня', () {
    testWidgets('the active day: header, title, the task exactly as sent, '
        'its answer field without a label and "Сохранить"', (tester) async {
      await openDiary(tester, diaryEnv(), AppRoutes.diaryDay(25));

      expect(find.byType(DiaryDayScreen), findsOneWidget);
      expect(find.byType(AppTabBar), findsOneWidget);
      expect(find.text('День 25'), findsOneWidget);
      expect(find.text('Тема 25'), findsOneWidget);
      final header = tester.widget<DiaryDayHeader>(find.byType(DiaryDayHeader));
      expect((header.totalDays, header.progress), (100, 0.25));

      // Line breaks, the line of dots and QR-CODE are left as they are.
      expect(_paragraph(tester, 0), taskText(25));

      expect(_field, findsOneWidget);
      expect(
        tester.widget<DiaryAnswerField>(find.byType(DiaryAnswerField)).readOnly,
        isFalse,
      );
      // No `Ваш ответ` label over the field (612:6214).
      expect(
        tester.widget<AppTextField>(find.byType(AppTextField)).label,
        isNull,
      );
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
            'data': dayJson(
              25,
              'active',
              blocks: [textBlock(long), answerBlock(1)],
            ),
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
        postAnswer(25): savedResponse(['Мой ответ\nв две строки']),
      });
      await openDiary(tester, env, AppRoutes.diaryDay(25));
      final daysBefore = env.backend.requestsTo(getDays).length;
      final homeBefore = env.backend.requestsTo(getHome).length;

      await _type(tester, 'Мой ответ\nв две строки');
      expect(_saveEnabled(tester), isTrue);
      await tapAndSettle(tester, _save);

      final request = env.backend.requestsTo(postAnswer(25)).single;
      expect(request.data, {
        'answers': ['Мой ответ\nв две строки'],
      });
      expect(request.headers['X-Timezone'], testTimezone);

      expect(find.text(DiaryText.saved), findsOneWidget);
      expect(find.byKey(DiaryDayScreen.saveKey), findsNothing);
      expect(tester.widget<TextField>(_field).readOnly, isTrue);
      expect(_text(tester, 1), 'Мой ответ\nв две строки');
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
              'answers': ['Ответ'],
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

      expect(find.byKey(DiaryDayScreen.savingKey), findsNothing);
      await tester.tap(_save);
      await tester.pump();
      // Loading: the button keeps its label but is off, the fields too.
      expect(_saveEnabled(tester), isFalse);
      expect(find.byKey(DiaryDayScreen.savingKey), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(DiaryDayScreen.saveKey),
          matching: find.text(DiaryText.save),
        ),
        findsOneWidget,
      );
      expect(tester.widget<TextField>(_field).enabled, isFalse);
      await tester.tap(_save, warnIfMissed: false);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(env.backend.requestsTo(postAnswer(25)), hasLength(1));
      expect(find.byKey(DiaryDayScreen.savingKey), findsNothing);
      expect(tester.widget<TextField>(_field).readOnly, isTrue);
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
              'answers.0': ['The answers.0 field is too long.'],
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
          expect(_text(tester, 1), 'Мой ответ');
          expect(tester.widget<TextField>(_field).readOnly, isFalse);
          // Can be tried again.
          expect(_saveEnabled(tester), isTrue);
        });
      }

      testWidgets('offline', (tester) async {
        final env = diaryEnv({
          postAnswer(25): savedResponse(['x']),
        });
        await openDiary(tester, env, AppRoutes.diaryDay(25));
        await _type(tester, 'Мой ответ');
        env.backend.offline = true;
        await tapAndSettle(tester, _save);

        expect(_saveError(tester), AuthErrorText.network);
        expect(_text(tester, 1), 'Мой ответ');
      });

      testWidgets('the timezone cannot be read: nothing is sent', (
        tester,
      ) async {
        final env = diaryEnv({
          postAnswer(25): savedResponse(['x']),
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

    testWidgets('a completed day is read only: the saved answer in its '
        'field, no button', (tester) async {
      final env = diaryEnv();
      await openDiary(tester, env, AppRoutes.diaryDay(24));

      expect(find.text('День 24'), findsOneWidget);
      expect(find.byKey(DiaryDayScreen.taskKey), findsOneWidget);
      expect(tester.widget<TextField>(_field).readOnly, isTrue);
      expect(_text(tester, 1), 'Вчерашний ответ');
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
            answer: entryJson(['Ответ'], completedDate: localDate(testNow)),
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

    group('several answer fields', () {
      TestEnvironment env([Map<String, FakeResponse> routes = const {}]) =>
          diaryEnv({
            getDay(25): dayResponse(25, 'active', blocks: multiFieldBlocks),
            ...routes,
          });

      testWidgets('paragraphs and fields in the order of the blocks, one '
          '"Сохранить" under the last one', (tester) async {
        await openDiary(tester, env(), AppRoutes.diaryDay(25));

        expect(find.byType(DiaryAnswerField), findsNWidgets(2));
        expect(find.byType(DiaryTaskText), findsNWidgets(3));
        expect(find.byKey(DiaryDayScreen.saveKey), findsOneWidget);
        // Paragraph markup is kept; only the blank lines around a paragraph
        // go (the layout spaces the blocks).
        expect(
          _paragraph(tester, 0),
          'Вспомните утро.\n\n..........................',
        );
        expect(_paragraph(tester, 2), 'Что вы почувствовали?');
        expect(_paragraph(tester, 4), 'Спасибо.');

        double top(Finder finder) => tester.getTopLeft(finder).dy;
        final order = [
          top(find.byKey(DiaryDayScreen.textBlockKey(0))),
          top(find.byKey(DiaryDayScreen.answerFieldKey(1))),
          top(find.byKey(DiaryDayScreen.textBlockKey(2))),
          top(find.byKey(DiaryDayScreen.answerFieldKey(2))),
          top(find.byKey(DiaryDayScreen.textBlockKey(4))),
          top(find.byKey(DiaryDayScreen.saveKey)),
        ];
        expect(order, [...order]..sort());
      });

      testWidgets('typing goes to its own field; "Сохранить" is off while '
          'every field is blank and on with one filled', (tester) async {
        await openDiary(tester, env(), AppRoutes.diaryDay(25));

        expect(_saveEnabled(tester), isFalse);
        await _type(tester, '  \n');
        await _type(tester, ' ', field: 2);
        expect(_saveEnabled(tester), isFalse);

        await _type(tester, 'Второй', field: 2);
        expect((_text(tester, 1), _text(tester, 2)), ('  \n', 'Второй'));
        expect(_saveEnabled(tester), isTrue);

        await _type(tester, '', field: 2);
        expect(_saveEnabled(tester), isFalse);
        await _type(tester, 'Первый');
        expect(_saveEnabled(tester), isTrue);
      });

      testWidgets('saving sends every answer in field order, then all the '
          'fields are read only', (tester) async {
        final backend = env({
          postAnswer(25): savedResponse(['Первый', 'Второй\nстрока']),
        });
        await openDiary(tester, backend, AppRoutes.diaryDay(25));

        // Typed out of order on purpose.
        await _type(tester, 'Второй\nстрока', field: 2);
        await _type(tester, 'Первый');
        await tapAndSettle(tester, _save);

        final request = backend.backend.requestsTo(postAnswer(25)).single;
        expect(request.data, {
          'answers': ['Первый', 'Второй\nстрока'],
        });
        expect(request.headers['X-Timezone'], testTimezone);
        expect(find.byKey(DiaryDayScreen.saveKey), findsNothing);
        for (final field in [1, 2]) {
          expect(tester.widget<TextField>(_fieldN(field)).readOnly, isTrue);
        }
        expect(
          (_text(tester, 1), _text(tester, 2)),
          ('Первый', 'Второй\nстрока'),
        );
      });

      testWidgets('an unfilled field is sent as it is', (tester) async {
        final backend = env({
          postAnswer(25): savedResponse(['', 'Второй']),
        });
        await openDiary(tester, backend, AppRoutes.diaryDay(25));

        await _type(tester, 'Второй', field: 2);
        await tapAndSettle(tester, _save);

        expect(backend.backend.requestsTo(postAnswer(25)).single.data, {
          'answers': ['', 'Второй'],
        });
      });

      testWidgets('a long answer grows the field up to its limit, then it '
          'scrolls inside', (tester) async {
        await openDiary(tester, env(), AppRoutes.diaryDay(25));
        final box = find.descendant(
          of: find.byKey(DiaryDayScreen.answerFieldKey(1)),
          matching: find.byType(TextField),
        );
        final empty = tester.getSize(box).height;

        await _type(tester, List.filled(5, 'строка').join('\n'));
        final grown = tester.getSize(box).height;
        expect(grown, greaterThan(empty));

        await _type(tester, List.filled(200, 'строка').join('\n'));
        final full = tester.getSize(box).height;
        expect(full, greaterThan(grown));
        // About the 424px box of the mockup, never the whole text.
        expect(full, inInclusiveRange(380, 440));
        final scrollable = tester.state<ScrollableState>(
          find.descendant(of: box, matching: find.byType(Scrollable)).first,
        );
        expect(scrollable.position.maxScrollExtent, greaterThan(0));
        expect(tester.takeException(), isNull);
      });

      testWidgets('a completed day: the saved answers by field number, read '
          'only; a field with no saved answer is empty', (tester) async {
        final backend = diaryEnv({
          getDay(24): dayResponse(
            24,
            'completed',
            blocks: [
              textBlock('Первое'),
              answerBlock(1),
              textBlock('Второе'),
              answerBlock(2),
              textBlock('Третье'),
              answerBlock(3),
            ],
            // Saved when the task had two fields.
            answer: entryJson(['Ответ 1', 'Ответ 2']),
          ),
        });
        await openDiary(tester, backend, AppRoutes.diaryDay(24));

        expect(
          [
            for (final f in [1, 2, 3]) _text(tester, f),
          ],
          ['Ответ 1', 'Ответ 2', ''],
        );
        for (final field in [1, 2, 3]) {
          expect(tester.widget<TextField>(_fieldN(field)).readOnly, isTrue);
          expect(
            tester.widget<TextField>(_fieldN(field)).decoration?.hintText,
            isNull,
          );
        }
        expect(find.byKey(DiaryDayScreen.saveKey), findsNothing);

        // Read only: typing changes nothing.
        await tester.ensureVisible(_fieldN(3));
        await tester.tap(_fieldN(3));
        await tester.pump();
        tester.testTextInput.enterText('x');
        await tester.pump();
        expect(_text(tester, 3), '');
      });
    });

    testWidgets('a day without fields: only paragraphs, "Сохранить" is on '
        'and sends no answers', (tester) async {
      final env = diaryEnv({
        getDay(25): dayResponse(
          25,
          'active',
          blocks: [textBlock('Сегодня просто прочитайте.')],
        ),
        postAnswer(25): savedResponse(const []),
      });
      await openDiary(tester, env, AppRoutes.diaryDay(25));

      expect(find.byType(DiaryAnswerField), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(_paragraph(tester, 0), 'Сегодня просто прочитайте.');
      expect(_saveEnabled(tester), isTrue);

      await tapAndSettle(tester, _save);

      expect(env.backend.requestsTo(postAnswer(25)).single.data, {
        'answers': <String>[],
      });
      expect(find.text(DiaryText.saved), findsOneWidget);
      expect(find.byKey(DiaryDayScreen.saveKey), findsNothing);
    });

    testWidgets('no blocks from the backend: the task as one text, markers '
        'removed, no fields', (tester) async {
      await openDiary(
        tester,
        diaryEnv({
          getDay(25): FakeResponse(200, {
            'data': {
              ...dayJson(25, 'active'),
              'task_text': 'Начало\n[[answer]]\nКонец',
            }..remove('blocks'),
          }),
        }),
        AppRoutes.diaryDay(25),
      );

      expect(_paragraph(tester, 0), 'Начало\n\nКонец');
      expect(find.byType(DiaryAnswerField), findsNothing);
      expect(find.byKey(DiaryDayScreen.saveKey), findsOneWidget);
    });
  });
}
