part of 'practice_screen.dart';

/// Self-study uses the filtered list and never grants XP for revealing a card.
class _Flashcards extends StatefulWidget {
  const _Flashcards(this.course, this.items);

  final Course course;
  final List<Phrase> items;

  @override
  State<_Flashcards> createState() => _FlashcardsState();
}

class _FlashcardsState extends State<_Flashcards>
    with _Playback, WidgetsBindingObserver {
  final _input = TextEditingController();
  int _index = 0;
  bool _revealed = false;
  bool _recall = false;
  bool _listening = false;
  bool _noSpeech = false;
  Answer? _answer;

  Phrase get _item => widget.items[_index];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_listening &&
        (state == AppLifecycleState.hidden ||
            state == AppLifecycleState.paused)) {
      setState(_stopListening);
    }
  }

  void _stopListening() {
    if (!_listening) return;
    _request++;
    _listening = false;
    unawaited(Speech.stop());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopListening();
    _input.dispose();
    super.dispose();
  }

  void _reset({int offset = 0, bool switchMode = false}) {
    final target = _index + offset;
    if (target < 0 || target >= widget.items.length) return;
    FocusManager.instance.primaryFocus?.unfocus();
    _stop();
    _stopListening();
    _input.clear();
    setState(() {
      _index = target;
      if (switchMode) _recall = !_recall;
      _revealed = false;
      _noSpeech = false;
      _answer = null;
    });
  }

  Future<void> _listen() async {
    if (_listening) {
      setState(_stopListening);
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final request = ++_request;
    setState(() {
      _listening = true;
      _noSpeech = false;
    });
    final heard = await Speech.listen(locale: widget.course.locale);
    if (!mounted || request != _request) return;
    if (heard != null) _input.text = heard;
    setState(() {
      _listening = false;
      _noSpeech = heard == null;
    });
  }

  void _check() {
    if (_listening || _answer != null || answerKey(_input.text).isEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(
      () => _answer = Answer.grade(
        _input.text,
        _item.target,
        alternatives: _item.alternatives,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Flashcards')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      children: [
                        LessonProgress(
                          progress: (_index + 1) / widget.items.length,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '${_index + 1} of ${widget.items.length}',
                          style: text.titleMedium,
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Column(
                        children: [
                          if (_recall) _recallCard(text) else _studyCard(text),
                          const SizedBox(height: 12),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 12,
                            children: [
                              if (!_recall || _answer != null)
                                _speaker(_item, widget.course),
                              TextButton(
                                onPressed: () => _reset(switchMode: true),
                                child: Text(
                                  _recall ? 'Back to cards' : 'Try recall',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    _controls(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _studyCard(TextTheme text) => DepthButton(
    fill: InkColors.surface(context),
    border: controlLine(context),
    lip: controlLine(context),
    minHeight: 252,
    depth: 5,
    radius: const BorderRadius.all(Radius.circular(20)),
    onTap: () => setState(() => _revealed = !_revealed),
    padding: const EdgeInsets.all(20),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _revealed ? 'English' : widget.course.name,
          style: text.titleMedium?.copyWith(color: InkColors.muted(context)),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        Text(
          _revealed ? _item.english : _item.target,
          textAlign: TextAlign.center,
          style: text.headlineMedium,
        ),
        if (_revealed) ...[
          const SizedBox(height: 12),
          Text(_item.tip, textAlign: TextAlign.center),
        ],
        const SizedBox(height: 24),
        Text(
          _revealed ? 'Tap to flip back' : 'Tap to reveal',
          textAlign: TextAlign.center,
          style: text.labelMedium?.copyWith(color: InkColors.muted(context)),
        ),
      ],
    ),
  );

  Widget _recallCard(TextTheme text) {
    final answer = _answer;
    return Column(
      children: [
        Text(
          'How do you say this in ${widget.course.name}?',
          style: text.titleMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Text(
          _item.english,
          style: text.headlineMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        if (answer == null) ...[
          TextField(
            controller: _input,
            readOnly: _listening,
            autocorrect: false,
            minLines: 1,
            maxLines: 3,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _check(),
            onChanged: (_) => setState(() => _noSpeech = false),
            decoration: InputDecoration(
              hintText: _listening ? 'Listening…' : 'Say or type your answer',
              suffixIcon: IconButton(
                tooltip: _listening ? 'Stop listening' : 'Speak answer',
                icon: Icon(
                  _listening ? Icons.stop_circle_rounded : Icons.mic_rounded,
                ),
                onPressed: _listen,
              ),
            ),
          ),
          if (_noSpeech)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'No speech detected. Type your answer or try again.',
                textAlign: TextAlign.center,
              ),
            ),
        ] else
          Semantics(
            liveRegion: true,
            child: Column(
              children: [
                SendaIcon(
                  answer.correct ? Glyph.star : Glyph.mistake,
                  size: 40,
                ),
                const SizedBox(height: 8),
                Text(
                  answer.correct ? answer.note ?? 'Correct!' : 'Correct answer',
                  style: text.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  answer.expected,
                  style: text.headlineMedium,
                  textAlign: TextAlign.center,
                ),
                if (!answer.correct) ...[
                  const SizedBox(height: 8),
                  Text(_item.tip, textAlign: TextAlign.center),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _controls() {
    final last = _index == widget.items.length - 1;
    if (_recall && _answer == null) {
      return ActionButton(
        label: 'Check',
        onPressed: _listening || answerKey(_input.text).isEmpty ? null : _check,
      );
    }
    if (_answer?.correct == false) {
      return ActionButton(
        label: 'Try again',
        color: InkColors.blue,
        onPressed: _reset,
      );
    }
    return Row(
      children: [
        if (_index > 0) ...[
          IconButton(
            tooltip: 'Previous card',
            onPressed: () => _reset(offset: -1),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: ActionButton(
            label: last ? 'Done' : 'Next',
            color: InkColors.blue,
            onPressed: last
                ? () => Navigator.pop(context)
                : () => _reset(offset: 1),
          ),
        ),
      ],
    );
  }
}
