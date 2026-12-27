part of 'player.dart';

class _Question extends StatelessWidget {
  const _Question({
    super.key,
    required this.question,
    required this.selection,
    required this.onSelect,
  });

  final EpisodeQuestion question;
  final int? selection;
  final ValueChanged<int>? onSelect;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        const SizedBox(height: 16),
        Semantics(
          header: true,
          liveRegion: true,
          child: Text(
            question.prompt,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: 14),
        for (final (index, label) in question.choices.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AnswerOption(
              label: label,
              selected: selection == index,
              onTap: onSelect == null ? null : () => onSelect!(index),
            ),
          ),
      ],
    );
  }
}

class _Explanation extends StatelessWidget {
  const _Explanation({
    super.key,
    required this.question,
    required this.correct,
  });

  final EpisodeQuestion question;
  final bool correct;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = correct
        ? dark
              ? const Color(0xFF9CED67)
              : const Color(0xFF286B00)
        : dark
        ? const Color(0xFFFF9696)
        : const Color(0xFFAC1D23);
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: (correct ? InkColors.green : InkColors.red).withValues(
            alpha: .14,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  correct ? Icons.check_circle_rounded : Icons.cancel_rounded,
                  color: ink,
                  size: 28,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    correct ? 'Correct!' : 'Correct answer',
                    style: text.headlineSmall?.copyWith(color: ink),
                  ),
                ),
              ],
            ),
            if (!correct) ...[
              const SizedBox(height: 6),
              Text(question.choices[question.answer], style: text.titleLarge),
            ],
            const SizedBox(height: 6),
            Text(question.explanation, style: text.bodyMedium),
          ],
        ),
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({
    required this.episode,
    required this.earned,
    required this.correct,
    required this.saveFailed,
    required this.onRepeat,
  });

  final Episode episode;
  final int earned;
  final int correct;
  final bool saveFailed;
  final VoidCallback onRepeat;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: SendaFox(size: 164, pose: FoxPose.cheer)),
          Semantics(
            header: true,
            liveRegion: true,
            child: Text(
              episode.isRadio ? 'Episode complete!' : 'Story complete!',
              style: text.headlineLarge,
              textAlign: TextAlign.center,
            ),
          ),
          Text(
            episode.title,
            style: text.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          if (episode.questionCount > 0) ...[
            Text(
              '$correct of ${episode.questionCount} correct',
              style: text.headlineMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SendaIcon(Glyph.bolt, size: 32),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  earned > 0 ? '+$earned XP' : 'XP already earned',
                  style: text.headlineSmall,
                ),
              ),
            ],
          ),
          if (saveFailed) ...[
            const SizedBox(height: 10),
            const Text(
              'Your progress is in memory. We couldn’t save it on this device.',
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: 30),
          ActionButton(label: 'Done', onPressed: () => Navigator.pop(context)),
          const SizedBox(height: 12),
          ActionButton(
            label: episode.isRadio ? 'Listen again' : 'Read again',
            outlined: true,
            onPressed: onRepeat,
          ),
        ],
      ),
    );
  }
}
