part of 'player.dart';

class _EpisodeHeading extends StatelessWidget {
  const _EpisodeHeading({
    required this.episode,
    required this.showStudio,
    required this.playing,
  });

  final Episode episode;
  final bool showStudio;
  final bool playing;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.textScalerOf(context).scale(16) > 22;
    final text = Theme.of(context).textTheme;
    final title = Semantics(
      header: true,
      child: Text(
        episode.title,
        textAlign: TextAlign.center,
        style: compact ? text.titleLarge : text.headlineMedium,
      ),
    );
    if (episode.isRadio && !showStudio) return title;
    final cover = episode.isRadio
        ? RadioStudio(playing: playing)
        : const StoryCover();
    if (compact) {
      return Row(
        children: [
          Expanded(child: title),
          const SizedBox(width: 8),
          SizedBox(
            width: 102,
            child: FittedBox(fit: BoxFit.scaleDown, child: cover),
          ),
        ],
      );
    }
    return Column(children: episode.isRadio ? [title, cover] : [cover, title]);
  }
}

class _Turn extends StatelessWidget {
  const _Turn({
    super.key,
    required this.line,
    required this.number,
    required this.speaker,
    required this.playing,
    required this.translated,
    required this.showAudio,
    required this.onReplay,
    required this.onSlow,
    required this.onTranslate,
  });

  final EpisodeLine line;
  final int number;
  final int speaker;
  final bool playing;
  final bool translated;
  final bool showAudio;
  final VoidCallback onReplay;
  final VoidCallback onSlow;
  final VoidCallback onTranslate;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final contrast = MediaQuery.highContrastOf(context);
    final compact = MediaQuery.textScalerOf(context).scale(16) > 22;
    final edge = contrast ? InkColors.muted(context) : InkColors.line(context);
    final accent = contrast ? InkColors.text(context) : InkColors.blue;
    final portrait = SpeakerPortrait(speaker: speaker, speaking: playing);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!compact) ...[portrait, const SizedBox(width: 10)],
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: playing ? accent : edge, width: 2),
                color: playing ? InkColors.blue.withValues(alpha: .06) : null,
                borderRadius: const BorderRadiusDirectional.only(
                  topStart: Radius.circular(4),
                  topEnd: Radius.circular(18),
                  bottomStart: Radius.circular(18),
                  bottomEnd: Radius.circular(18),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(12, 0, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (compact) ...[
                        SizedBox(
                          width: 36,
                          height: 48,
                          child: FittedBox(child: portrait),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(
                            line.speaker,
                            style: text.titleSmall?.copyWith(
                              color: InkColors.muted(context),
                            ),
                          ),
                        ),
                      ),
                      if (showAudio) ...[
                        IconButton(
                          tooltip: playing
                              ? 'Pause line $number'
                              : 'Replay line $number',
                          color: accent,
                          icon: Icon(
                            playing
                                ? Icons.pause_rounded
                                : Icons.volume_up_rounded,
                          ),
                          onPressed: onReplay,
                        ),
                        IconButton(
                          tooltip: 'Play line $number slowly',
                          color: accent,
                          icon: const Icon(Icons.slow_motion_video_rounded),
                          onPressed: onSlow,
                        ),
                      ],
                    ],
                  ),
                  Semantics(
                    container: true,
                    button: true,
                    expanded: translated,
                    excludeSemantics: true,
                    attributedLabel: AttributedString(
                      line.text,
                      attributes: [
                        LocaleStringAttribute(
                          range: TextRange(start: 0, end: line.text.length),
                          locale: const Locale('es', 'ES'),
                        ),
                      ],
                    ),
                    hint: translated
                        ? 'Hide English translation'
                        : 'Show English translation',
                    onTap: onTranslate,
                    child: InkWell(
                      onTap: onTranslate,
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        alignment: AlignmentDirectional.centerStart,
                        padding: const EdgeInsetsDirectional.only(end: 4),
                        child: Text(
                          line.text,
                          locale: const Locale('es', 'ES'),
                          style: text.bodyLarge?.copyWith(
                            fontSize: 18,
                            decoration: TextDecoration.underline,
                            decorationColor: edge,
                            decorationStyle: TextDecorationStyle.dotted,
                            decorationThickness: 1.8,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (translated)
                    Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          line.translation,
                          style: text.bodyMedium?.copyWith(
                            color: InkColors.muted(context),
                          ),
                        ),
                      ),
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
