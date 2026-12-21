import 'package:flutter/material.dart';
import 'package:hoffman/core/theme/index.dart';
import 'package:hoffman/core/widgets/index.dart';
import 'package:hoffman/features/diary/domain/diary_day.dart';
import 'package:hoffman/features/diary/presentation/diary_text.dart';
import 'package:hoffman/features/home/index.dart';
import 'package:hoffman/features/meditations/index.dart';

// Building blocks of the diary screens: the list (Figma 2:1588 `Diary
// previous day`, 2:1705 `Diary first day`, 2:1775 `Diary finished`, 2:1800
// `All days`) and the day (2:1644 `Day`).

/// Size of the lock next to a locked day's number (2:1620).
const double _lockSize = 20;

/// The day of the list open for an answer (2:1626): a `Light blue tint`
/// panel with `День 25.` over the title, the progress, the task next to
/// its `Задание` label, and `Начать →`.
class DiaryActiveDayPanel extends StatelessWidget {
  const DiaryActiveDayPanel({
    required this.day,
    required this.totalDays,
    required this.progress,
    required this.onStart,
    super.key,
    this.startKey,
  });

  /// The task's preview stops here; the day screen shows all of it.
  static const int taskPreviewLines = 7;

  /// The `Задание` label column, in [AppGrid] columns (130px of 361).
  static const int labelColumns = 3;

  final DiaryDay day;
  final int totalDays;
  final double progress;
  final VoidCallback onStart;
  final Key? startKey;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    // The paragraphs only: no answer fields, no `[[answer]]` markers.
    final task = day.taskPreview;

    return _Panel(
      children: [
        Semantics(
          header: true,
          child: Text(
            DiaryText.activeDayTitle(day.dayNumber, day.title),
            style: textTheme.titleLarge,
          ),
        ),
        DiaryProgressTrack(totalDays: totalDays, value: progress),
        if (task.trim().isNotEmpty)
          LayoutBuilder(
            builder: (context, constraints) => Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: AppGrid.span(constraints.maxWidth, labelColumns),
                  child: const DiaryTaskLabel(),
                ),
                Expanded(
                  child: Text(
                    task,
                    maxLines: taskPreviewLines,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.softBlack,
                    ),
                  ),
                ),
              ],
            ),
          ),
        AppGridButton(
          key: startKey,
          label: DiaryText.start,
          variant: AppButtonVariant.secondary,
          trailingIcon: Icons.arrow_forward_rounded,
          onPressed: onStart,
        ),
      ],
    );
  }
}

/// Every day done (2:1788): `100 дней позади`, the full progress, a note
/// and `Посмотреть записи →`, which lists the answered days.
class DiaryFinishedPanel extends StatelessWidget {
  const DiaryFinishedPanel({
    required this.totalDays,
    required this.onViewEntries,
    super.key,
    this.buttonKey,
  });

  /// `Посмотреть записи →` is 177px wide in the mockup.
  static const int buttonColumns = 4;

  final int totalDays;
  final VoidCallback onViewEntries;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return _Panel(
      children: [
        Semantics(
          header: true,
          child: Text(
            DiaryText.finishedTitle(totalDays),
            style: textTheme.titleLarge,
          ),
        ),
        DiaryProgressTrack(totalDays: totalDays, value: 1),
        Text(
          DiaryText.finishedText,
          style: textTheme.bodySmall?.copyWith(color: AppColors.softBlack),
        ),
        AppGridButton(
          key: buttonKey,
          label: DiaryText.viewEntries,
          variant: AppButtonVariant.secondary,
          trailingIcon: Icons.arrow_forward_rounded,
          columns: buttonColumns,
          onPressed: onViewEntries,
        ),
      ],
    );
  }
}

/// `Light blue tint`, full width, 32px vertical and 16px side padding,
/// 24px between the [children].
class _Panel extends StatelessWidget {
  const _Panel({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.lightBlueTint,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppGrid.margin,
          vertical: AppSpacing.xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpacing.lg),
              child,
            ],
          ],
        ),
      ),
    );
  }
}

/// `✎ Задание` (2:1635).
class DiaryTaskLabel extends StatelessWidget {
  const DiaryTaskLabel({super.key});

  // TODO(figma): the mockup's `ink_pen` glyph is not in the Material icon
  // font of the SDK; `edit` is the closest one.
  static const IconData icon = Icons.edit_rounded;
  static const double iconSize = 16;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(icon, size: iconSize, color: AppColors.basicBlack),
        const SizedBox(width: AppSpacing.xs),
        Text(DiaryText.task, style: Theme.of(context).textTheme.labelMedium),
      ],
    );
  }
}

/// An answered day (2:1600): `День 24. Одиночество` and `Смотреть →`
/// (`tool link`, 180px of 361). The whole row opens the day.
class DiaryCompletedDayRow extends StatelessWidget {
  const DiaryCompletedDayRow({
    required this.day,
    required this.onTap,
    super.key,
  });

  /// Width of the `Смотреть →` row in [AppGrid] columns.
  static const int linkColumns = 4;
  static const double _iconSize = 16;

  final DiaryDay day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final title = DiaryText.dayTitle(day.dayNumber, day.title);

    return Semantics(
      button: true,
      label: '$title. ${DiaryText.view}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: textTheme.titleLarge),
            const SizedBox(height: AppSpacing.lg),
            LayoutBuilder(
              builder: (context, constraints) => SizedBox(
                width: AppGrid.boundary(constraints.maxWidth, linkColumns),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(DiaryText.view, style: textTheme.labelMedium),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      size: _iconSize,
                      color: AppColors.basicBlack,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A day not open yet (2:1609): `День 26` with the lock; its title, if
/// any, below. The task stays hidden (the backend withholds it). Tapping
/// opens the day screen, which says it is locked.
class DiaryLockedDayRow extends StatelessWidget {
  const DiaryLockedDayRow({required this.day, required this.onTap, super.key});

  final DiaryDay day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final title = day.title.trim();

    return Semantics(
      button: true,
      label: [
        DiaryText.day(day.dayNumber),
        if (title.isNotEmpty) title,
        LockedMark.semanticLabel,
      ].join('. '),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(DiaryText.day(day.dayNumber), style: textTheme.titleLarge),
                const SizedBox(width: AppSpacing.md),
                const Icon(
                  Icons.lock,
                  size: _lockSize,
                  color: AppColors.basicBlack,
                ),
              ],
            ),
            // TODO(figma): the mockup blurs dummy text here; the title is
            // the only thing the backend gives for a locked day.
            if (title.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                title,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.softBlack,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// `^ Предыдущие дни` (2:1623): shows the earlier answered days above the
/// last one; expanded, it folds them back.
class DiaryPreviousDaysToggle extends StatelessWidget {
  const DiaryPreviousDaysToggle({
    required this.expanded,
    required this.onTap,
    super.key,
  });

  static const double height = 53;

  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = expanded
        ? DiaryText.hidePreviousDays
        : DiaryText.previousDays;

    return Semantics(
      button: true,
      expanded: expanded,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                expanded
                    ? Icons.expand_more_rounded
                    : Icons.expand_less_rounded,
                size: TopBarIconButton.iconSize,
                color: AppColors.basicBlack,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(label, style: Theme.of(context).textTheme.labelMedium),
            ],
          ),
        ),
      ),
    );
  }
}

/// Top of the day screen (2:1664): a 350px `Blue tint` block under the
/// status bar with the back chevron, `День 25` and the progress.
class DiaryDayHeader extends StatelessWidget {
  const DiaryDayHeader({
    required this.dayNumber,
    required this.totalDays,
    required this.progress,
    required this.onBack,
    super.key,
  });

  /// Height below the status bar.
  static const double height = 350 - 49;

  final int dayNumber;
  final int? totalDays;
  final double progress;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final totalDays = this.totalDays;

    return Container(
      color: AppColors.blueTint,
      // At least the mockup height; larger text makes it grow.
      constraints: BoxConstraints(minHeight: top + height),
      padding: EdgeInsets.only(top: top + AppSpacing.xl, bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // TODO(figma): 2:1644 also has a share icon; a diary answer is
          // private, so there is nothing to share.
          MeditationTopBar(onBack: onBack),
          const SizedBox(height: AppSpacing.lg),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppGrid.margin),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    DiaryText.day(dayNumber),
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                ),
                if (totalDays != null) ...[
                  const SizedBox(height: AppSpacing.lg),
                  DiaryProgressTrack(totalDays: totalDays, value: progress),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A paragraph of a day's task (612:6214 `Day`): the text exactly as the
/// backend sends it — line breaks, lines of dots and `QR-CODE` placeholders
/// included — on the screen's background. The screen scrolls, not the text.
class DiaryTaskText extends StatelessWidget {
  const DiaryTaskText({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return SelectableText(
      text,
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: AppColors.softBlack),
    );
  }
}

/// An answer field of a day (612:6483, 612:6484): a `Light blue tint`
/// [AppTextField] with no label, [minLines] high when empty, growing with
/// the text up to [maxLines] (the 424px box of 612:6483), then scrolling
/// inside with the scrollbar of the mockup.
///
/// [readOnly] shows a saved answer: selectable, never editable.
class DiaryAnswerField extends StatefulWidget {
  const DiaryAnswerField({
    required this.controller,
    super.key,
    this.readOnly = false,
    this.enabled = true,
  });

  /// Lines of an empty field (the 66px box of 612:6484).
  static const int minLines = 3;

  /// Lines before the field scrolls: 424px of 612:6483 at `bodySmall`
  /// (12px × 1.15) with the 16px padding.
  static const int maxLines = 28;

  /// The scrollbar of 612:6467: 8px wide, 16px in from the edges.
  static const double scrollbarThickness = AppSpacing.sm;

  final TextEditingController controller;
  final bool readOnly;
  final bool enabled;

  @override
  State<DiaryAnswerField> createState() => _DiaryAnswerFieldState();
}

class _DiaryAnswerFieldState extends State<DiaryAnswerField> {
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // TODO(figma): 612:6467 also outlines the scrollbar's track; only the
    // thumb is drawn here.
    return RawScrollbar(
      controller: _scroll,
      thumbVisibility: true,
      thumbColor: AppColors.basicBlack,
      thickness: DiaryAnswerField.scrollbarThickness,
      radius: const Radius.circular(DiaryAnswerField.scrollbarThickness / 2),
      crossAxisMargin: AppSpacing.md,
      mainAxisMargin: AppSpacing.md,
      child: AppTextField(
        controller: widget.controller,
        scrollController: _scroll,
        readOnly: widget.readOnly,
        enabled: widget.enabled,
        hintText: widget.readOnly ? null : DiaryText.answerHint,
        fillColor: AppColors.lightBlueTint,
        keyboardType: TextInputType.multiline,
        textInputAction: TextInputAction.newline,
        minLines: DiaryAnswerField.minLines,
        maxLines: DiaryAnswerField.maxLines,
        // The text stops short of the scrollbar.
        contentPadding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md * 2 + DiaryAnswerField.scrollbarThickness,
          AppSpacing.md,
        ),
      ),
    );
  }
}
