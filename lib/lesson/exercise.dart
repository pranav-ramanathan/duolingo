part of 'lesson_screen.dart';

enum _Audio { normal, slow, microphone }

/// A new widget key per prompt keeps edits and pending speech results local.
class _ExerciseView extends StatefulWidget {
  const _ExerciseView({
    required super.key,
    required this.session,
    required this.course,
    required this.newWords,
    required this.sound,
    required this.keyboard,
    this.suspended = false,
    required this.onCheck,
    required this.onContinue,
    required this.onReplace,
  });

  final LessonSession session;
  final Course course;
  final Map<int, NewWordHint> newWords;
  final bool sound;
  final bool keyboard;
  final bool suspended;
  final ValueChanged<String> onCheck;
  final VoidCallback onContinue;
  final VoidCallback onReplace;

  @override
  State<_ExerciseView> createState() => _ExerciseViewState();
}

class _ExerciseViewState extends State<_ExerciseView>
    with WidgetsBindingObserver {
  late final Prompt _prompt = widget.session.prompt;
  late bool _typing = switch (_prompt.kind) {
    Exercise.write || Exercise.dictate || Exercise.missingWord => true,
    _ => false,
  };
  final _selected = <int>[];
  final _entry = TextEditingController();
  String get _text => _entry.text;
  String _choice = '';
  String? _notice;
  _Audio? _audio;
  bool _hasTranscript = false;
  int _request = 0;

  bool get _legendary => widget.session.mode == LessonMode.legendary;
  bool get _locked => widget.session.answer != null;
  bool get _recording => _audio == _Audio.microphone;
  bool get _showsSpanish =>
      _prompt.kind == Exercise.choice || _prompt.kind == Exercise.speak;
  Map<int, NewWordHint> get _newWords =>
      _prompt.retry || widget.suspended ? const {} : widget.newWords;
  bool get _canSwitch =>
      !_legendary &&
      (_prompt.kind == Exercise.bank || _prompt.kind == Exercise.write);

  String get _response {
    if (_typing || _prompt.kind == Exercise.speak) return _text;
    if (_prompt.kind == Exercise.choice) return _choice;
    return _selected.map((i) => _prompt.tiles[i]).join(' ');
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.sound &&
        (_prompt.kind.listening ||
            _prompt.kind == Exercise.choice ||
            _prompt.kind == Exercise.speak)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _request == 0) unawaited(_play());
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_audio != null &&
        (state == AppLifecycleState.hidden ||
            state == AppLifecycleState.paused)) {
      setState(_stop);
    }
  }

  @override
  void didUpdateWidget(_ExerciseView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.suspended && !oldWidget.suspended) _stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A sheet can cover this prompt without disposing it. Invalidate the
    // request so a late transcript cannot replace a draft after resuming.
    if (ModalRoute.isCurrentOf(context) == false) _stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stop();
    _entry.dispose();
    super.dispose();
  }

  void _stop() {
    _request++;
    if (_audio != null) unawaited(Speech.stop());
    _audio = null;
  }

  Future<void> _play({bool slow = false}) async {
    final id = ++_request;
    setState(() {
      _audio = slow ? _Audio.slow : _Audio.normal;
      _notice = null;
    });
    final played = await Speech.speak(
      _prompt.phrase.target,
      locale: widget.course.locale,
      rate: slow ? 0.65 : 1,
    );
    if (!mounted || _request != id) return;
    setState(() {
      _audio = null;
      if (!played && ModalRoute.isCurrentOf(context) == true) {
        _notice = _prompt.kind.listening
            ? 'Audio unavailable. Switch to a written exercise below.'
            : 'This voice is unavailable on your device.';
      }
    });
  }

  Future<void> _speak() async {
    if (_recording) {
      setState(_stop);
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final id = ++_request;
    setState(() {
      _audio = _Audio.microphone;
      _notice = null;
    });
    final heard = await Speech.listen(locale: widget.course.locale);
    if (!mounted || _request != id) return;
    setState(() {
      _audio = null;
      if (heard == null) {
        _notice = 'No speech detected. Try again or switch to writing.';
      } else {
        _hasTranscript = true;
        _entry.text = heard;
      }
    });
  }

  void _submit() {
    if (_locked || _recording || wordsOf(_response).isEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
    _stop();
    widget.onCheck(_response);
  }

  void _replace() {
    FocusManager.instance.primaryFocus?.unfocus();
    _stop();
    widget.onReplace();
  }

  String get _heading => switch (_prompt.kind) {
    Exercise.choice => 'Choose the translation',
    Exercise.listen => 'Tap what you hear',
    Exercise.speak => 'Speak this sentence',
    Exercise.dictate => 'Type what you hear',
    Exercise.missingWord => 'Type the missing word',
    _ =>
      _typing
          ? 'Write this in ${widget.course.name}'
          : 'Translate this sentence',
  };

  @override
  Widget build(BuildContext context) {
    final result = widget.session.answer;
    return LayoutBuilder(
      builder: (context, bounds) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, body) {
                  final choice = _prompt.kind == Exercise.choice;
                  final compact = body.maxHeight < 390 || (_locked && choice);
                  final choiceGap = choice && !compact
                      ? ((body.maxHeight - 390) * .4).clamp(0.0, 30.0)
                      : 0.0;
                  return SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: body.maxHeight),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisAlignment: _typing || result != null || choice
                            ? MainAxisAlignment.start
                            : MainAxisAlignment.spaceBetween,
                        children: [
                          _question(compact),
                          Padding(
                            padding: EdgeInsets.only(
                              top: choiceGap,
                              bottom: _canSwitch && !_typing && !_locked
                                  ? 32
                                  : 12,
                            ),
                            child: _input(compact),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: bounds.maxHeight * .72),
              child: result == null
                  ? _actions()
                  : _Feedback(
                      prompt: _prompt,
                      answer: result,
                      combo: widget.session.combo,
                      onContinue: widget.onContinue,
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _question(bool compact) {
    final labels = Theme.of(context).textTheme;
    final enlarged = MediaQuery.textScalerOf(context).scale(18) > 21;
    final gap = switch (_prompt.kind) {
      _ when compact || enlarged => 8.0,
      Exercise.speak when !_locked => 56.0,
      _ => 24.0,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_prompt.retry || _legendary)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                SendaIcon(
                  _prompt.retry ? Glyph.mistake : Glyph.crown,
                  size: 22,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _prompt.retry ? 'PREVIOUS MISTAKE' : 'LEGENDARY',
                    style: labels.labelMedium?.copyWith(
                      color: InkColors.muted(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (_newWords.isNotEmpty) const _NewWordBadge(),
        Semantics(
          header: true,
          liveRegion: true,
          child: Text(
            _heading,
            style: nunito(
              22.5,
              FontWeight.w800,
              spacing: -.45,
              color: InkColors.text(context),
            ),
          ),
        ),
        SizedBox(height: gap),
        _scene(compact, enlarged),
        if (_locked && !_showsSpanish && _newWords.isNotEmpty)
          _PhraseText(
            text: _prompt.phrase.target,
            newWords: _newWords,
            play: null,
            active: false,
            onHint: null,
          ),
        if (_notice case final message?)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(message, style: labels.bodySmall),
            ),
          ),
        SizedBox(height: compact ? 12 : 24),
      ],
    );
  }

  Widget _scene(bool compact, bool enlarged) {
    final kind = _prompt.kind;
    final speaking = kind == Exercise.speak;
    final stacked = speaking || (enlarged && !kind.listening);
    final fox = SendaFox(
      size: switch (kind) {
        _ when compact => 80,
        Exercise.speak when !_locked && !enlarged => 184,
        _ when stacked => 88,
        _ => 128,
      },
      pose: switch (kind) {
        _ when widget.session.answer?.correct == true => FoxPose.cheer,
        _ when _recording || kind.listening => FoxPose.listen,
        _ when _audio != null || speaking => FoxPose.speak,
        Exercise.choice => FoxPose.wave,
        Exercise.write => FoxPose.read,
        _ => FoxPose.think,
      },
    );
    final bubble = _Bubble(
      pointDown: stacked,
      child: kind.listening
          ? _AudioButtons(active: _audio, compact: compact, play: _play)
          : _PhraseText(
              text: _showsSpanish
                  ? _prompt.phrase.target
                  : _prompt.phrase.english,
              newWords: _showsSpanish ? _newWords : const {},
              play: _showsSpanish && !_recording ? _play : null,
              active: _audio == _Audio.normal,
              peekEnabled: !_recording,
              onHint: _legendary || _locked || _recording
                  ? null
                  : () => _showExplanation(context, _prompt),
            ),
    );
    return stacked
        ? Column(children: [bubble, const SizedBox(height: 12), fox])
        : Row(
            children: [
              fox,
              const SizedBox(width: 10),
              Expanded(child: bubble),
            ],
          );
  }

  Widget _input(bool compact) {
    if (_typing) {
      final missing = _prompt.kind == Exercise.missingWord;
      final target = _prompt.phrase.target;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (missing)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                target.replaceRange(
                  target.lastIndexOf(_prompt.expected),
                  target.lastIndexOf(_prompt.expected) +
                      _prompt.expected.length,
                  '______',
                ),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          TextField(
            controller: _entry,
            readOnly: _locked || _recording,
            minLines: missing
                ? 1
                : compact
                ? 2
                : 4,
            maxLines: missing ? 2 : 6,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
            textCapitalization: missing
                ? TextCapitalization.none
                : TextCapitalization.sentences,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontSize: 18, height: 1.5),
            decoration: InputDecoration(
              hintText: missing
                  ? 'Missing word'
                  : _prompt.kind.listening
                  ? 'Type in ${widget.course.name}'
                  : 'Type the ${widget.course.name} translation',
              contentPadding: const EdgeInsets.all(16),
              filled: true,
              fillColor: Color.alphaBlend(
                InkColors.line(context).withValues(alpha: .25),
                InkColors.surface(context),
              ),
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _submit(),
          ),
        ],
      );
    }
    return switch (_prompt.kind) {
      Exercise.choice => Column(
        children: [
          for (final option in _prompt.options)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AnswerOption(
                label: option,
                selected: _choice == option,
                onTap: _locked ? null : () => setState(() => _choice = option),
              ),
            ),
        ],
      ),
      Exercise.speak when widget.session.answer?.correct == true =>
        _SpokenAnswer(text: _text),
      Exercise.speak => Column(
        children: [
          if (_text.isNotEmpty || _recording)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _recording ? 'Listening…' : _text,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
          if (!_locked && _hasTranscript) _microphone(),
        ],
      ),
      _ => _WordBank(
        words: _prompt.tiles,
        selected: _selected,
        locked: _locked,
        onSelect: (i) => setState(() => _selected.add(i)),
        onRemove: (i) => setState(() => _selected.remove(i)),
      ),
    };
  }

  Widget _microphone() => ActionButton(
    label: _recording
        ? 'Stop'
        : _hasTranscript
        ? 'Speak again'
        : 'Tap to speak',
    leading: Icon(_recording ? Icons.stop_rounded : Icons.mic_rounded),
    color: InkColors.blue,
    outlined: !_recording,
    onPressed: _speak,
  );

  void _insertLetter(String letter) {
    final range = _entry.selection.isValid
        ? _entry.selection
        : TextSelection.collapsed(offset: _text.length);
    setState(() {
      _entry.value = TextEditingValue(
        text: _text.replaceRange(range.start, range.end, letter),
        selection: TextSelection.collapsed(offset: range.start + letter.length),
      );
    });
  }

  Widget _actions() {
    final kind = _prompt.kind;
    final switchLabel = _typing ? 'Use word bank' : 'Use keyboard';
    final awaitingSpeech = kind == Exercise.speak && !_hasTranscript;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_typing && widget.keyboard)
                    TextFieldTapRegion(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          spacing: 8,
                          children: [
                            for (final letter in const [
                              'ñ',
                              'á',
                              'é',
                              'í',
                              'ó',
                              'ú',
                              'ü',
                            ])
                              WordTile(
                                label: letter,
                                onTap: () => _insertLetter(letter),
                              ),
                          ],
                        ),
                      ),
                    )
                  else if (_typing && _canSwitch)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _microphone(),
                    ),
                  if (awaitingSpeech)
                    _Recorder(recording: _recording, onTap: _speak),
                  if (kind == Exercise.speak || kind.listening)
                    TextButton(
                      onPressed: _replace,
                      child: Text(
                        kind.listening ? "CAN'T LISTEN NOW" : "CAN'T SPEAK NOW",
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: InkColors.muted(context),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (!awaitingSpeech) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                if (_canSwitch) ...[
                  SizedBox(
                    width: 74,
                    child: Tooltip(
                      message: switchLabel,
                      excludeFromSemantics: true,
                      child: DepthButton(
                        label: switchLabel,
                        minHeight: 56,
                        onTap: () {
                          FocusManager.instance.primaryFocus?.unfocus();
                          _stop();
                          setState(() => _typing = !_typing);
                        },
                        fill: InkColors.surface(context),
                        lip: InkColors.line(context),
                        border: InkColors.line(context),
                        child: Center(
                          child: Icon(
                            _typing
                                ? Icons.view_module_rounded
                                : Icons.keyboard_alt_outlined,
                            size: 34,
                            color: InkColors.blue,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                ],
                Expanded(
                  child: ActionButton(
                    label: 'Check',
                    color: _legendary ? InkColors.yellow : null,
                    onPressed: !_recording && wordsOf(_response).isNotEmpty
                        ? _submit
                        : null,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
