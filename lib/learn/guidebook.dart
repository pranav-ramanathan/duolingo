part of 'learn_screen.dart';

class _Guidebook extends StatefulWidget {
  const _Guidebook({required this.course, required this.layout});

  final Course course;
  final _UnitLayout layout;

  @override
  State<_Guidebook> createState() => _GuidebookState();
}

class _GuidebookState extends State<_Guidebook> {
  Phrase? _speaking;
  Phrase? _tip;
  Phrase? _unavailable;
  int _request = 0;

  Future<void> _listen(Phrase phrase) async {
    final request = ++_request;
    final stop = _speaking == phrase;
    setState(() {
      _speaking = stop ? null : phrase;
      _unavailable = null;
    });
    if (stop) return Speech.stop();
    final played = await Speech.speak(
      phrase.target,
      locale: widget.course.locale,
    );
    if (!mounted || request != _request) return;
    setState(() {
      _speaking = null;
      if (!played) _unavailable = phrase;
    });
  }

  @override
  void dispose() {
    if (_speaking != null) unawaited(Speech.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final unit = widget.layout.unit;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: InkColors.surface(context),
        title: Text(
          'Unit ${widget.layout.number} guidebook',
          style: text.headlineSmall,
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Row(
              children: [
                Expanded(child: Text(unit.title, style: text.headlineMedium)),
                const SizedBox(width: 8),
                const SendaFox(size: 92, pose: FoxPose.read),
              ],
            ),
            Text(unit.guide, style: text.bodyLarge),
            const SizedBox(height: 12),
            for (final lesson in unit.lessons) ...[
              const SizedBox(height: 16),
              Semantics(
                header: true,
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 22,
                      decoration: BoxDecoration(
                        color: widget.layout.color,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(lesson.title, style: text.headlineSmall),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              for (final phrase in lesson.items) _example(phrase),
            ],
          ],
        ),
      ),
    );
  }

  Widget _example(Phrase phrase) {
    final text = Theme.of(context).textTheme;
    final selected = _tip == phrase;
    final playing = _speaking == phrase;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: playing
                  ? 'Stop listening'
                  : 'Listen to ${phrase.target}',
              color: InkColors.blue,
              iconSize: 26,
              icon: Icon(
                playing ? Icons.stop_circle_rounded : Icons.volume_up_rounded,
              ),
              onPressed: () => _listen(phrase),
            ),
            Expanded(
              child: Semantics(
                button: true,
                expanded: selected,
                hint: selected ? 'Hide tip' : 'Show tip',
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => _tip = selected ? null : phrase),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 4,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(phrase.target, style: text.titleMedium),
                              Text(
                                phrase.english,
                                style: text.bodyMedium?.copyWith(
                                  color: InkColors.muted(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          selected
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          color: InkColors.muted(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (selected)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Text(phrase.tip, style: text.bodyLarge),
          ),
        if (_unavailable == phrase)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Semantics(
              liveRegion: true,
              child: Text(
                'Audio unavailable. Check that a ${widget.course.name} voice is installed.',
                style: text.bodySmall,
              ),
            ),
          ),
        Divider(height: 1, color: InkColors.line(context)),
      ],
    );
  }
}
