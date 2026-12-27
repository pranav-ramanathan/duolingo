part of 'placement_screen.dart';

class _Heading extends StatelessWidget {
  const _Heading(this.text, {this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      liveRegion: true,
      child: Text(
        text,
        style: Theme.of(
          context,
        ).textTheme.headlineMedium?.copyWith(color: color),
        textAlign: TextAlign.center,
      ),
    );
  }
}

class _Unit extends StatelessWidget {
  const _Unit(this.course, this.index);
  final Course course;
  final int index;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: InkColors.line(context), width: 2),
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const SendaIcon(Glyph.target, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _unitLabel(index).toUpperCase(),
                  style: text.labelMedium?.copyWith(
                    color: InkColors.muted(context),
                  ),
                ),
                Text(course.units[index].title, style: text.titleLarge),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro(this.session);
  final PlacementSession session;

  @override
  Widget build(BuildContext context) {
    final target = session.targetUnit;
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 16,
      children: [
        const SendaFox(size: 160, pose: FoxPose.think),
        _Heading(
          target == null
              ? 'Find your starting unit'
              : 'Ready for ${_unitLabel(target)}?',
        ),
        if (target != null) _Unit(session.course, target),
        Text(
          target == null
              ? 'Try up to ${session.total} Spanish phrases. Each answer helps us choose what to ask next.'
              : 'Get ${PlacementSession.checkpointPass} of ${session.total} questions right on earlier units to jump ahead.',
          style: text.bodyLarge,
          textAlign: TextAlign.center,
        ),
        Text(
          target == null
              ? 'This quick reading check suggests where to start. It doesn’t measure fluency.'
              : 'You decide whether to jump after you see your result. This check earns no XP.',
          style: text.bodyMedium?.copyWith(color: InkColors.muted(context)),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _Question extends StatelessWidget {
  const _Question(this.question, this.selected, this.select);

  final PlacementQuestion question;
  final String? selected;
  final ValueChanged<String> select;

  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.textScalerOf(context).scale(16) > 22;
    final spanish = question.chooseSpanish;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(
          spanish ? 'How do you say this in Spanish?' : 'What does this mean?',
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            if (!large) ...[
              const SendaFox(size: 88, pose: FoxPose.speak),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Semantics(
                container: true,
                localeForSubtree: spanish ? null : const Locale('es', 'ES'),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: InkColors.line(context),
                      width: 2,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(question.prompt, style: text.titleLarge),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        for (final option in question.options) ...[
          Semantics(
            container: true,
            localeForSubtree: spanish ? const Locale('es', 'ES') : null,
            child: AnswerOption(
              label: option,
              selected: selected == option,
              onTap: () => select(option),
            ),
          ),
          if (option != question.options.last) const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _PhrasePair extends StatelessWidget {
  const _PhrasePair(this.phrase);
  final Phrase phrase;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          container: true,
          localeForSubtree: const Locale('es', 'ES'),
          child: Text(
            phrase.target,
            style: text.titleLarge,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          phrase.english,
          style: text.bodyLarge,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _Feedback extends StatelessWidget {
  const _Feedback(this.session, this.selection);
  final PlacementSession session;
  final String? selection;

  @override
  Widget build(BuildContext context) {
    final phrase = session.question.phrase;
    final correct = session.answer!;
    final skipped = selection == null;
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final text = theme.textTheme;
    final ink = skipped
        ? InkColors.text(context)
        : correct
        ? (dark ? const Color(0xFF9CED67) : const Color(0xFF286B00))
        : (dark ? const Color(0xFFFFA3A8) : const Color(0xFFAC1D23));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SendaFox(size: 128, pose: correct ? FoxPose.cheer : FoxPose.read),
        const SizedBox(height: 12),
        _Heading(
          skipped
              ? 'Here’s the meaning'
              : correct
              ? 'That’s right!'
              : 'Not quite',
          color: ink,
        ),
        const SizedBox(height: 20),
        _PhrasePair(phrase),
        if (!correct && !skipped) ...[
          const SizedBox(height: 12),
          Text(
            'You chose “$selection”',
            style: text.bodySmall?.copyWith(color: InkColors.muted(context)),
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: 24),
        const Divider(),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SendaIcon(Glyph.guide, size: 36),
            const SizedBox(width: 12),
            Expanded(child: Text(phrase.tip, style: text.bodyMedium)),
          ],
        ),
      ],
    );
  }
}

class _Result extends StatelessWidget {
  const _Result(this.session);
  final PlacementSession session;

  @override
  Widget build(BuildContext context) {
    final start = session.recommendedUnit;
    final checkpoint = session.targetUnit != null && session.answered > 0;
    final passed = start != null;
    final text = Theme.of(context).textTheme;
    final heading = !passed
        ? 'A little more practice'
        : checkpoint
        ? 'Checkpoint passed!'
        : 'Your starting point';
    final message = switch (start) {
      null =>
        'Get ${PlacementSession.checkpointPass} right to jump to ${_unitLabel(session.targetUnit!)}. You can try again anytime.',
      _ when checkpoint =>
        'You recognized enough of the earlier material to start here.',
      0 => 'Start with the basics and build up one phrase at a time.',
      _ =>
        'You recognized phrases from earlier units. This is our suggestion for what to practice next.',
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 16,
      children: [
        SendaFox(size: 144, pose: passed ? FoxPose.cheer : FoxPose.read),
        _Heading(heading),
        if (session.answered > 0)
          Text(
            '${session.correct} of ${session.answered} correct',
            style: text.titleMedium?.copyWith(color: InkColors.muted(context)),
          ),
        if (start != null) _Unit(session.course, start),
        Text(message, style: text.bodyMedium, textAlign: TextAlign.center),
        if (start == null && session.review != null) ...[
          const Divider(),
          Text('One to review', style: text.titleMedium),
          _PhrasePair(session.review!),
        ],
      ],
    );
  }
}
