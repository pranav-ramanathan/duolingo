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
    setState(() => _finished = true);
    if (_round.matched.isNotEmpty || _round.missed.isNotEmpty) {
      unawaited(
        widget.state.complete(
          null,
          correct: _round.matched.difference(_round.missed),
          missed: _round.missed,
          xp: _round.xp,
        ),
      );
    }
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
    return Scaffold(
      body: SafeArea(
        child: _finished
            ? _RoundResult(
                round: _round,
                state: widget.state,
                playAgain: () => setState(_reset),
              )
            : Column(
                children: [
                  _timerBar(),
                  Expanded(child: LayoutBuilder(builder: _board)),
                ],
              ),
      ),
    );
  }

  Widget _timerBar() {
    final time =
        '${_remaining ~/ 60}:${(_remaining % 60).toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 16, 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Close challenge',
            icon: Icon(
              Icons.close_rounded,
              size: 32,
              color: InkColors.muted(context),
            ),
            onPressed: () => Navigator.pop(context),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: LessonProgress(
              progress: _round.matched.length / _round.total,
            ),
          ),
          const SizedBox(width: 12),
          const SendaIcon(Glyph.timer, size: 24),
          const SizedBox(width: 4),
          Semantics(
            label: '$_remaining seconds left',
            excludeSemantics: true,
            child: Text(time, style: Theme.of(context).textTheme.titleMedium),
          ),
        ],
      ),
    );
  }

  Widget _board(BuildContext context, BoxConstraints box) {
    final text = Theme.of(context).textTheme;
    final status = switch (_round.streak) {
      _ when _round.mismatch.isNotEmpty => 'Try again',
      _ when _clock == null => 'Your first tap starts the timer',
      0 => 'Find the translation',
      final count => '$count in a row',
    };
    return SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: box.maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Tap the matching pairs', style: text.headlineMedium),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  children: [
                    for (final (i, phrase) in _round.targets.indexed) ...[
                      if (i > 0) const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(child: _tile(phrase, target: true)),
                          const SizedBox(width: 20),
                          Expanded(
                            child: _tile(_round.translations[i], target: false),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Column(
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      status,
                      textAlign: TextAlign.center,
                      style: text.titleMedium,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_round.matched.length} of ${_round.total} pairs  ·  ${_round.xp} XP',
                    style: text.bodyMedium?.copyWith(
                      color: InkColors.muted(context),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tile(Phrase phrase, {required bool target}) {
    final tile = (phrase: phrase, target: target);
    final label = target ? phrase.target : phrase.english;
    final matched = _round.matched.contains(phrase.id);
    final selected = _round.selection == tile;
    final wrong = _round.mismatch.contains(tile);
    final line = InkColors.line(context);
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
      minHeight: 68,
      fill: accent == line
          ? surface
          : Color.alphaBlend(accent.withValues(alpha: .14), surface),
      border: accent,
      lip: accent,
      depth: matched ? 0 : 3,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Center(
        heightFactor: 1,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            color: matched ? InkColors.muted(context) : InkColors.text(context),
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
    required this.playAgain,
  });

  final PairRound round;
  final LearningState state;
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
                if (missed.isEmpty) return const SizedBox.shrink();
                final items = state.reviewItems
                    .where((phrase) => missed.contains(phrase.id))
                    .toList();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ActionButton(
                    label: 'Review mistakes',
                    color: InkColors.blue,
                    onPressed: () =>
                        _start(context, state, items, LessonMode.mistakes),
                  ),
                );
              },
            ),
            ActionButton(label: 'Play again', onPressed: playAgain),
            const SizedBox(height: 12),
            ActionButton(
              label: 'Done',
              outlined: true,
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}
