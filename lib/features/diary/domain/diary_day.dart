import 'package:flutter/foundation.dart';

/// Where a day stands for the user (`status` of `DiaryDayResource`).
///
/// Decided by the backend from the number of saved answers: every day up
/// to that number is [completed], the next one is the single [active] day,
/// the rest are [locked].
enum DiaryDayStatus {
  locked,
  active,
  completed;

  /// An unknown or missing value is treated as [locked]: the device never
  /// opens a day the backend did not open.
  static DiaryDayStatus fromJson(Object? value) => switch (value) {
    'active' => active,
    'completed' => completed,
    _ => locked,
  };
}

/// A piece of a day's task (`blocks` of `DiaryDayResource`), in the order
/// it is shown: a paragraph of the task or an answer field.
@immutable
sealed class DiaryBlock {
  const DiaryBlock();

  /// `null` for an unknown `type` or a malformed block: it is skipped.
  static DiaryBlock? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    return switch (json['type']) {
      'text' => switch (json['text']) {
        final String text => DiaryTextBlock(text),
        _ => null,
      },
      'answer' => switch (json['field']) {
        final num field when field >= 1 => DiaryAnswerBlock(field.toInt()),
        _ => null,
      },
      _ => null,
    };
  }
}

/// A paragraph of the task, shown exactly as it comes (line breaks, lines
/// of dots and `QR-CODE` placeholders included).
final class DiaryTextBlock extends DiaryBlock {
  const DiaryTextBlock(this.text);

  final String text;

  static final RegExp _leadingBlankLines = RegExp(r'^([ \t]*\r?\n)+');
  static final RegExp _trailingBlankLines = RegExp(r'(\r?\n[ \t]*)+$');

  /// [text] without the blank lines around it: the gaps between blocks
  /// come from the layout. Lines inside are kept as they are.
  String get displayText => text
      .replaceFirst(_leadingBlankLines, '')
      .replaceFirst(_trailingBlankLines, '');

  /// Nothing but whitespace: not shown.
  bool get isBlank => text.trim().isEmpty;

  @override
  bool operator ==(Object other) =>
      other is DiaryTextBlock && other.text == text;

  @override
  int get hashCode => text.hashCode;

  @override
  String toString() => 'DiaryTextBlock($text)';
}

/// An answer field. [field] is 1-based: the answer goes at `field - 1` of
/// `answers`.
final class DiaryAnswerBlock extends DiaryBlock {
  const DiaryAnswerBlock(this.field);

  final int field;

  @override
  bool operator ==(Object other) =>
      other is DiaryAnswerBlock && other.field == field;

  @override
  int get hashCode => field.hashCode;

  @override
  String toString() => 'DiaryAnswerBlock($field)';
}

/// Answers by field number, as the backend sends them: missing or
/// malformed ones are empty strings.
List<String> _answersFromJson(Object? json) => json is List
    ? [
        for (final answer in json)
          switch (answer) {
            final String text => text,
            _ => '',
          },
      ]
    : const [];

/// The user's saved answers (`DiaryEntryResource`). Saved answers are
/// final: there is no endpoint to change them.
@immutable
class DiaryEntry {
  const DiaryEntry({
    this.answers = const [],
    this.completedDate,
    this.completedAt,
  });

  factory DiaryEntry.fromJson(Map<String, dynamic> json) {
    final completedAt = json['completed_at'] as String?;
    return DiaryEntry(
      answers: _answersFromJson(json['answers']),
      completedDate: json['completed_date'] as String?,
      completedAt: completedAt == null ? null : DateTime.tryParse(completedAt),
    );
  }

  /// By field number: the answer to field `n` is at `n - 1`.
  final List<String> answers;

  /// `YYYY-MM-DD`: the user's local calendar date of the save, in the
  /// timezone the device sent with it (`X-Timezone`).
  final String? completedDate;
  final DateTime? completedAt;
}

/// A day of the 100-day diary, from `GET /diary/days` or
/// `GET /diary/days/{n}`.
@immutable
class DiaryDay {
  const DiaryDay({
    required this.dayNumber,
    required this.title,
    required this.status,
    this.taskText,
    this.blocks,
    this.answers = const [],
    this.answer,
  });

  factory DiaryDay.fromJson(Map<String, dynamic> json) {
    final answer = json['answer'] is Map<String, dynamic>
        ? DiaryEntry.fromJson(json['answer'] as Map<String, dynamic>)
        : null;
    final blocks = json['blocks'];
    return DiaryDay(
      dayNumber: (json['day_number'] as num).toInt(),
      title: json['title'] as String? ?? '',
      status: DiaryDayStatus.fromJson(json['status']),
      taskText: json['task_text'] as String?,
      blocks: blocks is List
          ? [for (final block in blocks) ?DiaryBlock.fromJson(block)]
          : null,
      // The old `answer` object carries them too.
      answers: json['answers'] is List
          ? _answersFromJson(json['answers'])
          : answer?.answers ?? const [],
      answer: answer,
    );
  }

  /// Marks an answer field in [taskText]; [blocks] has the task already
  /// split at them.
  static const String answerMarker = '[[answer]]';

  /// 1-based.
  final int dayNumber;
  final String title;
  final DiaryDayStatus status;

  /// Plain text with line breaks and [answerMarker]s. `null` for a locked
  /// day: the backend withholds it.
  final String? taskText;

  /// The task split into paragraphs and answer fields, in order; `null`
  /// when the backend sent none (a locked day). Use [content] to show it.
  final List<DiaryBlock>? blocks;

  /// Saved answers of a completed day by field number (see [answerFor]);
  /// empty otherwise.
  final List<String> answers;

  /// Only in `GET /diary/days/{n}` of a completed day: kept for its
  /// `completed_date`.
  final DiaryEntry? answer;

  /// What the day screen shows: [blocks], or, without them, [taskText] as
  /// one paragraph with no answer fields (its [answerMarker]s removed).
  List<DiaryBlock> get content {
    final blocks = this.blocks;
    if (blocks != null && blocks.isNotEmpty) return blocks;
    final text = taskText?.replaceAll(answerMarker, '') ?? '';
    return text.trim().isEmpty ? const [] : [DiaryTextBlock(text)];
  }

  /// The task's paragraphs without its answer fields, one per line, for a
  /// short preview (the list's active day): never shows an [answerMarker].
  String get taskPreview => [
    for (final block in content)
      if (block is DiaryTextBlock && !block.isBlank) block.displayText,
  ].join('\n');

  /// The answer fields of [content], in order: `POST .../answer` takes one
  /// answer for each.
  List<DiaryAnswerBlock> get answerFields => [
    for (final block in content)
      if (block is DiaryAnswerBlock) block,
  ];

  /// The saved answer to [field]; empty when there is none (e.g. an entry
  /// saved before the task got more fields).
  String answerFor(int field) =>
      field >= 1 && field <= answers.length ? answers[field - 1] : '';

  bool get isLocked => status == DiaryDayStatus.locked;
  bool get isActive => status == DiaryDayStatus.active;
  bool get isCompleted => status == DiaryDayStatus.completed;

  DiaryDay copyWith({
    DiaryDayStatus? status,
    List<String>? answers,
    DiaryEntry? answer,
  }) => DiaryDay(
    dayNumber: dayNumber,
    title: title,
    status: status ?? this.status,
    taskText: taskText,
    blocks: blocks,
    answers: answers ?? this.answers,
    answer: answer ?? this.answer,
  );
}

/// `GET /diary/days`: every day in order, with the user's progress.
@immutable
class DiaryProgram {
  const DiaryProgram(this.days);

  /// A missing or malformed list is an empty program.
  factory DiaryProgram.fromJson(Object? json) {
    if (json is! List) return const DiaryProgram([]);
    final days = [
      for (final day in json)
        if (day is Map<String, dynamic>) DiaryDay.fromJson(day),
    ]..sort((a, b) => a.dayNumber.compareTo(b.dayNumber));
    return DiaryProgram(days);
  }

  final List<DiaryDay> days;

  int get totalDays => days.length;
  bool get isEmpty => days.isEmpty;

  List<DiaryDay> get completed => [
    for (final day in days)
      if (day.isCompleted) day,
  ];

  List<DiaryDay> get locked => [
    for (final day in days)
      if (day.isLocked) day,
  ];

  /// The single day open for an answer; `null` once every day is done.
  DiaryDay? get active {
    for (final day in days) {
      if (day.isActive) return day;
    }
    return null;
  }

  /// Every day has an answer.
  bool get isFinished => days.isNotEmpty && days.every((d) => d.isCompleted);

  /// Share of the program reached, 0–1, counted like the home progress
  /// bar: the active day of [totalDays], full once finished.
  double get progress {
    if (totalDays == 0) return 0;
    if (isFinished) return 1;
    final day = active?.dayNumber ?? completed.length;
    return (day / totalDays).clamp(0, 1);
  }
}
