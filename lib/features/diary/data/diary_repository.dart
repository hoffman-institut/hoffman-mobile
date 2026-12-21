import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:hoffman/core/errors/index.dart';
import 'package:hoffman/core/network/index.dart';
import 'package:hoffman/features/diary/domain/diary_day.dart';

/// IANA identifier of the device timezone, e.g. `Europe/Moscow`.
typedef DeviceTimezone = Future<String> Function();

/// The device timezone could not be read, so an answer cannot be saved:
/// the backend decides the calendar day from it.
class DiaryTimezoneException implements Exception {
  const DiaryTimezoneException(this.cause);

  final Object cause;

  @override
  String toString() => 'DiaryTimezoneException($cause)';
}

/// The 100-day diary (`/api/v1/diary`), graduates only: every call throws
/// [ApiException] with `ACCESS_DENIED` (403) for anyone else.
class DiaryRepository {
  DiaryRepository(this._dio, this._timezone);

  static const String _path = '/api/v1/diary/days';

  /// Header the backend reads the device timezone from.
  static const String timezoneHeader = 'X-Timezone';

  final Dio _dio;
  final DeviceTimezone _timezone;

  /// Every day with its status. Locked days come without `task_text`.
  Future<DiaryProgram> fetchDays() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(_path);
      return DiaryProgram.fromJson(response.data?['data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  /// One day, with the saved answers once completed. A day ahead of the
  /// user's progress throws `DAY_LOCKED` (403); an unknown one, 404.
  Future<DiaryDay> fetchDay(int dayNumber) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '$_path/$dayNumber',
      );
      return DiaryDay.fromJson(
        response.data?['data'] as Map<String, dynamic>? ?? const {},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  /// Saves the answers of the active day, one per answer field in the
  /// order of [DiaryDay.answerFields] (none for a day without fields), with
  /// the device timezone in [timezoneHeader]. Throws `DAY_LOCKED` (403) for
  /// any other day, `ALREADY_COMPLETED_TODAY` (422) when a day was already
  /// completed on the user's current calendar date and `VALIDATION_ERROR`
  /// (422) for a wrong number of answers, all of them blank or one too
  /// long; [DiaryTimezoneException] when the timezone cannot be read
  /// (nothing is sent then).
  Future<DiaryEntry> saveAnswers(int dayNumber, List<String> answers) async {
    final String timezone;
    try {
      timezone = await _timezone();
    } on Object catch (e) {
      throw DiaryTimezoneException(e);
    }
    if (timezone.isEmpty) {
      throw const DiaryTimezoneException('empty timezone');
    }

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '$_path/$dayNumber/answer',
        data: {'answers': answers},
        options: Options(headers: {timezoneHeader: timezone}),
      );
      return DiaryEntry.fromJson(
        response.data?['data'] as Map<String, dynamic>? ?? const {},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}

/// The device timezone from the platform. Overridden in tests.
final deviceTimezoneProvider = Provider<DeviceTimezone>(
  (ref) =>
      () async => (await FlutterTimezone.getLocalTimezone()).identifier,
);

final diaryRepositoryProvider = Provider<DiaryRepository>((ref) {
  return DiaryRepository(
    ref.watch(dioProvider),
    ref.watch(deviceTimezoneProvider),
  );
});
