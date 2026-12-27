part of 'practice_screen.dart';

class _CollectionScreen extends StatefulWidget {
  const _CollectionScreen.words(this.state) : mistakes = false;
  const _CollectionScreen.mistakes(this.state) : mistakes = true;

  final LearningState state;
  final bool mistakes;

  @override
  State<_CollectionScreen> createState() => _CollectionScreenState();
}

enum _Order { course, alphabetical, review }

class _CollectionScreenState extends State<_CollectionScreen> with _Playback {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  bool _searching = false;
  _Order _order = _Order.course;

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _filter() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {});
  }

  void _leaveList() {
    FocusManager.instance.primaryFocus?.unfocus();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (_playing != null) setState(_stop);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) => _collection(),
  );

  Widget _collection() {
    final state = widget.state;
    final missed = state.mistakes;
    final learned = state.learnedWords;
    final starter = !widget.mistakes && learned.isEmpty;
    final due = state.dueItems.map((item) => item.id).toSet();
    final query = answerKey(_search.text);
    final items = widget.mistakes
        ? state.reviewItems.where((item) => missed.contains(item.id)).toList()
        : (starter ? state.currentLesson.items : learned)
              .where(
                (item) =>
                    query.isEmpty ||
                    answerKey(item.target).contains(query) ||
                    answerKey(item.english).contains(query),
              )
              .toList();
    if (_order == _Order.alphabetical) {
      items.sort((a, b) => answerKey(a.target).compareTo(answerKey(b.target)));
    } else if (_order == _Order.review && !starter) {
      final priority = {
        for (final (i, p) in state.reviewItems.indexed) p.id: i,
      };
      items.sort((a, b) => priority[a.id]!.compareTo(priority[b.id]!));
    }
    void flashcards() {
      _leaveList();
      unawaited(_push(context, _Flashcards(state.course, items)));
    }

    final compact =
        MediaQuery.textScalerOf(context).scale(16) > 20 ||
        MediaQuery.sizeOf(context).width < 320;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 48,
        leading: BackButton(color: InkColors.muted(context)),
        actions: [
          if (!widget.mistakes) ...[
            if (items.isNotEmpty)
              if (compact)
                IconButton(
                  tooltip: 'Flashcards',
                  onPressed: flashcards,
                  icon: const Icon(Icons.style_rounded),
                )
              else
                TextButton(
                  onPressed: flashcards,
                  child: const Text('FLASHCARDS'),
                ),
            IconButton(
              tooltip: _searching ? 'Close search' : 'Search words',
              icon: Icon(
                _searching ? Icons.close_rounded : Icons.search_rounded,
              ),
              onPressed: () {
                _searching = !_searching;
                _search.clear();
                _filter();
              },
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: widget.mistakes && items.isEmpty
            ? _EmptyMistakes(state)
            : Column(
                children: [
                  if (_searching) _searchField(),
                  Expanded(
                    child: ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.only(bottom: 24),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: items.length + 1,
                      itemBuilder: (context, index) {
                        if (index == 0) return _header(items, starter);
                        final item = items[index - 1];
                        return _row(
                          item,
                          first: index == 1,
                          last: index == items.length,
                          due: due.contains(item.id),
                        );
                      },
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _searchField() => Padding(
    padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
    child: TextField(
      autofocus: true,
      controller: _search,
      onChanged: (_) => _filter(),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Search words',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: _search.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.backspace_outlined),
                onPressed: () {
                  _search.clear();
                  _filter();
                },
              ),
      ),
    ),
  );

  Widget _header(List<Phrase> items, bool starter) {
    final state = widget.state;
    final text = Theme.of(context).textTheme;
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const SendaFox(size: 112, pose: FoxPose.think),
            Text('No matching words', style: text.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'Try searching in ${state.course.name} or English.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    void start() {
      _leaveList();
      final mode = widget.mistakes ? LessonMode.mistakes : LessonMode.words;
      if (starter || widget.mistakes || _order != _Order.course) {
        unawaited(_start(context, state, items, mode));
      } else {
        // Keep the list in course order, but practice due words first.
        final ids = items.map((item) => item.id).toSet();
        final words = state.reviewItems.where((item) => ids.contains(item.id));
        unawaited(_start(context, state, words.toList(), mode));
      }
    }

    final count = items.length;
    final noun = widget.mistakes ? 'mistake' : 'phrase';
    final label = starter && _search.text.isEmpty
        ? 'Starter set'
        : '$count $noun${count == 1 ? '' : 's'}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(14, widget.mistakes ? 0 : 6, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.mistakes
                          ? 'Review your recent mistakes'
                          : 'Practice your ${state.course.name} vocabulary',
                      style: text.headlineMedium?.copyWith(fontSize: 22),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SendaIcon(
                    widget.mistakes ? Glyph.mistake : Glyph.words,
                    size: 64,
                  ),
                ],
              ),
              SizedBox(height: widget.mistakes ? 8 : 12),
              _ReviewButton(onTap: start),
            ],
          ),
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: text.headlineSmall?.copyWith(fontSize: 18),
                  ),
                ),
                if (!widget.mistakes && items.length > 1)
                  PopupMenuButton<_Order>(
                    tooltip: 'Sort words',
                    initialValue: _order,
                    onSelected: (order) => setState(() => _order = order),
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: _Order.course,
                        child: Text('Course order'),
                      ),
                      const PopupMenuItem(
                        value: _Order.alphabetical,
                        child: Text('A to Z'),
                      ),
                      if (!starter)
                        const PopupMenuItem(
                          value: _Order.review,
                          child: Text('Review first'),
                        ),
                    ],
                    child: Container(
                      constraints: const BoxConstraints(
                        minHeight: 48,
                        minWidth: 56,
                      ),
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        'SORT',
                        style: text.labelLarge?.copyWith(
                          color: linkInk(context),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _row(
    Phrase item, {
    required bool first,
    required bool last,
    required bool due,
  }) {
    final text = Theme.of(context).textTheme;
    final line = BorderSide(color: InkColors.line(context), width: 2);
    const corner = Radius.circular(14);
    final phrase = Text(
      item.target,
      style: text.headlineSmall?.copyWith(fontSize: 18),
    );
    final translation = Text(
      item.english,
      style: text.bodySmall?.copyWith(color: InkColors.muted(context)),
    );
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14),
      padding: EdgeInsets.fromLTRB(widget.mistakes ? 20 : 0, 10, 12, 10),
      constraints: BoxConstraints(minHeight: widget.mistakes ? 80 : 68),
      decoration: BoxDecoration(
        border: Border(
          left: line,
          top: line,
          right: line,
          bottom: last ? line : BorderSide.none,
        ),
        borderRadius: BorderRadius.vertical(
          top: first ? corner : Radius.zero,
          bottom: last ? corner : Radius.zero,
        ),
      ),
      child: Row(
        children: [
          if (!widget.mistakes) _speaker(item, widget.state.course),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: widget.mistakes
                  ? [translation, const SizedBox(height: 8), phrase]
                  : [phrase, const SizedBox(height: 2), translation],
            ),
          ),
          if (due)
            const Padding(
              padding: EdgeInsetsDirectional.only(start: 8),
              child: Icon(
                Icons.circle,
                size: 8,
                color: InkColors.red,
                semanticLabel: 'Due for review',
              ),
            ),
        ],
      ),
    );
  }
}

class _EmptyMistakes extends StatelessWidget {
  const _EmptyMistakes(this.state);
  final LearningState state;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SendaFox(size: 152, pose: FoxPose.cheer),
          const SizedBox(height: 20),
          Text(
            'No mistakes to review',
            style: Theme.of(context).textTheme.headlineMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          const Text(
            'If you miss a phrase in a lesson or practice, you can try it again here.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ActionButton(
            label: 'Practice instead',
            color: InkColors.blue,
            onPressed: () {
              final review = state.reviewItems;
              unawaited(
                _start(
                  context,
                  state,
                  review.isEmpty ? state.currentLesson.items : review,
                  LessonMode.review,
                ),
              );
            },
          ),
        ],
      ),
    ),
  );
}

mixin _Playback<T extends StatefulWidget> on State<T> {
  Phrase? _playing;
  int _request = 0;

  void _stop() {
    if (_playing == null) return;
    _request++;
    _playing = null;
    unawaited(Speech.stop());
  }

  Future<void> _play(Phrase item, Course course) async {
    final id = ++_request;
    setState(() => _playing = item);
    final success = await Speech.speak(item.target, locale: course.locale);
    if (!mounted || id != _request) return;
    setState(() => _playing = null);
    if (!success && ModalRoute.of(context)?.isCurrent == true) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Couldn’t play audio. Check the offline ${course.name} voice in Android settings.',
            ),
          ),
        );
    }
  }

  Widget _speaker(Phrase item, Course course) {
    final playing = item == _playing;
    return IconButton(
      tooltip: playing ? 'Stop audio' : 'Play ${item.target}',
      icon: Icon(
        playing ? Icons.stop_circle_rounded : Icons.volume_up_rounded,
        size: 28,
      ),
      color: MediaQuery.highContrastOf(context)
          ? linkInk(context)
          : InkColors.blue,
      onPressed: () => playing ? setState(_stop) : _play(item, course),
    );
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }
}
