part of 'goals_screen.dart';

class LeagueScreen extends StatelessWidget {
  const LeagueScreen({required this.state, this.now, super.key});
  final LearningState state;
  final DateTime Function()? now;

  @override
  Widget build(BuildContext context) => _TimedTab(
    state: state,
    now: now,
    builder: (context, activity) {
      final league = activity.league;
      final rows = league.standings(activity.weekXp);
      final text = Theme.of(context).textTheme;
      return SingleChildScrollView(
        key: const PageStorageKey('league'),
        child: RepaintBoundary(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          '${league.name} League',
                          style: text.headlineMedium,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'View XP history',
                      icon: const Icon(Icons.bar_chart_rounded, size: 26),
                      color: InkColors.muted(context),
                      onPressed: () => _showWeek(context, activity),
                    ),
                    IconButton(
                      tooltip: 'How leagues work',
                      icon: const Icon(Icons.help_outline_rounded, size: 26),
                      color: InkColors.muted(context),
                      onPressed: () => _rules(context, activity),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _Countdown(activity.nextMonday.difference(activity.now)),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Offline rivals',
                        textAlign: TextAlign.end,
                        style: text.titleSmall!.copyWith(
                          color: InkColors.muted(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                child: Row(
                  children: [
                    for (final tier in League.values)
                      Expanded(
                        flex: tier == league ? 3 : 2,
                        child: Semantics(
                          button: true,
                          selected: tier == league,
                          label: '${tier.name} League, ${tier.minimum} XP',
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => _previewTier(context, activity, tier),
                            child: Center(
                              child: _Shield(
                                tier,
                                size: tier == league ? 78 : 50,
                                locked: tier.index > league.index,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text(
                  league.next == null
                      ? '${league.target} XP for a podium spot'
                      : 'Top 3 advance with ${league.target}+ XP',
                  textAlign: TextAlign.center,
                  style: text.titleMedium,
                ),
              ),
              const Divider(),
              for (final (index, row) in rows.indexed) ...[
                if (index == 3) _Zone(atTop: league.next == null),
                _RankingRow(
                  row: row,
                  rank: index + 1,
                  name:
                      row.rival?.name ??
                      (state.name == 'Learner' ? 'You' : '${state.name} · You'),
                  activity: activity,
                ),
              ],
              const SizedBox(height: 16),
            ],
          ),
        ),
      );
    },
  );

  void _rules(BuildContext context, Activity activity) => _details(
    context,
    art: _Shield(activity.league, size: 88),
    title: 'How leagues work',
    body: const Column(
      children: [
        Text(
          'Your rivals are six fictional animals with fixed XP scores. You win ties.',
        ),
        SizedBox(height: 12),
        Text(
          'Earn XP in any course from Monday through Sunday. Each Monday your score resets, and last week’s XP sets your new league.',
        ),
        SizedBox(height: 12),
        Text(
          'Finish in the top 3 to move up. You can skip leagues or drop back. Emerald is the highest league.',
        ),
      ],
    ),
  );

  void _previewTier(BuildContext context, Activity activity, League tier) {
    final remaining = tier.minimum - activity.weekXp;
    final next = tier.next;
    unawaited(
      _details(
        context,
        art: _Shield(tier, size: 100),
        title: '${tier.name} League',
        body: Column(
          children: [
            if (tier == activity.league)
              Text(
                'You earned ${activity.lastWeekXp} XP last week. This is your current league.',
              )
            else if (remaining > 0)
              Text(
                'Earn ${tier.minimum} XP this week to reach ${tier.name} on Monday. You need $remaining more XP.',
              )
            else
              Text(
                'Your ${activity.weekXp} XP is enough for the ${activity.projectedLeague.name} League next Monday.',
              ),
            const SizedBox(height: 12),
            Text(
              next == null
                  ? 'Reach ${tier.target} XP in Emerald to finish on the podium.'
                  : 'In ${tier.name}, ${tier.target} XP puts you in the top 3 and earns at least ${next.name} next week.',
            ),
          ],
        ),
      ),
    );
  }
}

class _Zone extends StatelessWidget {
  const _Zone({required this.atTop});
  final bool atTop;

  @override
  Widget build(BuildContext context) {
    final accent = _success(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Divider(),
          ColoredBox(
            color: InkColors.surface(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.keyboard_double_arrow_up_rounded,
                    size: 22,
                    color: accent,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      atTop ? 'PODIUM ZONE' : 'PROMOTION ZONE',
                      textAlign: TextAlign.center,
                      style: Theme.of(
                        context,
                      ).textTheme.labelMedium!.copyWith(color: accent),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.keyboard_double_arrow_up_rounded,
                    size: 22,
                    color: accent,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RankingRow extends StatelessWidget {
  const _RankingRow({
    required this.row,
    required this.rank,
    required this.name,
    required this.activity,
  });

  final Standing row;
  final String name;
  final int rank;
  final Activity activity;

  void _open(BuildContext context) {
    if (row.isPlayer) {
      _showWeek(context, activity);
      return;
    }
    final difference = row.xp - activity.weekXp;
    unawaited(
      _details(
        context,
        art: _Avatar(row.rival, size: 90),
        title: name,
        body: Column(
          children: [
            Text(
              'Offline rival',
              style: Theme.of(
                context,
              ).textTheme.titleSmall!.copyWith(color: InkColors.muted(context)),
            ),
            const SizedBox(height: 12),
            Text('$name has a fixed score of ${row.xp} XP in this league.'),
            const SizedBox(height: 8),
            Text(
              difference > 0
                  ? 'Earn $difference more XP to pass $name.'
                  : difference == 0
                  ? 'You’re tied, so you take the higher spot.'
                  : 'You’re ${-difference} XP ahead of $name!',
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final fg = row.isPlayer ? _success(context) : InkColors.text(context);
    final large = MediaQuery.textScalerOf(context).scale(16) > 22;
    final score = Text(
      '${row.xp} XP',
      style: text.titleMedium!.copyWith(
        color: row.isPlayer ? fg : InkColors.muted(context),
      ),
    );
    return Material(
      color: row.isPlayer
          ? _dark(context)
                ? const Color(0xFF233D22)
                : const Color(0xFFDEFFC3)
          : InkColors.surface(context),
      child: Semantics(
        button: true,
        label:
            'Rank $rank. $name. ${row.xp} XP. ${row.isPlayer ? 'Your week' : 'Offline rival'}.',
        onTap: () => _open(context),
        excludeSemantics: true,
        child: InkWell(
          key: ValueKey('standings-${row.rival?.name ?? 'you'}'),
          onTap: () => _open(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
            child: Row(
              children: [
                _Rank(rank),
                const SizedBox(width: 10),
                _Avatar(row.rival, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: text.titleMedium!.copyWith(color: fg)),
                      if (large) score,
                    ],
                  ),
                ),
                if (!large) ...[const SizedBox(width: 8), score],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
