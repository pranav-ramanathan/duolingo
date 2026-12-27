part of 'lesson_screen.dart';

class _Summary extends StatelessWidget {
  const _Summary({
    required this.mode,
    required this.earned,
    required this.seconds,
    required this.accuracy,
    required this.streak,
    required this.saveFailed,
  });

  final LessonMode mode;
  final int earned;
  final int seconds;
  final int accuracy;
  final int streak;
  final bool saveFailed;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final title = switch (mode) {
      LessonMode.legendary => 'Legendary!',
      LessonMode.normal when accuracy == 100 => 'Perfect lesson!',
      LessonMode.normal => 'Lesson complete!',
      _ => 'Practice complete!',
    };
    final stats = [
      _Stat('Total XP', '$earned', Glyph.bolt, InkColors.yellow),
      _Stat('Time', _duration(seconds), Glyph.timer, InkColors.blue),
      _Stat('Accuracy', '$accuracy%', Glyph.target, InkColors.green),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        const SendaFox(size: 190, pose: FoxPose.cheer),
                        const Positioned(
                          left: 4,
                          top: 20,
                          child: SendaIcon(Glyph.star, size: 32),
                        ),
                        const Positioned(
                          right: 2,
                          bottom: 64,
                          child: SendaIcon(Glyph.star, size: 24),
                        ),
                        if (mode == LessonMode.legendary)
                          const Positioned(
                            right: 8,
                            top: 0,
                            child: SendaIcon(Glyph.crown, size: 56),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Semantics(
                      header: true,
                      liveRegion: true,
                      child: Text(
                        title,
                        style: text.displaySmall,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 28),
                    if (MediaQuery.textScalerOf(context).scale(16) > 21)
                      Column(
                        children: [
                          for (final stat in stats)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: stat,
                            ),
                        ],
                      )
                    else
                      Row(
                        spacing: 8,
                        children: [
                          for (final stat in stats) Expanded(child: stat),
                        ],
                      ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SendaIcon(Glyph.flame, size: 32),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '$streak-day streak',
                            style: text.titleLarge,
                          ),
                        ),
                      ],
                    ),
                    if (saveFailed) ...[
                      const SizedBox(height: 16),
                      const Text(
                        'Progress is in memory. Saving to this device failed.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          ActionButton(
            label: 'Continue',
            color: InkColors.blue,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.glyph, this.color);

  final String label;
  final String value;
  final Glyph glyph;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Text(
              label.toUpperCase(),
              textAlign: TextAlign.center,
              style: text.labelSmall?.copyWith(color: const Color(0xFF152B35)),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: InkColors.surface(context),
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SendaIcon(glyph, size: 24),
                const SizedBox(width: 4),
                Flexible(child: Text(value, style: text.titleMedium)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ExitSheet extends StatelessWidget {
  const _ExitSheet();

  @override
  Widget build(BuildContext context) => SafeArea(
    minimum: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const SendaFox(size: 116, pose: FoxPose.rest),
          const SizedBox(height: 8),
          Text(
            'Leave this lesson?',
            style: Theme.of(context).textTheme.headlineMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          const Text(
            'You’ll lose your progress in this round.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ActionButton(
            label: 'Keep learning',
            onPressed: () => Navigator.pop(context, false),
          ),
          const SizedBox(height: 12),
          ActionButton(
            label: 'End lesson',
            color: InkColors.red,
            outlined: true,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    ),
  );
}

class _TimeUp extends StatelessWidget {
  const _TimeUp({
    required this.solved,
    required this.total,
    required this.onRepeat,
    required this.onResume,
    required this.onExit,
  });

  final int solved;
  final int total;
  final VoidCallback onRepeat;
  final VoidCallback onResume;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const SendaIcon(Glyph.timer, size: 92),
          const SizedBox(height: 20),
          Text('Time’s up!', style: Theme.of(context).textTheme.headlineLarge),
          const SizedBox(height: 8),
          Text(
            'You finished $solved of $total. Try another minute or finish at your own pace.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          ActionButton(label: 'Try again', onPressed: onRepeat),
          const SizedBox(height: 12),
          ActionButton(
            label: 'Finish untimed',
            onPressed: onResume,
            outlined: true,
          ),
          TextButton(
            onPressed: onExit,
            child: Text(
              'END LESSON',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ],
      ),
    ),
  );
}

class _EmptyRound extends StatelessWidget {
  const _EmptyRound();

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const SendaFox(size: 128, pose: FoxPose.cheer),
          const SizedBox(height: 12),
          Text(
            'Nothing to review yet',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 24),
          ActionButton(
            label: 'Continue',
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    ),
  );
}
