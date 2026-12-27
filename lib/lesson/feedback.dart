part of 'lesson_screen.dart';

class _Feedback extends StatelessWidget {
  const _Feedback({
    required this.prompt,
    required this.answer,
    required this.combo,
    required this.onContinue,
  });

  final Prompt prompt;
  final Answer answer;
  final int combo;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final correct = answer.correct;
    const darkError = Color(0xFFEE5555);
    final ink = switch ((dark, correct)) {
      (true, true) => const Color(0xFF9CED67),
      (true, false) => darkError,
      (false, true) => const Color(0xFF286B00),
      (false, false) => const Color(0xFFAC1D23),
    };
    final fill = dark
        ? const Color(0xFF202F36)
        : correct
        ? const Color(0xFFD7FFB8)
        : const Color(0xFFFFDFE0);
    final heading = !correct
        ? 'Incorrect'
        : answer.note ??
              (prompt.retry
                  ? 'You got it!'
                  : switch (combo) {
                      1 => 'Excellent!',
                      2 => 'Nice work!',
                      _ => '$combo in a row!',
                    });
    final translate = prompt.kind.listening || prompt.kind == Exercise.speak;
    final detail = !correct || answer.note != null
        ? answer.expected
        : translate
        ? prompt.phrase.english
        : null;
    final accent = correct
        ? InkColors.green
        : dark
        ? darkError
        : InkColors.red;
    final edge = Color.alphaBlend(ink.withValues(alpha: .48), fill);
    return ColoredBox(
      color: fill,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: Row(
                          children: [
                            Icon(
                              correct
                                  ? Icons.check_circle_rounded
                                  : Icons.cancel_rounded,
                              color: ink,
                              size: 28,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                heading,
                                style: text.headlineSmall?.copyWith(color: ink),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!correct) ...[
                        const SizedBox(height: 12),
                        Text(
                          'Correct answer',
                          style: text.titleMedium?.copyWith(color: ink),
                        ),
                      ],
                      if (detail != null) ...[
                        const SizedBox(height: 6),
                        _detail(
                          detail,
                          text.bodyMedium?.copyWith(color: ink, fontSize: 17),
                        ),
                      ],
                      const SizedBox(height: 14),
                      DepthButton(
                        minHeight: 50,
                        label: 'Explain my answer',
                        fill: fill,
                        lip: edge,
                        border: edge,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        onTap: () => _showExplanation(context, prompt, answer),
                        child: Center(
                          heightFactor: 1,
                          child: Text(
                            'EXPLAIN MY ANSWER',
                            textAlign: TextAlign.center,
                            style: text.labelLarge?.copyWith(color: ink),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ActionButton(
                label: 'Continue',
                color: accent,
                onPressed: onContinue,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detail(String detail, TextStyle? style) {
    final word = answer.correction;
    if (word == null || detail != answer.expected) {
      return Text(detail, style: style);
    }
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: detail.substring(0, word.start)),
          TextSpan(
            text: detail.substring(word.start, word.end),
            style: const TextStyle(
              decoration: TextDecoration.underline,
              fontWeight: FontWeight.w900,
            ),
          ),
          TextSpan(text: detail.substring(word.end)),
        ],
      ),
      style: style,
    );
  }
}

Future<void> _showExplanation(
  BuildContext context,
  Prompt prompt, [
  Answer? answer,
]) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (context) {
      final text = Theme.of(context).textTheme;
      final phrase = prompt.phrase;
      final hearing = prompt.kind.listening || prompt.kind == Exercise.speak;
      final showCorrection =
          answer != null && (!answer.correct || answer.note != null);
      final submitted = answer == null ? <String>[] : wordsOf(answer.submitted);
      final accent = Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF40E2D5)
          : const Color(0xFF006F74);
      return SafeArea(
        minimum: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      answer == null ? 'Phrase hint' : 'Explain my answer',
                      style: text.headlineMedium,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: 'Close explanation',
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              if (showCorrection) ...[
                const SizedBox(height: 12),
                Text(
                  'YOUR ANSWER',
                  style: text.labelMedium?.copyWith(
                    color: InkColors.muted(context),
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (i, word) in submitted.indexed)
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            width: 2,
                            color: answer.changedWords.contains(i)
                                ? accent
                                : InkColors.line(context),
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Text(word, style: text.titleMedium),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  answer.explanation,
                  style: text.titleMedium?.copyWith(color: accent),
                ),
              ],
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(color: InkColors.line(context), width: 2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(phrase.target, style: text.headlineSmall),
                    Text(
                      phrase.english,
                      style: text.bodyLarge?.copyWith(
                        color: InkColors.muted(context),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(),
                    ),
                    Text(phrase.tip, style: text.bodyLarge),
                    if (hearing) ...[
                      const SizedBox(height: 12),
                      Text(
                        _pronunciation(phrase.target),
                        style: text.bodyMedium,
                      ),
                    ],
                    if (prompt.alternatives.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(
                        'ALSO CORRECT',
                        style: text.labelMedium?.copyWith(color: accent),
                      ),
                      for (final alt in prompt.alternatives)
                        Text(alt, style: text.bodyLarge),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),
              ActionButton(
                label: 'Got it',
                color: const Color(0xFF32E3CF),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      );
    },
  );
}

String _pronunciation(String phrase) {
  final words = wordsOf(phrase);
  final enye = words
      .where((word) => word.toLowerCase().contains('ñ'))
      .firstOrNull;
  if (enye != null) {
    return 'The “ñ” in “$enye” sounds like the “ny” in “canyon”.';
  }
  final stressed = words
      .where((word) => RegExp('[áéíóú]', caseSensitive: false).hasMatch(word))
      .firstOrNull;
  if (stressed != null) {
    return 'In “$stressed”, stress the syllable with the written accent. Keep the vowel short and clear.';
  }
  return 'Keep Spanish vowels short and steady. Try the phrase slowly, then at normal speed.';
}
