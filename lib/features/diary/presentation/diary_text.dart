import 'package:hoffman/core/errors/index.dart';
import 'package:hoffman/core/widgets/index.dart';
import 'package:hoffman/features/auth/index.dart';
import 'package:hoffman/features/diary/data/diary_repository.dart';

/// Backend `error.code`s of the diary.
abstract final class DiaryErrorCode {
  static const String accessDenied = 'ACCESS_DENIED';
  static const String dayLocked = 'DAY_LOCKED';
  static const String alreadyCompletedToday = 'ALREADY_COMPLETED_TODAY';
}

/// Whether [error] is the backend's [code].
bool isDiaryError(Object? error, String code) =>
    error is ApiException && error.code == code;

/// Whether [error] is the backend's 404.
bool isDiaryNotFound(Object? error) =>
    error is ApiException && error.failure is NotFoundFailure;

/// Texts of the diary screens (ТЗ 5.8).
abstract final class DiaryText {
  static const String previousDays = 'Предыдущие дни';
  static const String hidePreviousDays = 'Скрыть предыдущие дни';
  static const String view = 'Смотреть';
  static const String start = 'Начать';
  static const String task = 'Задание';
  static const String viewEntries = 'Посмотреть записи';
  static const String answerHint = 'Ваш ответ';
  static const String yourAnswer = 'Ваш ответ';
  static const String save = 'Сохранить';
  static const String saved = 'Ответ сохранён';

  // TODO(figma): the finished-diary panel (2:1775) has lorem ipsum here.
  static const String finishedText =
      'Вы прошли все дни дневника. Ваши ответы сохранены — их можно '
      'перечитать в любой момент.';

  static const String loadFailed = 'Не удалось загрузить дневник';
  static const String dayLoadFailed = 'Не удалось загрузить день';
  static const String refreshFailed = 'Не удалось обновить данные';
  static const String empty = 'Задания дневника пока не добавлены';
  static const String notFound = 'Такого дня в дневнике нет';

  /// A day was already completed today (`ALREADY_COMPLETED_TODAY`).
  static const String alreadyCompletedToday =
      'Сегодня день уже пройден, следующий откроется завтра';

  /// Saving a day that is not the active one (`DAY_LOCKED` on save).
  static const String dayLockedOnSave =
      'Этот день сейчас закрыт для ответа: дни проходят по порядку, '
      'по одному в сутки';
  static const String saveFailed =
      'Не удалось сохранить ответ. Попробуйте ещё раз';
  static const String invalidAnswer =
      'Ответ не сохранён. Проверьте текст и попробуйте ещё раз';
  static const String timezoneUnavailable =
      'Не удалось определить часовой пояс устройства. Проверьте настройки '
      'даты и времени';

  /// `День 25`.
  static String day(int day) => 'День $day';

  /// `День 24. Одиночество`; just `День 24` without a title.
  static String dayTitle(int day, String title) => title.trim().isEmpty
      ? DiaryText.day(day)
      : '${DiaryText.day(day)}. ${title.trim()}';

  /// The active day heading of the list (2:1627): the number on its own
  /// line above the title.
  static String activeDayTitle(int day, String title) => title.trim().isEmpty
      ? DiaryText.day(day)
      : '${DiaryText.day(day)}.\n${title.trim()}';

  /// `100 дней позади`.
  static String finishedTitle(int total) =>
      '$total ${_plural(total, 'день', 'дня', 'дней')} позади';

  /// Full-screen load failure text for [error], or [fallback] unless offline.
  static String loadError(Object error, String fallback) =>
      error is ApiException && error.isNetwork
      ? AuthErrorText.network
      : fallback;

  /// What went wrong saving an answer, for the message under the button.
  static String saveError(Object error) {
    if (error is DiaryTimezoneException) return timezoneUnavailable;
    if (error is! ApiException) return saveFailed;
    if (error.isNetwork) return AuthErrorText.network;
    return switch (error.code) {
      DiaryErrorCode.alreadyCompletedToday => alreadyCompletedToday,
      DiaryErrorCode.dayLocked => dayLockedOnSave,
      DiaryErrorCode.accessDenied =>
        LockedOverlayText.graduatesOnlySectionTitle,
      _ when error.failure is ValidationFailure => invalidAnswer,
      _ => saveFailed,
    };
  }

  static String _plural(int n, String one, String few, String many) {
    final mod100 = n % 100;
    if (mod100 >= 11 && mod100 <= 14) return many;
    return switch (n % 10) {
      1 => one,
      2 || 3 || 4 => few,
      _ => many,
    };
  }
}
