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

/// A diary day (ТЗ 5.8, Figma 612:6214 `Day`), from `GET /diary/days/{n}`:
/// the header with the day number and the progress, the title, then the
/// day's blocks in order — paragraphs of the task and answer fields — and,
/// for the active day, one `Сохранить` under them all.
///
/// A completed day is read only: the same blocks, its saved answers in the
/// fields, no button. So is the active day right after it is saved.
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

  /// The blocks of the day: paragraphs and answer fields.
  static const Key taskKey = ValueKey('diary-day-task');
  static const Key saveKey = ValueKey('diary-day-save');
  static const Key savingKey = ValueKey('diary-day-saving');
  static const Key saveErrorKey = ValueKey('diary-day-save-error');

  /// The answer field number [field] (1-based).
  static Key answerFieldKey(int field) =>
      ValueKey('diary-day-answer-field-$field');

  /// The paragraph at [index] of the day's blocks.
  static Key textBlockKey(int index) => ValueKey('diary-day-text-$index');

  /// Size of the progress shown next to `Сохранить` while saving.
  static const double savingIndicatorSize = 16;

  @override
  ConsumerState<DiaryDayScreen> createState() => _DiaryDayScreenState();
}

class _DiaryDayScreenState extends ConsumerState<DiaryDayScreen> {
  /// One per answer field, by field number; made as the fields first show,
  /// with the saved answer of a completed day.
  final Map<int, TextEditingController> _fields = {};
  bool _saving = false;
  String? _saveError;

  /// Saved here in this visit: shown read only right away, without waiting
  /// for the day to load again.
  DiaryEntry? _saved;

  @override
  void dispose() {
    for (final field in _fields.values) {
      field
        ..removeListener(_onAnswerChanged)
        ..dispose();
    }
    super.dispose();
  }

  TextEditingController _field(DiaryDay day, int field) => _fields.putIfAbsent(
    field,
    () =>
        TextEditingController(text: day.answerFor(field))
          ..addListener(_onAnswerChanged),
  );

  // Rebuilds the save button's enabled state.
  void _onAnswerChanged() => setState(() {});

  /// The answers to send, one per field in order: none for a day without
  /// fields.
  List<String> _answers(DiaryDay day) => [
    for (final block in day.answerFields) _field(day, block.field).text,
  ];

  /// A day with fields needs at least one that is not blank (the backend
  /// says so too); a day without fields is saved as is.
  bool _canSave(DiaryDay day) {
    final answers = _answers(day);
    return answers.isEmpty || answers.any((a) => a.trim().isNotEmpty);
  }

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
    if (_saving || !_canSave(day)) return;
    final answers = _answers(day);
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
          .saveAnswers(day.dayNumber, answers);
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
      // The typed answers stay in the fields, so nothing is lost.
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
    // Just saved: read only, the fields keep what was typed.
    final day = saved == null
        ? loaded
        : loaded.copyWith(status: DiaryDayStatus.completed, answer: saved);
    final textTheme = Theme.of(context).textTheme;
    final padding = MediaQuery.paddingOf(context);
    final blocks = _visible(day.content);

    // The header's progress, from the list when it is at hand.
    final userId = ref.watch(signedInUserIdProvider);
    final program = userId == null
        ? null
        : ref.watch(diaryProgramProvider(userId)).value;
    final total = program == null || program.isEmpty ? null : program.totalDays;

    // 32px between the title, the blocks and the button (612:6214).
    final children = [
      if (day.title.trim().isNotEmpty)
        Text(day.title.trim(), style: textTheme.titleLarge),
      if (blocks.isNotEmpty)
        Column(
          key: DiaryDayScreen.taskKey,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, block) in blocks.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpacing.xl),
              _block(day, i, block),
            ],
          ],
        ),
      if (day.isActive) ..._form(day),
    ];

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
                for (final (i, child) in children.indexed) ...[
                  if (i > 0) const SizedBox(height: AppSpacing.xl),
                  child,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// [blocks] without blank paragraphs, and paragraphs without the blank
  /// lines around them: the gaps between blocks come from the layout.
  static List<DiaryBlock> _visible(List<DiaryBlock> blocks) => [
    for (final block in blocks)
      switch (block) {
        DiaryTextBlock() when block.isBlank => null,
        DiaryTextBlock() => DiaryTextBlock(block.displayText),
        DiaryAnswerBlock() => block,
      },
  ].nonNulls.toList();

  Widget _block(DiaryDay day, int index, DiaryBlock block) => switch (block) {
    DiaryTextBlock(:final text) => DiaryTaskText(
      key: DiaryDayScreen.textBlockKey(index),
      text: text,
    ),
    // TODO(figma): 612:6214 shows the active day only; a completed day
    // with several answers has no mockup, so it reuses the same fields,
    // read only.
    DiaryAnswerBlock(:final field) => DiaryAnswerField(
      key: DiaryDayScreen.answerFieldKey(field),
      controller: _field(day, field),
      readOnly: !day.isActive,
      enabled: !_saving,
    ),
  };

  List<Widget> _form(DiaryDay day) {
    final saveError = _saveError;
    final canSave = !_saving && _canSave(day);

    return [
      // `Сохранить` keeps its place and label; a progress turns next to it
      // while saving.
      LayoutBuilder(
        builder: (context, constraints) => Stack(
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppGridButton(
                key: DiaryDayScreen.saveKey,
                label: DiaryText.save,
                onPressed: canSave ? () => _save(day) : null,
              ),
            ),
            if (_saving)
              PositionedDirectional(
                start:
                    AppGrid.span(
                      constraints.maxWidth,
                      AppGridButton.defaultColumns,
                    ) +
                    AppSpacing.md,
                top:
                    (AppGridButton.height -
                        DiaryDayScreen.savingIndicatorSize) /
                    2,
                child: const SizedBox.square(
                  key: DiaryDayScreen.savingKey,
                  dimension: DiaryDayScreen.savingIndicatorSize,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.basicBlack,
                  ),
                ),
              ),
          ],
        ),
      ),
      if (saveError != null)
        Text(
          saveError,
          key: DiaryDayScreen.saveErrorKey,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.fireRed),
        ),
    ];
  }
}
