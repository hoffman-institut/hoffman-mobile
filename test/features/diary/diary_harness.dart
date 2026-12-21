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

/// Backend `DiaryEntryResource`: the answers by field number.
Map<String, Object?> entryJson(
  List<String> answers, {
  String completedDate = '2026-12-20',
}) => {
  'answers': answers,
  'completed_date': completedDate,
  'completed_at': '${completedDate}T21:15:00+03:00',
};

/// `{"type": "text"}` block.
Map<String, Object?> textBlock(String text) => {'type': 'text', 'text': text};

/// `{"type": "answer"}` block of field [field] (1-based).
Map<String, Object?> answerBlock(int field) => {
  'type': 'answer',
  'field': field,
};

/// The default blocks of a day: its task, then one answer field.
List<Map<String, Object?>> defaultBlocks(int day) => [
  textBlock(taskText(day)),
  answerBlock(1),
];

/// `task_text` as the backend builds it from [blocks]: the paragraphs
/// joined, an `[[answer]]` marker for each field.
String taskTextOf(List<Map<String, Object?>> blocks) => [
  for (final block in blocks)
    if (block['type'] == 'text')
      block['text']! as String
    else
      DiaryDay.answerMarker,
].join('\n');

/// Backend `DiaryDayResource`: the task and its blocks are withheld for a
/// locked day; the answers only come with a completed day's detail, both
/// as `answers` and inside the old `answer` object.
Map<String, Object?> dayJson(
  int day,
  String status, {
  String? title,
  List<Map<String, Object?>>? blocks,
  Map<String, Object?>? answer,
}) {
  final dayBlocks = blocks ?? defaultBlocks(day);
  return {
    'day_number': day,
    'title': title ?? 'Тема $day',
    'task_text': status == 'locked' ? null : taskTextOf(dayBlocks),
    'blocks': status == 'locked' ? null : dayBlocks,
    'status': status,
    if (answer != null) 'answers': answer['answers'],
    'answer': ?answer,
  };
}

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
  List<Map<String, Object?>>? blocks,
  Map<String, Object?>? answer,
}) => FakeResponse(200, {
  'data': dayJson(day, status, blocks: blocks, answer: answer),
});

/// `POST /diary/days/{n}/answer`: 201 with the new entry.
FakeResponse savedResponse(
  List<String> answers, {
  String date = '2026-12-21',
}) => FakeResponse(201, {'data': entryJson(answers, completedDate: date)});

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
      answer: entryJson(['Вчерашний ответ']),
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
