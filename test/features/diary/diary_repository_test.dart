import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoffman/core/errors/index.dart';
import 'package:hoffman/core/network/index.dart';
import 'package:hoffman/features/diary/index.dart';

import '../../helpers/app_harness.dart';
import 'diary_harness.dart';

/// The real [DioClient] over [backend], as in the app.
DiaryRepository _repository(FakeBackend backend, {DeviceTimezone? timezone}) {
  final dio = DioClient(
    dio: Dio()..httpClientAdapter = backend,
    tokenStorage: FakeTokenStorage('token'),
    onLogout: () {},
  ).dio;
  return DiaryRepository(dio, timezone ?? () async => testTimezone);
}

Future<ApiException> _apiError(Future<Object?> Function() call) async {
  try {
    await call();
  } on ApiException catch (e) {
    return e;
  }
  fail('no ApiException');
}

void main() {
  group('DiaryRepository', () {
    test('fetchDays: GET /diary/days, every day in order', () async {
      final backend = FakeBackend({getDays: daysResponse()});

      final program = await _repository(backend).fetchDays();

      expect(backend.requestsTo(getDays), hasLength(1));
      expect(program.totalDays, 100);
      expect(program.active?.dayNumber, 25);
    });

    test('fetchDay: GET /diary/days/{n} with the saved answer', () async {
      final backend = FakeBackend({
        getDay(24): dayResponse(24, 'completed', answer: entryJson('Ответ')),
      });

      final day = await _repository(backend).fetchDay(24);

      expect(day.dayNumber, 24);
      expect(day.isCompleted, isTrue);
      expect(day.answer?.answerText, 'Ответ');
    });

    test('saveAnswer: POST {answer} with the device timezone in '
        'X-Timezone', () async {
      final backend = FakeBackend({
        postAnswer(25): savedResponse('Мой ответ\nвторая строка'),
      });

      final entry = await _repository(backend)
          .saveAnswer(25, 'Мой ответ\nвторая строка');

      final request = backend.requestsTo(postAnswer(25)).single;
      expect(request.data, {'answer': 'Мой ответ\nвторая строка'});
      expect(request.headers[DiaryRepository.timezoneHeader], testTimezone);
      expect(request.headers['Authorization'], 'Bearer token');
      expect(entry.answerText, 'Мой ответ\nвторая строка');
      expect(entry.completedDate, '2026-12-21');
    });

    test('saveAnswer: no timezone, no request', () async {
      final backend = FakeBackend({postAnswer(25): savedResponse('x')});

      await expectLater(
        _repository(
          backend,
          timezone: () async => throw Exception('no plugin'),
        ).saveAnswer(25, 'x'),
        throwsA(isA<DiaryTimezoneException>()),
      );
      await expectLater(
        _repository(backend, timezone: () async => '').saveAnswer(25, 'x'),
        throwsA(isA<DiaryTimezoneException>()),
      );
      expect(backend.requestsTo(postAnswer(25)), isEmpty);
    });

    group('errors keep the backend code', () {
      for (final (name, response, code, failure) in [
        (
          'not a graduate',
          accessDenied,
          DiaryErrorCode.accessDenied,
          isA<AccessDeniedFailure>(),
        ),
        (
          'a day ahead',
          dayLocked,
          DiaryErrorCode.dayLocked,
          isA<AccessDeniedFailure>(),
        ),
        (
          'second day today',
          alreadyCompletedToday,
          DiaryErrorCode.alreadyCompletedToday,
          isA<ValidationFailure>(),
        ),
      ]) {
        test(name, () async {
          final backend = FakeBackend({
            getDays: response,
            getDay(26): response,
            postAnswer(26): response,
          });
          final repository = _repository(backend);

          for (final call in <Future<Object?> Function()>[
            repository.fetchDays,
            () => repository.fetchDay(26),
            () => repository.saveAnswer(26, 'x'),
          ]) {
            final error = await _apiError(call);
            expect(error.code, code);
            expect(error.failure, failure);
          }
        });
      }

      test('offline: a network failure', () async {
        final backend = FakeBackend()..offline = true;

        final error = await _apiError(_repository(backend).fetchDays);

        expect(error.isNetwork, isTrue);
      });
    });
  });
}
