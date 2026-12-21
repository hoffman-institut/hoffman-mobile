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

/// The user's saved answer (`DiaryEntryResource`). Saved answers are final:
/// there is no endpoint to change them.
@immutable
class DiaryEntry {
  const DiaryEntry({
    required this.answerText,
    this.completedDate,
    this.completedAt,
  });

  factory DiaryEntry.fromJson(Map<String, dynamic> json) {
    final completedAt = json['completed_at'] as String?;
    return DiaryEntry(
      answerText: json['answer_text'] as String? ?? '',
      completedDate: json['completed_date'] as String?,
      completedAt: completedAt == null ? null : DateTime.tryParse(completedAt),
    );
  }

  final String answerText;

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
    this.answer,
  });

  factory DiaryDay.fromJson(Map<String, dynamic> json) {
    final answer = json['answer'];
    return DiaryDay(
      dayNumber: (json['day_number'] as num).toInt(),
      title: json['title'] as String? ?? '',
      status: DiaryDayStatus.fromJson(json['status']),
      taskText: json['task_text'] as String?,
      answer: answer is Map<String, dynamic>
          ? DiaryEntry.fromJson(answer)
          : null,
    );
  }

  /// 1-based.
  final int dayNumber;
  final String title;
  final DiaryDayStatus status;

  /// Plain text with line breaks, shown exactly as it comes (lines of dots
  /// and `QR-CODE` placeholders included). `null` for a locked day: the
  /// backend withholds it.
  final String? taskText;

  /// Only in `GET /diary/days/{n}` of a completed day.
  final DiaryEntry? answer;

  bool get isLocked => status == DiaryDayStatus.locked;
  bool get isActive => status == DiaryDayStatus.active;
  bool get isCompleted => status == DiaryDayStatus.completed;

  DiaryDay copyWith({DiaryDayStatus? status, DiaryEntry? answer}) => DiaryDay(
    dayNumber: dayNumber,
    title: title,
    status: status ?? this.status,
    taskText: taskText,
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
