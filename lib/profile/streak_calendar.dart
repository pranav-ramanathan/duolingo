import 'package:flutter/material.dart';
import 'package:senda/art/icons.dart';
import 'package:senda/core/model.dart';
import 'package:senda/ui/kit.dart';
import 'package:senda/ui/src/foundation.dart' show accentLabel, lipFor;

class StreakCalendar extends StatefulWidget {
  const StreakCalendar({super.key, required this.state});

  final LearningState state;

  @override
  State<StreakCalendar> createState() => _StreakCalendarState();
}

class _StreakCalendarState extends State<StreakCalendar> {
  // A null selection follows today when the app resumes after midnight.
  DateTime? _selection;

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final selected = _selection?.isAfter(today) == true
        ? today
        : _selection ?? today;
    final year = selected.year;
    final month = selected.month;
    final strings = MaterialLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final offset = DateUtils.firstDayOffset(year, month, strings);
    final days = DateUtils.getDaysInMonth(year, month);
    final isCurrentMonth = DateUtils.isSameMonth(today, selected);
    final isToday = DateUtils.isSameDay(today, selected);
    final activity = [
      for (var day = 1; day <= days; day++)
        widget.state.xpOn(DateTime(year, month, day)),
    ];
    final active = activity.where((xp) => xp > 0).length;
    final total = strings.formatDecimal(activity.reduce((sum, xp) => sum + xp));
    final summary = switch (active) {
      0 when isCurrentMonth => 'Earn XP to light up a day.',
      0 => 'No XP recorded',
      1 => '1 active day · $total XP',
      _ => '$active active days · $total XP',
    };

    void select(DateTime day) {
      setState(() => _selection = DateUtils.isSameDay(today, day) ? null : day);
    }

    final calendar = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                header: true,
                child: Text('Streak calendar', style: text.headlineSmall),
              ),
              if (!isToday)
                TextButton(
                  onPressed: () => select(today),
                  child: const Text('TODAY'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            IconButton(
              tooltip: 'Previous month',
              onPressed: year == 1 && month == 1
                  ? null
                  : () => select(DateTime(year, month, 0)),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    strings.formatMonthYear(selected),
                    textAlign: TextAlign.center,
                    style: text.titleMedium,
                  ),
                  Text(
                    summary,
                    textAlign: TextAlign.center,
                    style: text.titleSmall?.copyWith(
                      color: InkColors.muted(context),
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Next month',
              onPressed: isCurrentMonth
                  ? null
                  : () {
                      final next = DateTime(year, month + 2, 0);
                      select(next.isAfter(today) ? today : next);
                    },
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ExcludeSemantics(
          child: Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Text(
                    strings.narrowWeekdays[(strings.firstDayOfWeekIndex + i) %
                        7],
                    style: text.labelMedium?.copyWith(
                      color: InkColors.muted(context),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        for (var week = 1 - offset; week <= days; week += 7)
          Row(
            children: [
              for (var day = week; day < week + 7; day++)
                Expanded(
                  child: day < 1 || day > days
                      ? const SizedBox.shrink()
                      : _Day(
                          date: DateTime(year, month, day),
                          xp: activity[day - 1],
                          selected: day == selected.day,
                          onSelect: isCurrentMonth && day > today.day
                              ? null
                              : select,
                        ),
                ),
            ],
          ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Semantics(
            liveRegion: true,
            child: Row(
              children: [
                const SendaIcon(Glyph.flame, size: 28),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isToday ? 'Today' : strings.formatMediumDate(selected),
                    style: text.titleMedium,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${strings.formatDecimal(activity[selected.day - 1])} XP',
                    style: text.titleMedium,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 24),
      child: Stack(
        children: [
          Positioned.fill(
            left: 16,
            right: 16,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: InkColors.line(context), width: 2),
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          // Keep 48 dp-wide targets on the seven-column grid at 360 dp.
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: calendar,
          ),
        ],
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.date,
    required this.xp,
    required this.selected,
    required this.onSelect,
  });

  final DateTime date;
  final int xp;
  final bool selected;
  final ValueChanged<DateTime>? onSelect;

  @override
  Widget build(BuildContext context) {
    final strings = MaterialLocalizations.of(context);
    final active = xp > 0;
    final available = onSelect != null;
    return Semantics(
      button: available,
      selected: selected,
      label: strings.formatFullDate(date),
      value: available ? '${strings.formatDecimal(xp)} XP' : null,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: available ? () => onSelect!(date) : null,
        child: ExcludeSemantics(
          child: Center(
            child: Container(
              width: 36,
              height: 36,
              margin: const EdgeInsets.symmetric(vertical: 6),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active ? InkColors.orange : null,
                border: selected
                    ? Border.all(
                        color: active && !MediaQuery.highContrastOf(context)
                            ? lipFor(InkColors.orange)
                            : InkColors.text(context),
                        width: 2,
                      )
                    : null,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  strings.formatDecimal(date.day),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: active
                        ? accentLabel(context, InkColors.orange)
                        : available
                        ? InkColors.text(context)
                        : InkColors.muted(context),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
