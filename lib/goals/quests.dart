part of 'goals_screen.dart';

class QuestsScreen extends StatelessWidget {
  const QuestsScreen({required this.state, this.now, super.key});

  final LearningState state;
  final DateTime Function()? now;

  @override
  Widget build(BuildContext context) => _TimedTab(
    state: state,
    now: now,
    builder: (context, activity) {
      final quests = state.quests;
      final goal = DailyQuest(
        id: 'goal',
        title: 'Daily goal',
        progress: state.todayXp,
        target: state.goal,
        reward: LearningState.goalReward,
        claimed: state.goalClaimed,
      );
      final text = Theme.of(context).textTheme;
      return SingleChildScrollView(
        key: const PageStorageKey('quests'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RepaintBoundary(child: _MonthHeader(activity)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      Text('Daily Quests', style: text.headlineSmall),
                      _Countdown(activity.tomorrow.difference(activity.now)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _QuestGroup(
                    child: Column(
                      children: [
                        for (final (index, quest) in quests.indexed) ...[
                          if (index > 0) const Divider(),
                          _Reward(quest, state),
                        ],
                      ],
                    ),
                  ),
                  if (quests.every((quest) => quest.claimed))
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        'All daily chests opened!',
                        style: text.titleMedium!.copyWith(
                          color: _success(context),
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  const SizedBox(height: 16),
                  _QuestGroup(child: _Reward(goal, state)),
                  const SizedBox(height: 20),
                  Text('This week', style: text.headlineSmall),
                  const SizedBox(height: 12),
                  _QuestGroup(
                    child: Semantics(
                      button: true,
                      hint: 'View your weekly XP and league milestones',
                      child: InkWell(
                        key: const ValueKey('weekly-progress'),
                        onTap: () => _showWeek(context, activity),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _weekTarget(activity),
                                      style: text.titleMedium,
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right_rounded),
                                ],
                              ),
                              const SizedBox(height: 12),
                              _DayStrip(activity),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader(this.activity);
  final Activity activity;

  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  static const _badgesInOrder = [
    Glyph.medal,
    Glyph.star,
    Glyph.shield,
    Glyph.trophy,
    Glyph.crown,
  ];

  String get _month => _months[activity.now.month - 1];

  void _badges(BuildContext context) {
    final text = Theme.of(context).textTheme;
    unawaited(
      _details(
        context,
        title: '$_month badges',
        body: Column(
          children: [
            const Text(
              'Earn XP on different days to unlock a badge at each milestone. A streak freeze protects your streak. Only days with XP count here.',
            ),
            const SizedBox(height: 12),
            for (final (index, days) in Activity.monthTargets.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    SendaIcon(
                      _badgesInOrder[index],
                      size: 42,
                      muted: days > activity.monthDays,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '$days days',
                        textAlign: TextAlign.start,
                        style: text.titleMedium,
                      ),
                    ),
                    if (activity.monthDays >= days)
                      Icon(
                        Icons.check_circle_rounded,
                        color: _success(context),
                        semanticLabel: 'Earned',
                      )
                    else
                      Text(
                        '${activity.monthDays} / $days',
                        style: text.titleSmall!.copyWith(
                          color: InkColors.muted(context),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final complete = activity.monthDays >= Activity.monthTargets.last;
    final count = activity.monthTarget;
    final title = complete ? 'All badges earned!' : 'Earn XP on $count days';
    final compact = MediaQuery.textScalerOf(context).scale(24) > 30;
    return ColoredBox(
      color: _dark(context) ? const Color(0xFF512898) : const Color(0xFF7636D5),
      child: CustomPaint(
        painter: const _NightSky(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              '$_month Quest',
                              style: text.headlineMedium!.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          _Countdown(
                            activity.nextMonth.difference(activity.now),
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                  SendaFox(
                    size: compact ? 78 : 100,
                    pose: complete ? FoxPose.cheer : FoxPose.wave,
                  ),
                ],
              ),
              Material(
                color: InkColors.surface(context),
                borderRadius: BorderRadius.circular(18),
                clipBehavior: Clip.antiAlias,
                child: Semantics(
                  button: true,
                  hint: 'View $_month badges',
                  child: InkWell(
                    key: const ValueKey('monthly-progress'),
                    onTap: () => _badges(context),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(title, style: text.titleMedium),
                                const SizedBox(height: 8),
                                _Meter(
                                  activity.monthDays,
                                  count,
                                  color: const Color(0xFFE2A1FF),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          SendaIcon(
                            _badgesInOrder[Activity.monthTargets.indexOf(
                              count,
                            )],
                            size: 44,
                          ),
                          const Icon(Icons.chevron_right_rounded, size: 20),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuestGroup extends StatelessWidget {
  const _QuestGroup({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: InkColors.line(context), width: 2),
    ),
    color: InkColors.surface(context),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

class _Reward extends StatefulWidget {
  const _Reward(this.quest, this.state);
  final DailyQuest quest;
  final LearningState state;

  @override
  State<_Reward> createState() => _RewardState();
}

class _RewardState extends State<_Reward> {
  bool _busy = false;

  DailyQuest get _quest => widget.quest;
  bool get _goal => _quest.id == 'goal';
  bool get _ready => _quest.isComplete && !_quest.claimed;

  Glyph get _glyph => switch (_quest.id) {
    'xp' => Glyph.bolt,
    'lessons' => Glyph.book,
    'perfect' => Glyph.star,
    _ => Glyph.target,
  };

  String get _hint => switch (_quest.id) {
    'lessons' =>
      'Finish lessons on your learning path. Repeating a lesson counts too.',
    'perfect' => 'Answer every exercise correctly in a single path lesson.',
    'goal' =>
      'Earn XP in any course. Change your daily goal in Profile settings.',
    _ => 'Complete a lesson, practice or finish a new conversation to earn XP.',
  };

  Future<void> _open() async {
    if (_busy) return;
    final quest = _quest;
    final state = widget.state;
    if (!_ready) {
      return _details(
        context,
        title: quest.title,
        art: SendaIcon(quest.claimed ? Glyph.chestOpen : _glyph, size: 84),
        body: Column(
          children: [
            Text(quest.claimed ? 'Already claimed' : _hint),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              children: [
                const SendaIcon(Glyph.gem, size: 26),
                Text(
                  '${quest.reward} gems',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ],
            ),
          ],
        ),
      );
    }
    _busy = true;
    try {
      final paid = await (_goal
          ? state.claimGoal()
          : state.claimQuest(quest.id));
      if (!mounted || !paid) return;
      await _details(
        context,
        title: '+${quest.reward} gems',
        art: TweenAnimationBuilder<double>(
          duration: _motion(context, 440),
          tween: Tween(begin: .65, end: 1),
          curve: Curves.easeOutBack,
          builder: (_, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: const SendaIcon(Glyph.chestOpen, size: 112),
        ),
        body: Column(
          children: [
            Text(_goal ? 'Daily goal reached!' : 'Quest complete!'),
            const SizedBox(height: 8),
            Text('You now have ${state.gems} gems.'),
          ],
        ),
        button: 'Continue',
      );
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final quest = _quest;
    final text = Theme.of(context).textTheme;
    final action = quest.claimed
        ? 'Already claimed'
        : _ready
        ? 'Claim'
        : 'Reward details';
    final large = MediaQuery.textScalerOf(context).scale(16) > 22;
    final reward = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SendaIcon(
          quest.claimed
              ? Glyph.chestOpen
              : _goal
              ? Glyph.gem
              : Glyph.chest,
          size: _goal ? 34 : 42,
        ),
        if (_ready)
          Container(
            padding: const EdgeInsets.fromLTRB(8, 2, 8, 3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: InkColors.green,
              boxShadow: const [
                BoxShadow(color: Color(0xFF46A302), offset: Offset(0, 3)),
              ],
            ),
            child: Text(
              'CLAIM',
              style: text.labelSmall!.copyWith(color: const Color(0xFF153F00)),
            ),
          )
        else if (quest.claimed)
          Icon(Icons.check_circle_rounded, size: 20, color: _success(context))
        else
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!_goal) const SendaIcon(Glyph.gem, size: 16),
              Text(
                '+${quest.reward}',
                style: text.labelSmall!.copyWith(
                  color: InkColors.muted(context),
                ),
              ),
            ],
          ),
      ],
    );

    return Semantics(
      label:
          '${quest.title}. ${quest.progress} of ${quest.target}. $action, ${quest.reward} gems.',
      button: true,
      onTap: _open,
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('reward-${quest.id}'),
        onTap: _open,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              if (!large) ...[
                SendaIcon(_glyph, size: 42),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(quest.title, style: text.titleMedium),
                    const SizedBox(height: 8),
                    _Meter(
                      quest.progress,
                      quest.target,
                      unit: _goal ? ' XP' : '',
                      color: quest.claimed
                          ? const Color(0xFF8DE449)
                          : _goal
                          ? InkColors.blue
                          : InkColors.yellow,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 56),
                child: AnimatedSwitcher(
                  duration: _motion(context, 180),
                  child: KeyedSubtree(key: ValueKey(action), child: reward),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
