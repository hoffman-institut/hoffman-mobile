import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoffman/core/errors/index.dart';
import 'package:hoffman/core/widgets/index.dart';
import 'package:hoffman/features/auth/index.dart';
import 'package:hoffman/features/diary/index.dart';

ApiException _error(int status, String code) => ApiException.fromDio(
  DioException(
    requestOptions: RequestOptions(),
    type: DioExceptionType.badResponse,
    response: Response(
      requestOptions: RequestOptions(),
      statusCode: status,
      data: {
        'error': {'code': code, 'message': code, 'fields': <String, Object>{}},
      },
    ),
  ),
);

void main() {
  group('DiaryText.saveError', () {
    test('says in Russian why the answer was not saved', () {
      expect(
        DiaryText.saveError(_error(422, 'ALREADY_COMPLETED_TODAY')),
        'Сегодня день уже пройден, следующий откроется завтра',
      );
      expect(
        DiaryText.saveError(_error(403, 'DAY_LOCKED')),
        DiaryText.dayLockedOnSave,
      );
      expect(
        DiaryText.saveError(_error(403, 'ACCESS_DENIED')),
        LockedOverlayText.graduatesOnlySectionTitle,
      );
      expect(
        DiaryText.saveError(_error(422, 'VALIDATION_ERROR')),
        DiaryText.invalidAnswer,
      );
      expect(
        DiaryText.saveError(_error(500, 'SERVER_ERROR')),
        DiaryText.saveFailed,
      );
      expect(
        DiaryText.saveError(const ApiException(Failure.network())),
        AuthErrorText.network,
      );
      expect(
        DiaryText.saveError(const DiaryTimezoneException('x')),
        DiaryText.timezoneUnavailable,
      );
      expect(DiaryText.saveError(StateError('x')), DiaryText.saveFailed);
    });
  });

  test('day titles', () {
    expect(DiaryText.dayTitle(24, 'Одиночество'), 'День 24. Одиночество');
    expect(DiaryText.dayTitle(24, ' '), 'День 24');
    expect(DiaryText.activeDayTitle(25, 'Сад'), 'День 25.\nСад');
    expect(DiaryText.finishedTitle(100), '100 дней позади');
    expect(DiaryText.finishedTitle(21), '21 день позади');
    expect(DiaryText.finishedTitle(3), '3 дня позади');
  });
}
