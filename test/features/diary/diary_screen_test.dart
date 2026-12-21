import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoffman/core/router/index.dart';
import 'package:hoffman/core/widgets/index.dart';
import 'package:hoffman/features/auth/index.dart';
import 'package:hoffman/features/diary/index.dart';
import 'package:hoffman/features/home/index.dart';
import 'package:hoffman/features/meditations/index.dart';

import '../../helpers/app_harness.dart';
import 'diary_harness.dart';

Finder _day(int day) =>
    find.byKey(DiaryScreen.dayKey(day), skipOffstage: false);

void main() {
  group('ТЗ 5.8 — список дней дневника', () {
    testWidgets('day 25: the last answered day, the active day with its task '
        'and the locked days after it', (tester) async {
      final env = diaryEnv();
      final container = await openDiary(tester, env, AppRoutes.diary);

      expect(currentPath(container), AppRoutes.diary);
      expect(find.byType(DiaryScreen), findsOneWidget);
      expect(find.byType(AppTabBar), findsOneWidget);
      expect(env.backend.requestsTo(getDays), hasLength(1));

      final cover = tester.widget<HomeSectionCover>(
        find.byKey(DiaryScreen.coverKey),
      );
      expect(cover.title, HomeText.diary);
      expect(cover.image, HomeScreen.diaryCover);
      expect(cover.underStatusBar, isTrue);
      expect(cover.onSeeAll, isNull);

      // Answered: only the last one, with "Смотреть"; the rest folded.
      expect(_day(24), findsOneWidget);
      expect(
        find.text('День 24. Тема 24', skipOffstage: false),
        findsOneWidget,
      );
      expect(_day(23), findsNothing);
      expect(_day(1), findsNothing);
      expect(
        find.byKey(DiaryScreen.previousDaysKey, skipOffstage: false),
        findsOneWidget,
      );

      // Active: highlighted, with the progress and the task preview.
      final active = tester.widget<DiaryActiveDayPanel>(
        find.byKey(DiaryScreen.activeKey, skipOffstage: false),
      );
      expect(active.day.dayNumber, 25);
      expect((active.totalDays, active.progress), (100, 0.25));
      expect(
        find.text('День 25.\nТема 25', skipOffstage: false),
        findsOneWidget,
      );
      // The task without its answer field: `task_text` here ends with an
      // `[[answer]]` marker.
      expect(find.text(taskText(25), skipOffstage: false), findsOneWidget);

      // Locked: number and lock, never the task.
      expect(tester.widget<DiaryLockedDayRow>(_day(26)).day.isLocked, isTrue);
      expect(
        find.descendant(
          of: _day(26),
          matching: find.byIcon(Icons.lock, skipOffstage: false),
          skipOffstage: false,
        ),
        findsOneWidget,
      );
      expect(find.text(taskText(26), skipOffstage: false), findsNothing);
    });

    testWidgets('the active day preview shows the paragraphs only: no '
        '[[answer]] marker, whatever the number of fields', (tester) async {
      final blocks = [
        textBlock('Вспомните утро.\n'),
        answerBlock(1),
        textBlock('\nЧто вы почувствовали?'),
        answerBlock(2),
        textBlock('   '),
        answerBlock(3),
      ];
      final days =
          (daysResponse().body! as Map<String, Object?>)['data']!
              as List<Object?>;
      await openDiary(
        tester,
        diaryEnv({
          getDays: FakeResponse(200, {
            'data': [
              for (final day in days.cast<Map<String, Object?>>())
                if (day['day_number'] == 25)
                  dayJson(25, 'active', blocks: blocks)
                else
                  day,
            ],
          }),
        }),
        AppRoutes.diary,
      );

      // `task_text` of that day does carry the markers.
      expect(taskTextOf(blocks), contains(DiaryDay.answerMarker));
      expect(
        find.text(
          'Вспомните утро.\nЧто вы почувствовали?',
          skipOffstage: false,
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining(DiaryDay.answerMarker, skipOffstage: false),
        findsNothing,
      );
    });

    testWidgets('"Начать" opens the active day to answer it', (tester) async {
      final container = await openDiary(tester, diaryEnv(), AppRoutes.diary);

      await tester.ensureVisible(find.byKey(DiaryScreen.startKey));
      await tester.pumpAndSettle();
      expectGridButton(tester, find.byKey(DiaryScreen.startKey));
      await tapAndSettle(tester, find.byKey(DiaryScreen.startKey));

      expect(currentPath(container), AppRoutes.diaryDay(25));
      expect(find.byType(DiaryDayScreen), findsOneWidget);
      expect(find.byKey(DiaryDayScreen.answerFieldKey(1)), findsOneWidget);
    });

    testWidgets('"Предыдущие дни" unfolds every answered day; "Смотреть" '
        'opens one', (tester) async {
      final container = await openDiary(tester, diaryEnv(), AppRoutes.diary);

      await tapAndSettle(tester, find.byKey(DiaryScreen.previousDaysKey));

      for (final day in [1, 12, 24]) {
        expect(_day(day), findsOneWidget, reason: '$day');
      }
      expect(find.text(DiaryText.hidePreviousDays), findsOneWidget);

      await tapAndSettle(tester, _day(24));
      expect(currentPath(container), AppRoutes.diaryDay(24));
      expect(
        tester
            .widget<DiaryAnswerField>(
              find.byKey(DiaryDayScreen.answerFieldKey(1)),
            )
            .readOnly,
        isTrue,
      );
    });

    testWidgets('a locked day opens as locked: "Попробуйте завтра"', (
      tester,
    ) async {
      final container = await openDiary(tester, diaryEnv(), AppRoutes.diary);

      await tapAndSettle(tester, _day(26));

      expect(currentPath(container), AppRoutes.diaryDay(26));
      expect(find.byKey(MeditationLockedView.viewKey), findsOneWidget);
      expect(find.text(LockedOverlayText.lockedDayTitle), findsOneWidget);
      expect(find.byType(DiaryAnswerField), findsNothing);
    });

    testWidgets('the first day: no answered days, no toggle', (tester) async {
      await openDiary(
        tester,
        diaryEnv({getDays: daysResponse(completed: 0)}),
        AppRoutes.diary,
      );

      expect(
        find.byKey(DiaryScreen.previousDaysKey, skipOffstage: false),
        findsNothing,
      );
      expect(find.byType(DiaryCompletedDayRow), findsNothing);
      expect(
        tester
            .widget<DiaryActiveDayPanel>(find.byKey(DiaryScreen.activeKey))
            .day
            .dayNumber,
        1,
      );
    });

    testWidgets('all 100 days answered: "100 дней позади", "Посмотреть '
        'записи" lists them', (tester) async {
      await openDiary(
        tester,
        diaryEnv({getDays: daysResponse(completed: 100)}),
        AppRoutes.diary,
      );

      expect(find.byKey(DiaryScreen.finishedKey), findsOneWidget);
      expect(find.text('100 дней позади'), findsOneWidget);
      expect(find.byKey(DiaryScreen.activeKey), findsNothing);
      expect(find.byType(DiaryLockedDayRow), findsNothing);
      expect(_day(100), findsNothing);

      await tapAndSettle(tester, find.byKey(DiaryScreen.viewEntriesKey));

      expect(_day(1), findsOneWidget);
      expect(_day(100), findsOneWidget);
    });

    testWidgets('an empty diary says so', (tester) async {
      await openDiary(
        tester,
        diaryEnv({
          getDays: const FakeResponse(200, {'data': <Object>[]}),
        }),
        AppRoutes.diary,
      );

      expect(find.text(DiaryText.empty), findsOneWidget);
      expect(find.byKey(DiaryScreen.activeKey), findsNothing);
    });

    testWidgets('not a confirmed graduate (403 ACCESS_DENIED): the locked '
        'section screen, nothing of the diary', (tester) async {
      final container = await openDiary(
        tester,
        diaryEnv({getDays: accessDenied}),
        AppRoutes.diary,
      );

      expect(find.byKey(MeditationLockedView.viewKey), findsOneWidget);
      expect(
        find.text(LockedOverlayText.graduatesOnlySectionTitle),
        findsOneWidget,
      );
      expect(find.byType(DiaryActiveDayPanel), findsNothing);

      // Its back chevron leads home.
      await tapAndSettle(tester, find.byIcon(MeditationTopBar.backIcon));
      expect(currentPath(container), AppRoutes.home);
    });

    testWidgets('offline: the network message and a retry that reloads', (
      tester,
    ) async {
      final env = diaryEnv();
      await pumpApp(tester, env);
      env.backend.offline = true;
      await tapAndSettle(
        tester,
        find.bySemanticsLabel(AppTab.diary.item.label),
      );

      expect(find.text(AuthErrorText.network), findsOneWidget);
      expect(find.byType(DiaryActiveDayPanel), findsNothing);

      env.backend.offline = false;
      await tapAndSettle(tester, find.text('Повторить'));

      expect(find.text(AuthErrorText.network), findsNothing);
      expect(find.byKey(DiaryScreen.activeKey), findsOneWidget);
    });

    testWidgets('a server error: the load failure text', (tester) async {
      await openDiary(
        tester,
        diaryEnv({getDays: FakeResponse.error(500, 'SERVER_ERROR')}),
        AppRoutes.diary,
      );

      expect(find.text(DiaryText.loadFailed), findsOneWidget);
    });
  });
}
