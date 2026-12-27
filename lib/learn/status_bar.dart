part of 'learn_screen.dart';

enum _Metric { streak, gems, energy }

class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.state, required this.onContinue});

  final LearningState state;
  final VoidCallback onContinue;

  Future<void> _show(BuildContext context, _Metric metric) async {
    final go = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: InkColors.surface(context),
      builder: (context) => ListenableBuilder(
        listenable: state,
        builder: (context, _) => _ProgressPanel(metric: metric, state: state),
      ),
    );
    if (go == true && context.mounted) onContinue();
  }

  @override
  Widget build(BuildContext context) {
    final count = state.completed.length;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 50,
      child: Row(
        children: [
          _Counter(
            id: 'course',
            flex: 86,
            label:
                'Course overview, ${state.course.name}, $count ${count == 1 ? 'lesson' : 'lessons'} completed',
            icon: CourseFlag(state.course.code, size: 28),
            count: count,
            color: InkColors.text(context),
            onTap: () => showCourseOverview(context, state),
          ),
          _Counter(
            id: 'streak',
            flex: 88,
            label: state.streakRepair == null
                ? '${state.streak} day streak'
                : '${state.streak} day streak, free repair available',
            icon: const SendaIcon(Glyph.flame, size: 26),
            count: state.streak,
            color: dark ? const Color(0xffffb348) : const Color(0xffe87900),
            onTap: () => _show(context, _Metric.streak),
          ),
          _Counter(
            id: 'gems',
            flex: 102,
            label: '${state.gems} gems',
            icon: const SendaIcon(Glyph.gem, size: 23),
            count: state.gems,
            color: dark ? const Color(0xff49c0fa) : const Color(0xff159ddf),
            onTap: () => _show(context, _Metric.gems),
          ),
          _Counter(
            id: 'energy',
            flex: 84,
            label: 'Unlimited energy',
            icon: const CustomPaint(
              size: Size(60, 24),
              painter: _EnergyBadge(),
            ),
            onTap: () => _show(context, _Metric.energy),
          ),
        ],
      ),
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter({
    required this.id,
    required this.flex,
    required this.label,
    required this.icon,
    required this.onTap,
    this.color,
    this.count,
  });

  final String id;
  final int flex;
  final String label;
  final Widget icon;
  final Color? color;
  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Semantics(
        label: label,
        button: true,
        child: InkWell(
          key: ValueKey('learn-$id'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Center(
            child: ExcludeSemantics(
              child: Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  id == 'course' ? 14 : 4,
                  6,
                  id == 'energy' ? 18 : 4,
                  0,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      icon,
                      if (count != null) ...[
                        const SizedBox(width: 6),
                        Text(
                          '$count',
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: MediaQuery.highContrastOf(context)
                                    ? InkColors.text(context)
                                    : color,
                              ),
                        ),
                      ],
                    ],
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

class _EnergyBadge extends CustomPainter {
  const _EnergyBadge();

  @override
  void paint(Canvas canvas, Size size) {
    final badge = Path()
      ..moveTo(12, 1)
      ..lineTo(54, 1)
      ..quadraticBezierTo(61, 1, 58, 8)
      ..lineTo(53, 19)
      ..quadraticBezierTo(51, 23, 47, 23)
      ..lineTo(6, 23)
      ..quadraticBezierTo(-1, 23, 2, 16)
      ..lineTo(7, 5)
      ..quadraticBezierTo(9, 1, 12, 1)
      ..close();
    const gradient = LinearGradient(
      begin: Alignment.bottomLeft,
      end: Alignment.topRight,
      colors: [
        Color(0xff18e6b0),
        Color(0xff168cf9),
        Color(0xff6849fa),
        Color(0xffd155ff),
      ],
      stops: [0, .38, .70, 1],
    );
    canvas.drawPath(
      badge,
      Paint()..shader = gradient.createShader(Offset.zero & size),
    );
    final loop = Path()
      ..moveTo(30, 12)
      ..cubicTo(33, 8, 36, 6.5, 39, 6.5)
      ..cubicTo(46, 6.5, 44, 17.5, 37, 17.5)
      ..cubicTo(31, 17.5, 29, 6.5, 23, 6.5)
      ..cubicTo(16, 6.5, 14, 17.5, 21, 17.5)
      ..cubicTo(24, 17.5, 27, 16, 30, 12);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.3;
    canvas.drawPath(
      loop.shift(const Offset(0, 1.4)),
      stroke..color = const Color(0x66411aad),
    );
    canvas.drawPath(loop, stroke..color = Colors.white);
    final spark = Path()
      ..moveTo(14, 5)
      ..lineTo(9, 10)
      ..lineTo(11.8, 10)
      ..lineTo(10, 14)
      ..lineTo(15, 8)
      ..lineTo(12.5, 8)
      ..close();
    canvas.drawPath(spark, Paint()..color = const Color(0xffaffff2));
    canvas.drawPath(
      spark.shift(const Offset(35, 5)),
      Paint()..color = const Color(0xffeed3ff),
    );
  }

  @override
  bool shouldRepaint(_EnergyBadge oldDelegate) => false;
}

class _ProgressPanel extends StatelessWidget {
  const _ProgressPanel({required this.metric, required this.state});

  final _Metric metric;
  final LearningState state;

  Future<void> _confirmRepair(BuildContext context, StreakRepair offer) async {
    final date = MaterialLocalizations.of(
      context,
    ).formatMediumDate(offer.missedDay);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        title: const Text('Use free repair?'),
        content: Text(
          'Restore your ${offer.restoredStreak}-day streak by covering $date. '
          'This uses your free repair for the month. It won’t add XP or a study day.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Use repair'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    if (!await state.repairStreak(offer)) await state.refreshDay();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (icon, title) = switch (metric) {
      _Metric.streak => (Glyph.flame, '${state.streak} day streak'),
      _Metric.gems => (Glyph.gem, '${state.gems} gems'),
      _Metric.energy => (Glyph.infinity, 'Unlimited energy'),
    };
    final missing = LearningState.freezeCost - state.gems;
    final full = state.streakFreezes >= LearningState.maxFreezes;
    final goal = state.todayXp >= state.goal;
    final repair = metric == _Metric.streak ? state.streakRepair : null;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SendaIcon(icon, size: 44),
                const SizedBox(width: 12),
                Expanded(child: Text(title, style: text.headlineMedium)),
                IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (metric == _Metric.streak) ...[
              if (repair != null) ...[
                Text(
                  'Use your free monthly repair to restore your ${repair.restoredStreak}-day streak.',
                  style: text.bodyLarge,
                ),
                const SizedBox(height: 12),
                ActionButton(
                  label: 'Repair streak',
                  outlined: true,
                  onPressed: () => _confirmRepair(context, repair),
                ),
              ] else ...[
                Text(
                  state.streak == 0
                      ? 'Practice today to start a streak.'
                      : state.studiedToday
                      ? 'You practiced today! Come back tomorrow to keep your streak going.'
                      : 'Practice today to keep your streak going.',
                  style: text.bodyLarge,
                ),
                const SizedBox(height: 16),
                Text('Free streak repair', style: text.titleMedium),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    state.streakRepairUsedThisMonth
                        ? 'You’ve used this month’s free repair.'
                        : 'Once a month, you can restore a streak that broke yesterday.',
                    style: text.bodyMedium,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                'Streak freezes · ${state.streakFreezes} of ${LearningState.maxFreezes}',
                style: text.titleMedium,
              ),
              Text(
                'A freeze automatically protects your streak if you miss a day.',
                style: text.bodyMedium,
              ),
            ] else if (metric == _Metric.gems) ...[
              Text(
                'Open a chest after each unit for ${LearningState.chestReward} gems. Daily goals and quests earn gems, too.',
                style: text.bodyLarge,
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  const SendaIcon(Glyph.snow, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Streak freeze', style: text.headlineSmall),
                        Text(
                          '${state.streakFreezes} of ${LearningState.maxFreezes} equipped',
                          style: text.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                full
                    ? 'You’re fully equipped.'
                    : 'Protect your streak for one missed day.',
                style: text.bodyMedium,
              ),
              const SizedBox(height: 12),
              ActionButton(
                label: full
                    ? 'Fully equipped'
                    : 'Buy for ${LearningState.freezeCost}',
                leading: full ? null : const SendaIcon(Glyph.gem, size: 22),
                color: InkColors.blue,
                onPressed: full || missing > 0 ? null : state.buyFreeze,
              ),
              if (!full && missing > 0) ...[
                const SizedBox(height: 8),
                Text(
                  '$missing more gems needed',
                  style: text.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ] else ...[
              Text(
                'Practice as much as you like. Mistakes never cost energy, and there’s no refill timer.',
                style: text.bodyLarge,
              ),
              const SizedBox(height: 16),
              Text('Today’s lessons', style: text.headlineSmall),
              Text(
                '${state.lessonsToday} completed · ${state.perfectToday} perfect',
                style: text.bodyLarge,
              ),
            ],
            const SizedBox(height: 20),
            Divider(color: InkColors.line(context), height: 2, thickness: 2),
            const SizedBox(height: 16),
            Text(
              'Daily goal · ${state.todayXp} / ${state.goal} XP',
              style: text.titleMedium,
            ),
            const SizedBox(height: 10),
            LessonProgress(progress: state.goalProgress),
            const SizedBox(height: 16),
            if (goal && !state.goalClaimed)
              ActionButton(
                label: 'Claim ${LearningState.goalReward} gems',
                leading: const SendaIcon(Glyph.gem, size: 24),
                onPressed: state.claimGoal,
              )
            else ...[
              if (state.goalClaimed) ...[
                Text(
                  'Daily reward collected!',
                  style: text.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
              ],
              ActionButton(
                label: 'Continue learning',
                onPressed: () => Navigator.pop(context, true),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
