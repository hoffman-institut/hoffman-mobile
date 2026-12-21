import 'package:flutter_test/flutter_test.dart';
import 'package:hoffman/features/diary/index.dart';

import 'diary_harness.dart';

const Object _missing = Object();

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
      expect(day.content, [
        DiaryTextBlock(taskText(25)),
        const DiaryAnswerBlock(1),
      ]);
      expect(
        (day.content.first as DiaryTextBlock).text,
        contains('\n..........................\nQR-CODE'),
      );
      expect(day.answers, isEmpty);
      expect(day.answer, isNull);
    });

    test('parses a completed day with its answers', () {
      final day = DiaryDay.fromJson(
        dayJson(24, 'completed', answer: entryJson(['Мой ответ'])),
      );

      expect(day.isCompleted, isTrue);
      expect(day.answers, ['Мой ответ']);
      expect(day.answerFor(1), 'Мой ответ');
      expect(day.answer?.answers, ['Мой ответ']);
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
      expect(day.blocks, isNull);
      expect(day.content, isEmpty);
      expect(day.answerFields, isEmpty);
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

  group('DiaryDay blocks', () {
    test('text and answer blocks in the order they come', () {
      final day = DiaryDay.fromJson(
        dayJson(
          25,
          'active',
          blocks: [
            textBlock('Абзац 1.\n\n.........'),
            answerBlock(1),
            textBlock('Абзац 2'),
            answerBlock(2),
            textBlock('Абзац 3'),
          ],
        ),
      );

      expect(day.content, const [
        DiaryTextBlock('Абзац 1.\n\n.........'),
        DiaryAnswerBlock(1),
        DiaryTextBlock('Абзац 2'),
        DiaryAnswerBlock(2),
        DiaryTextBlock('Абзац 3'),
      ]);
      expect(day.answerFields, const [
        DiaryAnswerBlock(1),
        DiaryAnswerBlock(2),
      ]);
    });

    test('taskPreview: the paragraphs without fields, markers or blank '
        'lines around them', () {
      final day = DiaryDay.fromJson(
        dayJson(
          25,
          'active',
          blocks: [
            textBlock('\nАбзац 1.\n\n.........\n'),
            answerBlock(1),
            textBlock(' \n '),
            answerBlock(2),
            textBlock('Абзац 2'),
          ],
        ),
      );

      expect(day.taskText, contains(DiaryDay.answerMarker));
      expect(day.taskPreview, 'Абзац 1.\n\n.........\nАбзац 2');
      // Without blocks, from task_text with its markers removed.
      final legacy = DiaryDay.fromJson({
        ...dayJson(25, 'active'),
        'blocks': null,
        'task_text': '[[answer]]\nТекст [[answer]]',
      });
      expect(legacy.taskPreview, isNot(contains(DiaryDay.answerMarker)));
      expect(DiaryDay.fromJson(dayJson(26, 'locked')).taskPreview, isEmpty);
    });

    test('a day without fields has only paragraphs', () {
      final day = DiaryDay.fromJson(
        dayJson(25, 'active', blocks: [textBlock('Просто прочитайте')]),
      );

      expect(day.content, const [DiaryTextBlock('Просто прочитайте')]);
      expect(day.answerFields, isEmpty);
    });

    test('unknown or malformed blocks are skipped', () {
      final day = DiaryDay.fromJson({
        ...dayJson(25, 'active'),
        'blocks': [
          textBlock('Текст'),
          const {'type': 'video', 'url': 'x'},
          const {'type': 'text'},
          const {'type': 'answer'},
          const {'type': 'answer', 'field': 0},
          const {'type': 'answer', 'field': '2'},
          'answer',
          null,
          answerBlock(1),
        ],
      });

      expect(day.content, const [DiaryTextBlock('Текст'), DiaryAnswerBlock(1)]);
    });

    for (final (name, blocks) in [
      ('missing', _missing),
      ('null', null),
      ('empty', const <Object>[]),
      ('not a list', 'text'),
    ]) {
      test('blocks $name: the task as one paragraph without fields', () {
        final json = {
          ...dayJson(25, 'active'),
          'task_text': 'Начало\n[[answer]]\nКонец',
        };
        if (identical(blocks, _missing)) {
          json.remove('blocks');
        } else {
          json['blocks'] = blocks;
        }
        final day = DiaryDay.fromJson(json);

        expect(day.content, const [DiaryTextBlock('Начало\n\nКонец')]);
        expect(day.answerFields, isEmpty);
      });
    }

    test('saved answers by field number; missing ones are empty', () {
      final day = DiaryDay.fromJson({
        ...dayJson(
          24,
          'completed',
          blocks: [answerBlock(1), answerBlock(2), answerBlock(3)],
        ),
        'answers': const ['Один', null, 'Три'],
      });

      expect(day.answerFor(1), 'Один');
      expect(day.answerFor(2), '');
      expect(day.answerFor(3), 'Три');
      // An entry saved before the task got more fields.
      expect(
        DiaryDay.fromJson({
          ...dayJson(24, 'completed'),
          'answers': const ['Один'],
        }).answerFor(2),
        '',
      );
    });

    test('without top-level answers, those of the old answer object', () {
      final day = DiaryDay.fromJson({
        ...dayJson(24, 'completed'),
        'answer': entryJson(['Старый']),
      });

      expect(day.answers, ['Старый']);
      expect(day.answer?.completedDate, '2026-12-20');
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
