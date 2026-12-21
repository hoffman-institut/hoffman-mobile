import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hoffman/core/router/app_routes.dart';
import 'package:hoffman/core/theme/index.dart';
import 'package:hoffman/core/widgets/index.dart';
import 'package:hoffman/features/auth/index.dart';
import 'package:hoffman/features/diary/application/diary_providers.dart';
import 'package:hoffman/features/diary/data/diary_repository.dart';
import 'package:hoffman/features/diary/domain/diary_day.dart';
import 'package:hoffman/features/diary/presentation/diary_text.dart';
import 'package:hoffman/features/diary/presentation/widgets/diary_widgets.dart';
import 'package:hoffman/features/home/index.dart';
import 'package:hoffman/features/meditations/index.dart';

/// A diary day (ТЗ 5.8, Figma 2:1644 `Day`), from `GET /diary/days/{n}`:
/// the header with the day number and the progress, the title, the task
/// and, for the active day, the answer field and `Сохранить`.
///
/// A completed day is read only: its saved answer is shown, never
/// editable. So is the active day right after its answer is saved.
///
/// Full screen instead:
/// - 403 `ACCESS_DENIED` (not a confirmed graduate): [MeditationLockedView]
///   with its own text;
/// - 403 `DAY_LOCKED` (ahead of the user's progress), or the active day
///   when the previous one was completed today: the same view with
///   `Этот день заблокирован. Попробуйте завтра` (Figma 131:3602).
class DiaryDayScreen extends ConsumerStatefulWidget {
  const DiaryDayScreen({required this.dayNumber, super.key});

  /// `null` when the route's `:day` is not a number.
  final int? dayNumber;

  static const Key taskKey = ValueKey('diary-day-task');
  static const Key answerFieldKey = ValueKey('diary-day-answer-field');
  static const Key saveKey = ValueKey('diary-day-save');
  static const Key answerKey = ValueKey('diary-day-answer');
  static const Key saveErrorKey = ValueKey('diary-day-save-error');

  /// Lines of the answer field before it starts to grow (66px box, 2:1659).
  static const int answerMinLines = 3;

  @override
  ConsumerState<DiaryDayScreen> createState() => _DiaryDayScreenState();
}

class _DiaryDayScreenState extends ConsumerState<DiaryDayScreen> {
  final TextEditingController _answer = TextEditingController();
  bool _saving = false;
  String? _saveError;

  /// Saved here in this visit: shown read only right away, without waiting
  /// for the day to load again.
  DiaryEntry? _saved;

  @override
  void initState() {
    super.initState();
    _answer.addListener(_onAnswerChanged);
  }

  @override
  void dispose() {
    _answer
      ..removeListener(_onAnswerChanged)
      ..dispose();
    super.dispose();
  }

  // Rebuilds the save button's enabled state.
  void _onAnswerChanged() => setState(() {});

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.diary);
    }
  }

  void _reload() {
    final userId = ref.read(signedInUserIdProvider);
    final day = widget.dayNumber;
    if (userId != null && day != null) {
      ref.invalidate(diaryDayProvider((userId: userId, day: day)));
    }
  }

  Future<void> _save(DiaryDay day) async {
    final answer = _answer.text;
    if (_saving || answer.trim().isEmpty) return;
    final userId = ref.read(signedInUserIdProvider);
    if (userId == null) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      final entry = await ref
          .read(diaryRepositoryProvider)
          .saveAnswer(day.dayNumber, answer);
      // The list and the home progress move on to the next day.
      ref
        ..invalidate(diaryProgramProvider(userId))
        ..invalidate(homeSummaryProvider(userId));
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saved = entry;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(DiaryText.saved)));
    } on Object catch (error) {
      if (!mounted) return;
      // The typed answer stays in the field, so nothing is lost.
      setState(() {
        _saving = false;
        _saveError = DiaryText.saveError(error);
      });
      if (isDiaryError(error, DiaryErrorCode.accessDenied)) {
        // No longer a graduate: the day reloads into the locked view.
        _reload();
      } else if (isDiaryError(error, DiaryErrorCode.dayLocked)) {
        // Progress moved elsewhere (e.g. another device): the list is stale.
        ref.invalidate(diaryProgramProvider(userId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dayNumber = widget.dayNumber;
    final detail = dayNumber == null
        ? null
        : ref.watch(currentDiaryDayProvider(dayNumber));
    final error = detail?.error;

    if (isDiaryError(error, DiaryErrorCode.accessDenied)) {
      return MeditationLockedView(onBack: _back);
    }
    if (isDiaryError(error, DiaryErrorCode.dayLocked) ||
        (detail?.value?.opensTomorrow ?? false) && _saved == null) {
      return MeditationLockedView(
        onBack: _back,
        title: LockedOverlayText.lockedDayTitle,
      );
    }

    if (detail?.value case final value?) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: _content(value.day),
      );
    }

    final body = switch (detail) {
      null => const EmptyStateWidget(message: DiaryText.notFound),
      AsyncValue(:final error?) when isDiaryNotFound(error) =>
        const EmptyStateWidget(message: DiaryText.notFound),
      AsyncValue(:final error?) => ErrorStateWidget(
        message: DiaryText.loadError(error, DiaryText.dayLoadFailed),
        onRetry: _reload,
      ),
      _ => const LoadingIndicator(),
    };

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MeditationTopBar(onBack: _back),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }

  Widget _content(DiaryDay loaded) {
    final saved = _saved;
    final day = saved == null
        ? loaded
        : loaded.copyWith(status: DiaryDayStatus.completed, answer: saved);
    final textTheme = Theme.of(context).textTheme;
    final padding = MediaQuery.paddingOf(context);
    final task = day.taskText ?? '';

    // The header's progress, from the list when it is at hand.
    final userId = ref.watch(signedInUserIdProvider);
    final program = userId == null
        ? null
        : ref.watch(diaryProgramProvider(userId)).value;
    final total = program == null || program.isEmpty ? null : program.totalDays;

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(bottom: padding.bottom + AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DiaryDayHeader(
            dayNumber: day.dayNumber,
            totalDays: total,
            progress: total == null ? 0 : day.dayNumber / total,
            onBack: _back,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppGrid.margin,
              AppSpacing.xl,
              AppGrid.margin,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (day.title.trim().isNotEmpty) ...[
                  Text(day.title.trim(), style: textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.lg),
                ],
                if (task.isNotEmpty) ...[
                  DiaryTaskBox(key: DiaryDayScreen.taskKey, text: task),
                  const SizedBox(height: AppSpacing.xl),
                ],
                if (day.isCompleted)
                  DiaryAnswerView(
                    key: DiaryDayScreen.answerKey,
                    answer: day.answer?.answerText ?? '',
                  )
                else if (day.isActive)
                  ..._form(day),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _form(DiaryDay day) {
    final saveError = _saveError;
    final canSave = !_saving && _answer.text.trim().isNotEmpty;

    return [
      AppTextField(
        key: DiaryDayScreen.answerFieldKey,
        controller: _answer,
        enabled: !_saving,
        hintText: DiaryText.answerHint,
        fillColor: AppColors.lightBlueTint,
        keyboardType: TextInputType.multiline,
        textInputAction: TextInputAction.newline,
        minLines: DiaryDayScreen.answerMinLines,
        maxLines: null,
        contentPadding: const EdgeInsets.all(AppSpacing.md),
      ),
      const SizedBox(height: AppSpacing.xl),
      Align(
        alignment: Alignment.centerLeft,
        child: AppGridButton(
          key: DiaryDayScreen.saveKey,
          label: DiaryText.save,
          onPressed: canSave ? () => _save(day) : null,
        ),
      ),
      if (saveError != null) ...[
        const SizedBox(height: AppSpacing.md),
        Text(
          saveError,
          key: DiaryDayScreen.saveErrorKey,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.fireRed),
        ),
      ],
    ];
  }
}
