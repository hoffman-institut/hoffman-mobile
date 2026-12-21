import 'package:flutter_test/flutter_test.dart';
import 'package:hoffman/features/diary/index.dart';

import 'diary_harness.dart';

List<Object?> _list(Object? body) =>
    (body! as Map<String, Object?>)['data']! as List<Object?>;

void main() {
  group('DiaryDay.fromJson', () {
    test('parses an active day: title, status and the task as is', () {
      final day = DiaryDay.fromJson(dayJson(25, 'active'));

      expect(day.dayNumber, 25);
      expect(day.title, 'Тема 25');
      expect(day.status, DiaryDayStatus.active);
      expect(day.isActive, isTrue);
      // Line breaks, dots and the QR placeholder are kept untouched.
      expect(day.taskText, taskText(25));
      expect(day.taskText, contains('\n..........................\nQR-CODE'));
      expect(day.answer, isNull);
    });

    test('parses a completed day with its answer', () {
      final day = DiaryDay.fromJson(
        dayJson(24, 'completed', answer: entryJson('Мой ответ')),
      );

      expect(day.isCompleted, isTrue);
      expect(day.answer?.answerText, 'Мой ответ');
      expect(day.answer?.completedDate, '2026-12-20');
      expect(
        day.answer?.completedAt,
        DateTime.parse('2026-12-20T21:15:00+03:00'),
      );
    });

    test('a locked day comes without its task', () {
      final day = DiaryDay.fromJson(dayJson(26, 'locked'));

      expect(day.isLocked, isTrue);
      expect(day.taskText, isNull);
    });

    test('an unknown or missing status is treated as locked', () {
      expect(DiaryDayStatus.fromJson('archived'), DiaryDayStatus.locked);
      expect(DiaryDayStatus.fromJson(null), DiaryDayStatus.locked);
      expect(
        DiaryDay.fromJson(const {'day_number': 3, 'title': 'x'}).isLocked,
        isTrue,
      );
    });
  });

  group('DiaryProgram.fromJson', () {
    test('day 25 of 100: 24 completed, one active, 75 locked', () {
      final program = DiaryProgram.fromJson(_list(daysResponse().body));

      expect(program.totalDays, 100);
      expect(program.completed.map((d) => d.dayNumber), [
        for (var i = 1; i <= 24; i++) i,
      ]);
      expect(program.active?.dayNumber, 25);
      expect(program.locked, hasLength(75));
      expect(program.isFinished, isFalse);
      // Same as the home progress bar: the active day of the total.
      expect(program.progress, 0.25);
    });

    test('days are put in order', () {
      final program = DiaryProgram.fromJson([
        dayJson(3, 'locked'),
        dayJson(1, 'completed'),
        dayJson(2, 'active'),
      ]);

      expect(program.days.map((d) => d.dayNumber), [1, 2, 3]);
    });

    test('the first day: nothing completed yet', () {
      final program = DiaryProgram.fromJson(
        _list(daysResponse(completed: 0, total: 5).body),
      );

      expect(program.completed, isEmpty);
      expect(program.active?.dayNumber, 1);
      expect(program.progress, 0.2);
    });

    test('every day answered: finished, no active day, full progress', () {
      final program = DiaryProgram.fromJson(
        _list(daysResponse(completed: 100).body),
      );

      expect(program.isFinished, isTrue);
      expect(program.active, isNull);
      expect(program.progress, 1);
    });

    test('a missing or malformed list is an empty program', () {
      expect(DiaryProgram.fromJson(null).isEmpty, isTrue);
      expect(DiaryProgram.fromJson(const {'days': 1}).isEmpty, isTrue);
      expect(DiaryProgram.fromJson(const ['x', 1]).isEmpty, isTrue);
      expect(DiaryProgram.fromJson(const <Object>[]).isFinished, isFalse);
      expect(DiaryProgram.fromJson(const <Object>[]).progress, 0);
    });
  });

  group('localDate', () {
    test('YYYY-MM-DD of the local calendar day', () {
      expect(localDate(DateTime(2026, 1, 5, 23, 59)), '2026-01-05');
      expect(localDate(DateTime(2026, 12, 21)), '2026-12-21');
    });
  });
}
