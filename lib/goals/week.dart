part of 'goals_screen.dart';

String _weekTarget(Activity activity) {
  final next = activity.projectedLeague.next;
  if (next == null) {
    if (activity.league != League.emerald) {
      return 'Emerald unlocked for Monday!';
    }
    return activity.weekXp >= League.emerald.target
        ? 'Emerald podium reached!'
        : '${League.emerald.target - activity.weekXp} XP to the podium';
  }
  return '${next.minimum - activity.weekXp} XP to ${next.name}';
}

void _showWeek(BuildContext context, Activity activity) {
  final text = Theme.of(context).textTheme;
  unawaited(
    _details(
      context,
      title: 'Your week',
      body: Column(
        children: [
          Text('${activity.weekXp} XP this week', style: text.titleLarge),
          Text('${activity.lastWeekXp} XP last week', style: text.bodySmall),
          const SizedBox(height: 18),
          _DayStrip(activity),
          const SizedBox(height: 14),
          Text(_weekTarget(activity), style: text.titleMedium),
          const SizedBox(height: 6),
          Text(
            'If the week ended now, you’d start Monday in the ${activity.projectedLeague.name} League.',
          ),
          const SizedBox(height: 12),
          for (final tier in League.values.skip(1))
            Row(
              children: [
                _Shield(tier, size: 38),
                const SizedBox(width: 10),
                Expanded(child: Text(tier.name, textAlign: TextAlign.start)),
                Text('${tier.minimum} XP', style: text.titleSmall),
                const SizedBox(width: 6),
                Icon(
                  activity.weekXp >= tier.minimum
                      ? Icons.check_circle_rounded
                      : Icons.lock_rounded,
                  color: activity.weekXp >= tier.minimum
                      ? _success(context)
                      : InkColors.muted(context),
                  semanticLabel: activity.weekXp >= tier.minimum
                      ? 'Reached'
                      : 'Locked',
                  size: 18,
                ),
              ],
            ),
        ],
      ),
    ),
  );
}

class _DayStrip extends StatelessWidget {
  const _DayStrip(this.activity);
  final Activity activity;
  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final peak = activity.dailyXp.whereType<int>().fold(1, math.max);
    final letters = MediaQuery.textScalerOf(context).scale(12) > 16 ? 1 : 3;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (index, xp) in activity.dailyXp.indexed)
          Expanded(
            child: Semantics(
              label: xp == null
                  ? '${_weekdays[index]}, upcoming'
                  : '${_weekdays[index]}, $xp XP',
              excludeSemantics: true,
              child: Column(
                children: [
                  FittedBox(
                    child: Text(xp?.toString() ?? '–', style: text.labelSmall),
                  ),
                  const SizedBox(height: 5),
                  AnimatedContainer(
                    duration: _motion(context, 240),
                    width: 20,
                    height: 6 + 42 * (xp ?? 0) / peak,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      color: (xp ?? 0) > 0
                          ? InkColors.green
                          : InkColors.line(context),
                    ),
                  ),
                  const SizedBox(height: 5),
                  FittedBox(
                    child: Text(
                      _weekdays[index].substring(0, letters),
                      style: text.labelSmall!.copyWith(
                        color: index + 1 == activity.now.weekday
                            ? _success(context)
                            : InkColors.muted(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
