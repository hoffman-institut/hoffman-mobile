import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoffman/core/router/index.dart';
import 'package:hoffman/features/diary/index.dart';

import '../../helpers/app_harness.dart';
import '../home/home_harness.dart';

export '../home/home_harness.dart'
    show diaryJson, getHome, homeResponse, me, verification, verificationStatus;

const getDays = 'GET /api/v1/diary/days';
String getDay(int day) => 'GET /api/v1/diary/days/$day';
String postAnswer(int day) => 'POST /api/v1/diary/days/$day/answer';

const testTimezone = 'Europe/Moscow';

/// Fixed "now" of the tests: 21 December 2026, midday local time.
final DateTime testNow = DateTime(2026, 12, 21, 12);

/// A task as the admin writes it: line breaks, a line of dots and a QR-code
/// placeholder, all to be shown as is.
String taskText(int day) =>
    'Задание дня $day.\n\nОпишите, что вы чувствуете.\n'
    '..........................\nQR-CODE';

/// Backend `DiaryEntryResource`.
Map<String, Object?> entryJson(
  String answer, {
  String completedDate = '2026-12-20',
}) => {
  'answer_text': answer,
  'completed_date': completedDate,
  'completed_at': '${completedDate}T21:15:00+03:00',
};

/// Backend `DiaryDayResource`: the task is withheld for a locked day, the
/// answer only comes with a completed day's detail.
Map<String, Object?> dayJson(
  int day,
  String status, {
  String? title,
  Map<String, Object?>? answer,
}) => {
  'day_number': day,
  'title': title ?? 'Тема $day',
  'task_text': status == 'locked' ? null : taskText(day),
  'status': status,
  'answer': ?answer,
};

/// `GET /diary/days` of a user who answered [completed] of [total] days.
FakeResponse daysResponse({int completed = 24, int total = 100}) =>
    FakeResponse(200, {
      'data': [
        for (var day = 1; day <= total; day++)
          dayJson(
            day,
            day <= completed
                ? 'completed'
                : day == completed + 1
                ? 'active'
                : 'locked',
          ),
      ],
    });

/// `GET /diary/days/{n}`.
FakeResponse dayResponse(
  int day,
  String status, {
  Map<String, Object?>? answer,
}) => FakeResponse(200, {'data': dayJson(day, status, answer: answer)});

/// `POST /diary/days/{n}/answer`: 201 with the new entry.
FakeResponse savedResponse(String answer, {String date = '2026-12-21'}) =>
    FakeResponse(201, {'data': entryJson(answer, completedDate: date)});

final FakeResponse accessDenied = FakeResponse.error(403, 'ACCESS_DENIED');
final FakeResponse dayLocked = FakeResponse.error(403, 'DAY_LOCKED');
final FakeResponse alreadyCompletedToday = FakeResponse.error(
  422,
  'ALREADY_COMPLETED_TODAY',
);

/// A confirmed graduate on day 25 (24 answered, the last one yesterday),
/// with the device in [testTimezone] at [testNow].
TestEnvironment diaryEnv([
  Map<String, FakeResponse> routes = const {},
  DeviceTimezone? timezone,
]) => TestEnvironment(
  token: 'token',
  backend: FakeBackend({
    me: const FakeResponse(200, {'user': testUserJson}),
    verificationStatus: verification('confirmed'),
    getHome: homeResponse(),
    getDays: daysResponse(),
    getDay(24): dayResponse(
      24,
      'completed',
      answer: entryJson('Вчерашний ответ'),
    ),
    getDay(25): dayResponse(25, 'active'),
    getDay(26): dayLocked,
    ...routes,
  }),
  extraOverrides: [
    deviceTimezoneProvider.overrideWithValue(
      timezone ?? () async => testTimezone,
    ),
    diaryClockProvider.overrideWithValue(() => testNow),
  ],
);

/// Launches the app (on home) with [env] and opens [location]: switches to
/// it when it is a tab, pushes it otherwise.
Future<ProviderContainer> openDiary(
  WidgetTester tester,
  TestEnvironment env,
  String location,
) async {
  final container = await pumpApp(tester, env);
  final router = container.read(appRouterProvider);
  if (AppTab.of(location) != null) {
    router.go(location);
  } else {
    unawaited(router.push(location));
  }
  await tester.pumpAndSettle();
  return container;
}
