import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:senda/art/fox.dart';
import 'package:senda/art/icons.dart';
import 'package:senda/audio/speech.dart';
import 'package:senda/core/model.dart';
import 'package:senda/perf/perf.dart';
import 'package:senda/ui/kit.dart';
import 'package:senda/ui/src/depth_button.dart';
import 'package:senda/ui/src/foundation.dart' show nunito;

import 'answer.dart';
import 'lesson_session.dart';
import 'new_words.dart';

export 'lesson_session.dart' show LessonMode;

part 'exercise.dart';
part 'prompt_widgets.dart';
part 'feedback.dart';
part 'results.dart';

class LessonScreen extends StatefulWidget {
  const LessonScreen({
    super.key,
    required this.state,
    this.lesson,
    this.mode = LessonMode.normal,
    this.items,
  });

  final LearningState state;
  final Lesson? lesson;
  final LessonMode mode;
  final List<Phrase>? items;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

enum _Phase { learning, expired, saving, complete }

class _LessonScreenState extends State<LessonScreen> {
  late final Course _course = widget.state.course;
  late final Lesson? _lesson = switch (widget.mode) {
    LessonMode.normal || LessonMode.legendary =>
      widget.lesson ??
          (widget.items == null ? widget.state.currentLesson : null),
    _ => null,
  };
  late final List<Phrase> _items = _selectItems();
  late final _newWords = widget.mode == LessonMode.normal
      ? newWordsByItem(_course)
      : const <String, Map<int, NewWordHint>>{};
  late LessonSession _session;
  _Phase _phase = _Phase.learning;
  bool _confirming = false;
  bool _untimed = false;
  Timer? _clock;
  int _elapsed = 0;
  int _earned = 0;

  bool get _timed => widget.mode == LessonMode.timed && !_untimed;
  bool get _done => _phase == _Phase.complete || _items.isEmpty;

  List<Phrase> _selectItems() {
    final supplied = widget.items ?? widget.lesson?.items;
    if (_lesson != null) return supplied ?? _lesson.items;
    final state = widget.state;
    final review = state.reviewItems;
    final mistakes = state.mistakes;
    final pool =
        supplied ??
        switch (widget.mode) {
          LessonMode.mistakes => review.where((p) => mistakes.contains(p.id)),
          LessonMode.words => state.learnedWords,
          _ => review.isEmpty ? state.currentLesson.items : review,
        };
    // Short rounds keep large collections playable. The review queue is
    // already ordered by mistakes and due date.
    return pool.take(10).toList();
  }

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _session = LessonSession(
      _items,
      mode: widget.mode,
      pool: _course.lessons.expand((lesson) => lesson.items),
    );
    _phase = _Phase.learning;
    _elapsed = 0;
    _clock?.cancel();
    if (_items.isEmpty) return;
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (_phase != _Phase.learning ||
          (lifecycle != null && lifecycle != AppLifecycleState.resumed) ||
          _confirming ||
          _session.answer != null ||
          ModalRoute.isCurrentOf(context) != true) {
        return;
      }
      _elapsed++;
      if (_timed) {
        setState(() {
          if (_elapsed >= 60) {
            FocusManager.instance.primaryFocus?.unfocus();
            _phase = _Phase.expired;
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _exit() async {
    if (_confirming || _phase == _Phase.saving) return;
    _confirming = true;
    FocusManager.instance.primaryFocus?.unfocus();
    final leave = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _ExitSheet(),
    );
    if (!mounted) return;
    _confirming = false;
    if (leave == true) Navigator.of(context).pop();
  }

  void _check(String text) {
    if (_phase != _Phase.learning || _session.answer != null) return;
    final trace = Perf.start(PerfOp.lessonCheck);
    setState(() => _session.check(text));
    trace?.finish();
    if (_session.answer?.correct == true) {
      unawaited(HapticFeedback.lightImpact());
    } else {
      unawaited(HapticFeedback.mediumImpact());
    }
  }

  Future<void> _next() async {
    if (_phase != _Phase.learning || _session.answer == null) return;
    final trace = Perf.start(PerfOp.lessonNext);
    setState(_session.advance);
    trace?.finish();
    if (!_session.finished) return;

    // Lock the final transition synchronously, before storage or another tap.
    _phase = _Phase.saving;
    _clock?.cancel();
    final state = widget.state;
    final before = state.xp;
    final completion = Perf.start(PerfOp.lessonComplete);
    try {
      await state.complete(
        _lesson,
        correct: _session.correct,
        missed: _session.missed,
        xp: switch (widget.mode) {
          LessonMode.legendary => 40,
          LessonMode.normal => 15,
          LessonMode.timed when !_untimed => 20,
          _ => 10,
        },
        legendary: widget.mode == LessonMode.legendary,
      );
      if (!mounted) return;
      setState(() {
        _earned = state.xp - before;
        _phase = _Phase.complete;
      });
    } finally {
      completion?.finish(
        success: mounted && _phase == _Phase.complete && !state.saveFailed,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      canPop: _done,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_done) unawaited(_exit());
      },
      child: Scaffold(
        body: SafeArea(
          bottom: _session.answer == null,
          child: _items.isEmpty
              ? const _EmptyRound()
              : switch (_phase) {
                  _Phase.saving => const Center(
                    child: CircularProgressIndicator(),
                  ),
                  _Phase.complete => _Summary(
                    mode: widget.mode,
                    earned: _earned,
                    seconds: math.max(1, _elapsed),
                    accuracy: _session.accuracy,
                    streak: widget.state.streak,
                    saveFailed: widget.state.saveFailed,
                  ),
                  _Phase.learning || _Phase.expired => Stack(
                    children: [
                      Offstage(
                        offstage: _phase == _Phase.expired,
                        child: IgnorePointer(
                          ignoring: _phase == _Phase.expired,
                          child: ExcludeSemantics(
                            excluding: _phase == _Phase.expired,
                            child: Column(
                              children: [
                                _LessonHeader(
                                  progress: _session.progress,
                                  seconds: _timed ? 60 - _elapsed : null,
                                  onExit: _exit,
                                ),
                                Expanded(
                                  child: _ExerciseView(
                                    key: ObjectKey(_session.prompt),
                                    session: _session,
                                    course: _course,
                                    newWords:
                                        _newWords[_session.prompt.phrase.id] ??
                                        const {},
                                    sound: widget.state.sound,
                                    keyboard:
                                        MediaQuery.viewInsetsOf(
                                          context,
                                        ).bottom >
                                        0,
                                    suspended: _phase == _Phase.expired,
                                    onCheck: _check,
                                    onContinue: _next,
                                    onReplace: () =>
                                        setState(_session.replaceAudio),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (_phase == _Phase.expired)
                        _TimeUp(
                          solved: _session.solved,
                          total: _session.total,
                          onRepeat: () => setState(_start),
                          onResume: () => setState(() {
                            _untimed = true;
                            _phase = _Phase.learning;
                          }),
                          onExit: _exit,
                        ),
                    ],
                  ),
                },
        ),
      ),
    );
  }
}

class _LessonHeader extends StatelessWidget {
  const _LessonHeader({
    required this.progress,
    required this.seconds,
    required this.onExit,
  });

  final double progress;
  final int? seconds;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 11.5, 16, 10),
    child: Row(
      children: [
        IconButton(
          tooltip: 'Exit lesson',
          icon: const Icon(Icons.close_rounded),
          color: InkColors.muted(context),
          iconSize: 26,
          onPressed: onExit,
        ),
        const SizedBox(width: 6),
        Expanded(child: LessonProgress(progress: progress)),
        const SizedBox(width: 16),
        if (seconds case final remaining?) ...[
          const SendaIcon(Glyph.timer, size: 24),
          const SizedBox(width: 4),
          Text(
            _duration(remaining),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: remaining <= 10 ? InkColors.red : null,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ] else
          Semantics(
            label: 'Unlimited attempts',
            child: const EnergyBadge(width: 52),
          ),
      ],
    ),
  );
}

String _duration(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
