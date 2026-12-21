import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hoffman/core/router/app_routes.dart';
import 'package:hoffman/core/theme/index.dart';
import 'package:hoffman/core/widgets/index.dart';
import 'package:hoffman/features/auth/index.dart';
import 'package:hoffman/features/diary/application/diary_providers.dart';
import 'package:hoffman/features/diary/domain/diary_day.dart';
import 'package:hoffman/features/diary/presentation/diary_text.dart';
import 'package:hoffman/features/diary/presentation/widgets/diary_widgets.dart';
import 'package:hoffman/features/home/index.dart';
import 'package:hoffman/features/meditations/index.dart';

/// Дневник 100 дней — the tab's list (ТЗ 5.8), from `GET /diary/days`.
///
/// Under the section cover (Figma 2:1588): the last answered day with
/// `Смотреть →` (the earlier ones behind `Предыдущие дни`), the active day
/// highlighted with its task and `Начать →` (opens the day to answer it),
/// then the locked days with a lock. Once every day is answered, the
/// finished panel (2:1775) instead, whose `Посмотреть записи` lists them
/// all (2:1800).
///
/// Graduates only: a 403 `ACCESS_DENIED` shows the full-screen
/// [MeditationLockedView] instead.
// TODO(figma): the cover's intro panel (`Blue tint`, 2:1594) has only lorem
// ipsum and the backend sends no intro text, so it is left out.
class DiaryScreen extends ConsumerStatefulWidget {
  const DiaryScreen({super.key});

  static const Key coverKey = ValueKey('diary-cover');
  static const Key activeKey = ValueKey('diary-active');
  static const Key startKey = ValueKey('diary-start');
  static const Key finishedKey = ValueKey('diary-finished');
  static const Key viewEntriesKey = ValueKey('diary-view-entries');
  static const Key previousDaysKey = ValueKey('diary-previous-days');

  static Key dayKey(int day) => ValueKey('diary-day-$day');

  @override
  ConsumerState<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends ConsumerState<DiaryScreen> {
  /// Every answered day is listed, not only the last one.
  bool _showAllCompleted = false;

  Future<void> _refresh() async {
    final userId = ref.read(signedInUserIdProvider);
    if (userId == null) return;
    final hadData = ref.read(currentDiaryProgramProvider).hasValue;
    final provider = diaryProgramProvider(userId);
    try {
      ref.invalidate(provider);
      await ref.read(provider.future);
    } on Object {
      // Without data the error state replaces the list on its own; over
      // data the stale list stays and a snackbar tells what happened.
      if (!hadData || !mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(DiaryText.refreshFailed)));
    }
  }

  void _retry() {
    final userId = ref.read(signedInUserIdProvider);
    if (userId != null) ref.invalidate(diaryProgramProvider(userId));
  }

  @override
  Widget build(BuildContext context) {
    final program = ref.watch(currentDiaryProgramProvider);
    final padding = MediaQuery.paddingOf(context);

    if (program.error case final error?
        when isDiaryError(error, DiaryErrorCode.accessDenied)) {
      return MeditationLockedView(onBack: () => context.go(AppRoutes.home));
    }

    final Widget body;
    if (program.value case final value?) {
      body = SliverPadding(
        padding: EdgeInsets.only(bottom: padding.bottom),
        sliver: StaggeredEntrance(
          child: _Program(
            value,
            showAllCompleted: _showAllCompleted,
            onToggleCompleted: () =>
                setState(() => _showAllCompleted = !_showAllCompleted),
          ),
        ),
      );
    } else if (program.hasError) {
      body = SliverFillRemaining(
        hasScrollBody: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: padding.bottom),
          child: ErrorStateWidget(
            message: DiaryText.loadError(program.error!, DiaryText.loadFailed),
            onRetry: _retry,
          ),
        ),
      );
    } else {
      body = SliverFillRemaining(
        hasScrollBody: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: padding.bottom),
          child: const LoadingIndicator(),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        edgeOffset: padding.top,
        onRefresh: _refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // With data the section cover runs up under the status bar;
            // the loading and error states stay below it.
            if (!program.hasValue)
              SliverToBoxAdapter(child: SizedBox(height: padding.top)),
            SliverFadeSwitcher(
              state: ContentState.from(
                hasData: program.value != null,
                hasError: program.hasError,
              ),
              sliver: body,
            ),
          ],
        ),
      ),
    );
  }
}

class _Program extends StatelessWidget {
  const _Program(
    this.program, {
    required this.showAllCompleted,
    required this.onToggleCompleted,
  });

  final DiaryProgram program;
  final bool showAllCompleted;
  final VoidCallback onToggleCompleted;

  /// Space between two rows of answered days (2:1814) and of locked days
  /// (2:1716).
  static const double _completedGap = AppSpacing.lg;
  static const double _lockedGap = AppSpacing.xl;

  @override
  Widget build(BuildContext context) {
    void open(DiaryDay day) => context.push(AppRoutes.diaryDay(day.dayNumber));

    final completed = program.completed;
    final active = program.active;
    final locked = program.locked;
    final finished = program.isFinished;

    // While a day is active: the last answered day, the earlier ones behind
    // the toggle. Once finished: none until `Посмотреть записи`.
    final List<DiaryDay> shownCompleted;
    if (finished) {
      shownCompleted = showAllCompleted ? completed : const [];
    } else if (showAllCompleted || completed.length <= 1) {
      shownCompleted = completed;
    } else {
      shownCompleted = [completed.last];
    }
    final hasToggle = !finished && completed.length > 1;

    // Order of the day panels and rows in the entrance, top to bottom.
    final completedStart = finished ? 1 : 0;
    final activeIndex = completedStart + shownCompleted.length;
    final lockedStart = activeIndex + (active == null ? 0 : 1);

    Widget rows(
      List<DiaryDay> days,
      double gap,
      int start,
      Widget Function(DiaryDay) row,
    ) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppGrid.margin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, day) in days.indexed) ...[
              if (i > 0) SizedBox(height: gap),
              StaggeredEntranceItem(index: start + i, child: row(day)),
            ],
          ],
        ),
      );
    }

    return SliverMainAxisGroup(
      slivers: [
        const SliverToBoxAdapter(
          child: HomeSectionCover(
            key: DiaryScreen.coverKey,
            underStatusBar: true,
            image: HomeScreen.diaryCover,
            title: HomeText.diary,
            subtitle: HomeText.diarySubtitle,
            onSeeAll: null,
          ),
        ),
        if (program.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
              child: EmptyStateWidget(message: DiaryText.empty),
            ),
          ),
        if (finished)
          SliverToBoxAdapter(
            child: StaggeredEntranceItem(
              index: 0,
              child: DiaryFinishedPanel(
                key: DiaryScreen.finishedKey,
                buttonKey: DiaryScreen.viewEntriesKey,
                totalDays: program.totalDays,
                onViewEntries: onToggleCompleted,
              ),
            ),
          ),
        if (hasToggle)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpacing.lg),
              child: DiaryPreviousDaysToggle(
                key: DiaryScreen.previousDaysKey,
                expanded: showAllCompleted,
                onTap: onToggleCompleted,
              ),
            ),
          ),
        if (shownCompleted.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
              child: rows(
                shownCompleted,
                _completedGap,
                completedStart,
                (day) => DiaryCompletedDayRow(
                  key: DiaryScreen.dayKey(day.dayNumber),
                  day: day,
                  onTap: () => open(day),
                ),
              ),
            ),
          ),
        if (active != null)
          SliverToBoxAdapter(
            child: StaggeredEntranceItem(
              index: activeIndex,
              child: DiaryActiveDayPanel(
                key: DiaryScreen.activeKey,
                startKey: DiaryScreen.startKey,
                day: active,
                totalDays: program.totalDays,
                progress: program.progress,
                onStart: () => open(active),
              ),
            ),
          ),
        if (locked.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppGrid.margin,
              AppSpacing.xl,
              AppGrid.margin,
              AppSpacing.xl,
            ),
            // Up to 99 rows: built as they scroll in.
            sliver: SliverList.separated(
              itemCount: locked.length,
              separatorBuilder: (_, _) => const SizedBox(height: _lockedGap),
              itemBuilder: (context, i) => StaggeredEntranceItem(
                index: lockedStart + i,
                child: DiaryLockedDayRow(
                  key: DiaryScreen.dayKey(locked[i].dayNumber),
                  day: locked[i],
                  onTap: () => open(locked[i]),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
