part of 'practice_screen.dart';

class _MatchPairsScreen extends StatefulWidget {
  const _MatchPairsScreen(this.state);
  final LearningState state;

  @override
  State<_MatchPairsScreen> createState() => _MatchPairsScreenState();
}

class _MatchPairsScreenState extends State<_MatchPairsScreen> {
  static const _seconds = 60;
  late PairRound _round;
  int _remaining = _seconds;
  Timer? _clock;
  Timer? _deal;
  bool _finished = false;
  bool _saving = false;
  bool _awarded = false;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    final state = widget.state;
    final review = state.reviewItems;
    _round = PairRound([
      ...review,
      if (review.length < 5) ...state.currentLesson.items,
    ]);
    _remaining = _seconds;
    _finished = false;
    _saving = false;
    _awarded = false;
  }

  @override
  void dispose() {
    _clock?.cancel();
    _deal?.cancel();
    super.dispose();
  }

  void _tick(Timer timer) {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if ((lifecycle != null && lifecycle != AppLifecycleState.resumed) ||
        ModalRoute.isCurrentOf(context) != true) {
      return;
    }
    if (_remaining == 1) {
      _finish();
    } else {
      setState(() => _remaining--);
    }
  }

  void _pick(PairTile tile) {
    if (_finished || _round.boardCleared) return;
    _clock ??= Timer.periodic(const Duration(seconds: 1), _tick);
    setState(() => _round.pick(tile.phrase, target: tile.target));
    if (_round.done) {
      _finish();
    } else if (_round.boardCleared) {
      _deal = Timer(
        const Duration(milliseconds: 350),
        () => setState(_round.deal),
      );
    }
  }

  void _finish() {
    if (_finished) return;
    _clock?.cancel();
    _clock = null;
    _deal?.cancel();
    final shouldSave = _round.matched.isNotEmpty || _round.missed.isNotEmpty;
    setState(() {
      _finished = true;
      _saving = shouldSave;
    });
    if (shouldSave) {
      unawaited(_saveRound());
    }
  }

  Future<void> _saveRound() async {
    if (_awarded) return;
    _awarded = true;
    await widget.state.complete(
      null,
      correct: _round.matched.difference(_round.missed),
      missed: _round.missed,
      xp: _round.xp,
    );
    if (!mounted) return;
    setState(() => _saving = false);
  }

  Future<void> _retrySave() async {
    if (_saving) return;
    setState(() => _saving = true);
    await widget.state.refreshDay();
    if (!mounted) return;
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_round.total < 2) {
      return Scaffold(
        appBar: AppBar(title: const Text('Match Pairs')),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const SendaFox(pose: FoxPose.read),
                  const SizedBox(height: 16),
                  const Text(
                    'You need two different phrases to match. Try a short review first.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ActionButton(
                    label: 'Start review',
                    onPressed: () => _start(
                      context,
                      widget.state,
                      widget.state.currentLesson.items,
                      LessonMode.review,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        body: SafeArea(
          child: _finished
              ? _RoundResult(
                  round: _round,
                  state: widget.state,
                  saving: _saving,
                  onRetry: _retrySave,
                  playAgain: () => setState(_reset),
                )
              : Column(
                  children: [
                    _timerBar(),
                    Expanded(child: _board()),
                    _statusBar(),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _timerBar() {
    final time =
        '${_remaining ~/ 60}:${(_remaining % 60).toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 11.5, 15, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Close challenge',
            padding: const EdgeInsets.fromLTRB(4, 4.5, 4, 3.5),
            iconSize: 40,
            icon: const Icon(Icons.close_rounded),
            color: InkColors.muted(context),
            onPressed: () => Navigator.pop(context),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: SizedBox(
              height: 15,
              child: LessonProgress(
                progress: _round.matched.length / _round.total,
              ),
            ),
          ),
          const SizedBox(width: 10),
          SendaIcon(Glyph.timer, size: _snap(22.5)),
          const SizedBox(width: 3),
          Semantics(
            label: _remaining == 1
                ? '1 second left'
                : '$_remaining seconds left',
            excludeSemantics: true,
            child: Text(
              time,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Snap the row pitch to prevent fractional pixels accumulating over five rows.
  double _snap(double dp) {
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return (dp * ratio).round() / ratio;
  }

  Color get _ink =>
      Theme.of(context).brightness == Brightness.light &&
          !MediaQuery.highContrastOf(context)
      ? const Color(0xFF4B4B4B)
      : InkColors.text(context);

  Widget _board() {
    final text = Theme.of(context).textTheme;
    return CustomScrollView(
      key: ObjectKey(_round.targets),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(15.5, 6.75, 15.5, 10.25),
            child: Text(
              'Tap the matching pairs',
              style: text.titleLarge?.copyWith(
                fontSize: 22,
                letterSpacing: -0.22,
                color: _ink,
              ),
            ),
          ),
        ),
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final (i, phrase) in _round.targets.indexed) ...[
                  if (i > 0) const SizedBox(height: 15),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: _tile(phrase, target: true)),
                        SizedBox(width: _snap(22.5)),
                        Expanded(
                          child: _tile(_round.translations[i], target: false),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _statusBar() {
    final text = Theme.of(context).textTheme;
    final status = switch (_round.streak) {
      _ when _round.mismatch.isNotEmpty => 'Try again',
      _ when _clock == null => 'Your first tap starts the timer',
      0 => 'Find the translation',
      final count => '$count in a row',
    };
    return Container(
      margin: const EdgeInsets.fromLTRB(15, 0, 15, 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      constraints: const BoxConstraints(minHeight: 45),
      width: double.infinity,
      decoration: BoxDecoration(
        color: InkColors.line(context),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              status,
              textAlign: TextAlign.center,
              style: text.titleMedium,
            ),
          ),
          Text(
            '${_round.matched.length} of ${_round.total} pairs  ·  ${_round.xp} XP',
            style: text.bodyMedium?.copyWith(height: 1.25),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _tile(Phrase phrase, {required bool target}) {
    final tile = (phrase: phrase, target: target);
    final label = target ? phrase.target : phrase.english;
    final matched = _round.matched.contains(phrase.id);
    final selected = _round.selection == tile;
    final wrong = _round.mismatch.contains(tile);
    final line = controlLine(context);
    final depth = _snap(1.75);
    final accent = matched
        ? InkColors.green
        : selected
        ? InkColors.blue
        : wrong
        ? InkColors.red
        : line;
    final surface = InkColors.surface(context);
    return DepthButton(
      label: label,
      selected: selected,
      value: matched
          ? 'Matched'
          : wrong
          ? 'Try again'
          : null,
      onTap: matched ? null : () => _pick(tile),
      minHeight: _snap(67.5),
      radius: const BorderRadius.all(Radius.circular(15)),
      fill: accent == line
          ? surface
          : Color.alphaBlend(accent.withValues(alpha: .14), surface),
      border: accent,
      lip: accent,
      depth: matched ? 0 : depth,
      insets: EdgeInsets.only(top: matched ? depth : 0),
      padding: const EdgeInsets.all(8),
      child: Center(
        heightFactor: 1,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            fontSize: 16.5,
            height: 1.25,
            fontWeight: FontWeight.w500,
            fontVariations: const [FontVariation.weight(500)],
            color: matched ? InkColors.muted(context) : _ink,
            decoration: matched ? TextDecoration.lineThrough : null,
          ),
        ),
      ),
    );
  }
}

class _RoundResult extends StatelessWidget {
  const _RoundResult({
    required this.round,
    required this.state,
    required this.saving,
    required this.onRetry,
    required this.playAgain,
  });

  final PairRound round;
  final LearningState state;
  final bool saving;
  final VoidCallback onRetry;
  final VoidCallback playAgain;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            SendaFox(
              size: 160,
              pose: round.done ? FoxPose.cheer : FoxPose.wave,
            ),
            const SizedBox(height: 12),
            Text(
              round.done ? 'Round complete!' : 'Time’s up!',
              style: text.headlineLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              '${round.matched.length} of ${round.total} pairs',
              style: text.titleLarge,
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 24,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                Column(
                  children: [
                    const SendaIcon(Glyph.bolt, size: 40),
                    Text('+${round.xp} XP', style: text.titleMedium),
                  ],
                ),
                Column(
                  children: [
                    const SendaIcon(Glyph.flame, size: 40),
                    Text('${round.best} in a row', style: text.titleMedium),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 32),
            ListenableBuilder(
              listenable: state,
              builder: (context, _) {
                final missed = state.mistakes.intersection(round.missed);
                final saveFailed =
                    !saving &&
                    state.saveFailed &&
                    (round.matched.isNotEmpty || round.missed.isNotEmpty);
                return Column(
                  children: [
                    if (saveFailed) ...[
                      const Text(
                        'Progress is in memory. Saving to this device failed.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      ActionButton(
                        label: 'Retry save',
                        color: InkColors.blue,
                        onPressed: onRetry,
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (!saving && missed.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: ActionButton(
                          label: 'Review mistakes',
                          color: InkColors.blue,
                          onPressed: () {
                            final items = state.reviewItems
                                .where((phrase) => missed.contains(phrase.id))
                                .toList();
                            unawaited(
                              _start(
                                context,
                                state,
                                items,
                                LessonMode.mistakes,
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
            ActionButton(
              label: 'Play again',
              onPressed: saving ? null : playAgain,
            ),
            const SizedBox(height: 12),
            ActionButton(
              label: saving ? 'Saving…' : 'Done',
              outlined: true,
              onPressed: saving ? null : () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}
