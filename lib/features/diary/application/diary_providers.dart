import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:hoffman/features/auth/index.dart';
import 'package:hoffman/features/diary/data/diary_repository.dart';
import 'package:hoffman/features/diary/domain/diary_day.dart';

/// `GET /diary/days` of the user with the given id. Keyed by user id like
/// the home feed: one account's progress and answers never show for the
/// next one on the same device.
final FutureProviderFamily<DiaryProgram, int> diaryProgramProvider =
    FutureProvider.autoDispose.family<DiaryProgram, int>(
      (ref, userId) => ref.watch(diaryRepositoryProvider).fetchDays(),
      // The screen shows its own retry instead.
      retry: (_, _) => null,
    );

/// The signed-in user's diary; `AsyncLoading` while signed out.
final Provider<AsyncValue<DiaryProgram>> currentDiaryProgramProvider =
    Provider.autoDispose<AsyncValue<DiaryProgram>>((ref) {
      final userId = ref.watch(signedInUserIdProvider);
      if (userId == null) return const AsyncLoading();
      return ref.watch(diaryProgramProvider(userId));
    });

/// Current time, for "already completed today". Overridden in tests.
final diaryClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// The day screen's data: the day and whether its answer has to wait.
@immutable
class DiaryDayDetail {
  const DiaryDayDetail(this.day, {this.opensTomorrow = false});

  final DiaryDay day;

  /// The day is active, but the previous one was completed on today's
  /// calendar date: one day per day, so it takes an answer only tomorrow.
  /// A hint only — the backend still decides on save
  /// (`ALREADY_COMPLETED_TODAY`).
  final bool opensTomorrow;
}

/// `YYYY-MM-DD` of [time] in the device's local timezone — the form of
/// `completed_date`.
String localDate(DateTime time) {
  final local = time.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${local.year.toString().padLeft(4, '0')}-'
      '${two(local.month)}-${two(local.day)}';
}

/// `GET /diary/days/{day}` of the user `userId`. For the active day, also
/// loads the previous one to tell whether it was completed today
/// ([DiaryDayDetail.opensTomorrow]); that check never fails the screen.
final FutureProviderFamily<DiaryDayDetail, ({int userId, int day})>
diaryDayProvider = FutureProvider.autoDispose
    .family<DiaryDayDetail, ({int userId, int day})>((ref, key) async {
      final repository = ref.watch(diaryRepositoryProvider);
      final day = await repository.fetchDay(key.day);
      if (!day.isActive || key.day <= 1) return DiaryDayDetail(day);

      final now = ref.read(diaryClockProvider)();
      try {
        final previous = await repository.fetchDay(key.day - 1);
        final completedOn = previous.answer?.completedDate;
        return DiaryDayDetail(
          day,
          opensTomorrow: completedOn != null && completedOn == localDate(now),
        );
      } on Object {
        return DiaryDayDetail(day);
      }
    }, retry: (_, _) => null);

/// The signed-in user's day `day`; `AsyncLoading` while signed out.
final ProviderFamily<AsyncValue<DiaryDayDetail>, int> currentDiaryDayProvider =
    Provider.autoDispose.family<AsyncValue<DiaryDayDetail>, int>((ref, day) {
      final userId = ref.watch(signedInUserIdProvider);
      if (userId == null) return const AsyncLoading();
      return ref.watch(diaryDayProvider((userId: userId, day: day)));
    });
