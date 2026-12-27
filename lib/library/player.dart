import 'dart:async';
import 'dart:ui' show LocaleStringAttribute;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show AttributedString;
import 'package:senda/art/fox.dart';
import 'package:senda/art/icons.dart';
import 'package:senda/audio/speech.dart';
import 'package:senda/core/model.dart';
import 'package:senda/ui/kit.dart';

import 'episode.dart';
import 'illustrations.dart';

part 'reading.dart';
part 'comprehension.dart';

class EpisodePlayer extends StatefulWidget {
  const EpisodePlayer({super.key, required this.episode, required this.state});

  final Episode episode;
  final LearningState state;

  @override
  State<EpisodePlayer> createState() => _EpisodePlayerState();
}

class _EpisodePlayerState extends State<EpisodePlayer>
    with WidgetsBindingObserver {
  final _scroll = ScrollController();
  final _active = GlobalKey();
  final _quiz = GlobalKey();
  final _feedback = GlobalKey();
  final _translated = <int>{};
  int _index = 0;
  int _correct = 0;
  int? _choice;
  bool _asking = false;
  bool _checked = false;
  bool _transcript = false;
  bool _slow = false;
  bool _heardLast = false;
  bool _saving = false;
  int? _earned;

  late bool _muted = !widget.state.sound;
  bool _unavailable = false;
  int? _playing;
  int _operation = 0;

  Episode get _episode => widget.episode;
  EpisodeLine get _line => _episode.lines[_index];
  bool get _last => _index == _episode.lines.length - 1;
  bool get _silent => _muted || _unavailable;
  bool get _hideLines => _episode.isRadio && !_silent && !_transcript;
  double get _rate => _slow ? .7 : 1;
  bool get _listening =>
      _episode.isRadio && !_silent && !_asking && !_heardLast;
  bool get _checking => _asking && !_checked;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reveal(_active);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          _operation == 0 &&
          ModalRoute.isCurrentOf(context) == true) {
        _startLine();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) setState(_stop);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stop();
    _scroll.dispose();
    super.dispose();
  }

  void _stop() {
    _operation++;
    if (_playing != null) unawaited(Speech.stop());
    _playing = null;
  }

  void _startLine() => _play(_index, rate: _rate, follow: _listening);

  void _changeSpeed() {
    setState(() => _slow = !_slow);
    // Changing the rate while paused should not resume the broadcast.
    if (!_listening || _playing != null) _startLine();
  }

  // A cancelled platform request can finish after a new line, pause or pop.
  // Only the active radio request is allowed to move the playhead.
  Future<void> _play(int index, {double rate = 1, bool follow = false}) async {
    if (_silent || _saving || _earned != null) return;
    final operation = ++_operation;
    setState(() => _playing = index);
    final played = await Speech.speak(
      _episode.lines[index].text,
      locale: widget.state.course.locale,
      rate: rate,
    );
    if (!mounted || operation != _operation) return;
    setState(() {
      _playing = null;
      _unavailable = !played;
    });
    if (!played) {
      _reveal(_active);
      return;
    }
    if (!follow || ModalRoute.isCurrentOf(context) != true) return;
    if (_last && _line.question == null) {
      setState(() => _heardLast = true);
    } else {
      _advance();
    }
  }

  void _toggleSound() {
    setState(() {
      _stop();
      _muted = !_silent;
      _unavailable = false;
    });
    if (_muted) {
      _reveal(_active);
    } else {
      _startLine();
    }
  }

  void _toggleTranscript() {
    setState(() {
      _stop();
      _transcript = !_transcript;
    });
    if (!_transcript && _asking) {
      _reveal(_checked ? _feedback : _quiz);
    } else {
      _reveal(_active);
    }
  }

  void _translate(int index) {
    setState(() {
      if (!_translated.add(index)) {
        _translated.remove(index);
      } else if (_listening) {
        // Hold this caption while the learner reads the translation.
        _stop();
      }
    });
    if (index == _index && _translated.contains(index)) _reveal(_active);
  }

  void _reveal(GlobalKey target) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final anchor = target.currentContext;
      if (!mounted || anchor == null || !_scroll.hasClients) return;
      final tall = anchor.size!.height > _scroll.position.viewportDimension;
      final reduceMotion =
          MediaQuery.disableAnimationsOf(context) ||
          MediaQuery.accessibleNavigationOf(context);
      unawaited(
        Scrollable.ensureVisible(
          anchor,
          alignmentPolicy: tall
              ? ScrollPositionAlignmentPolicy.explicit
              : ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 240),
          curve: Curves.easeOut,
        ),
      );
    });
  }

  void _advance() {
    if (_saving || _earned != null) return;
    _stop();
    if (_checking) {
      if (_choice == null) return;
      setState(() {
        _checked = true;
        if (_choice == _line.question!.answer) _correct++;
      });
      _reveal(_feedback);
    } else if (!_asking && _line.question != null) {
      setState(() => _asking = true);
      _reveal(_quiz);
    } else if (_last) {
      unawaited(_finish());
    } else {
      setState(() {
        _index++;
        _choice = null;
        _asking = _checked = false;
      });
      _reveal(_active);
      _startLine();
    }
  }

  Future<void> _finish() async {
    setState(() => _saving = true);
    final state = widget.state;
    final alreadyEarned = state.completedRoleplays.contains(
      _episode.progressId,
    );
    await state.completeRoleplay(_episode.progressId, xp: Episode.xp);
    if (!mounted) return;
    setState(() {
      _earned = alreadyEarned ? 0 : Episode.xp;
      _saving = false;
    });
  }

  void _repeat() {
    setState(() {
      _index = _correct = 0;
      _choice = _earned = null;
      _asking = _checked = _heardLast = _transcript = false;
      _translated.clear();
    });
    _reveal(_active);
    _startLine();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      onPopInvokedWithResult: (popped, _) {
        if (popped) _stop();
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: _earned != null
                  ? _Results(
                      episode: _episode,
                      earned: _earned!,
                      correct: _correct,
                      saveFailed: widget.state.saveFailed,
                      onRepeat: _repeat,
                    )
                  : Column(
                      children: [
                        _topBar(context),
                        const Divider(),
                        Expanded(child: _content(context)),
                        _controls(context),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    final total = _episode.lines.length;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
      child: Row(
        children: [
          IconButton(
            tooltip: _episode.isRadio ? 'Close radio' : 'Close story',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded, size: 30),
            color: InkColors.muted(context),
          ),
          Expanded(
            child: Semantics(
              label: 'Line ${_index + 1} of $total',
              excludeSemantics: true,
              child: Row(
                children: [
                  Expanded(
                    child: LessonProgress(progress: (_index + 1) / total),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${_index + 1}/$total',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            onPressed: _toggleSound,
            tooltip: _unavailable
                ? 'Retry audio'
                : _muted
                ? 'Turn on sound'
                : 'Mute audio',
            icon: Icon(
              _silent ? Icons.volume_off_rounded : Icons.volume_up_rounded,
            ),
            color: MediaQuery.highContrastOf(context)
                ? InkColors.text(context)
                : InkColors.blue,
          ),
        ],
      ),
    );
  }

  Widget _content(BuildContext context) {
    final radio = _episode.isRadio;
    final first = radio && !_transcript ? _index : 0;
    final text = Theme.of(context).textTheme;
    final content = SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _EpisodeHeading(
            episode: _episode,
            showStudio: !_transcript && !_asking,
            playing: _playing != null,
          ),
          if (_transcript)
            Text(
              'Transcript',
              textAlign: TextAlign.center,
              style: text.titleMedium,
            ),
          if (_hideLines && !_asking) ...[
            const SizedBox(height: 12),
            Text(
              _line.speaker,
              style: text.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'The audio pauses for questions.',
              style: text.bodyMedium?.copyWith(color: InkColors.muted(context)),
              textAlign: TextAlign.center,
            ),
          ] else if (!_asking && (_index == 0 || _transcript)) ...[
            const SizedBox(height: 6),
            Text(
              'Tap a line for English',
              style: text.bodySmall?.copyWith(color: InkColors.muted(context)),
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: 16),
          if (!_hideLines)
            for (var i = first; i <= _index; i++)
              _Turn(
                key: i == _index ? _active : ValueKey(i),
                line: _episode.lines[i],
                number: i + 1,
                speaker: _episode.speakers.indexOf(_episode.lines[i].speaker),
                translated: _translated.contains(i),
                playing: _playing == i,
                showAudio: !_silent && (!radio || i < _index),
                onReplay: () => _playing == i ? setState(_stop) : _play(i),
                onSlow: () => _play(i, rate: .7),
                onTranslate: () => _translate(i),
              ),
          if (_asking) ...[
            _Question(
              key: _quiz,
              question: _line.question!,
              selection: _choice,
              onSelect: _checked
                  ? null
                  : (choice) => setState(() => _choice = choice),
            ),
            if (_checked)
              _Explanation(
                key: _feedback,
                question: _line.question!,
                correct: _choice == _line.question!.answer,
              ),
          ],
        ],
      ),
    );
    return _hideLines && !_asking ? Center(child: content) : content;
  }

  Widget _controls(BuildContext context) {
    final pauseReplay = !_listening && _playing == _index;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_silent)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  _unavailable
                      ? 'Audio unavailable. Read along or retry.'
                      : 'Sound off · Read at your own pace',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
          if (_episode.isRadio)
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: _toggleTranscript,
                    icon: const Icon(Icons.notes_rounded),
                    label: Text(_transcript ? 'Hide transcript' : 'Transcript'),
                  ),
                ),
                if (!_silent) ...[
                  IconButton(
                    tooltip: pauseReplay ? 'Pause replay' : 'Replay line',
                    onPressed: pauseReplay
                        ? () => setState(_stop)
                        : () => _play(_index, rate: _rate),
                    icon: Icon(
                      pauseReplay ? Icons.pause_rounded : Icons.replay_rounded,
                    ),
                  ),
                  Tooltip(
                    message: _slow ? 'Play at normal speed' : 'Play slowly',
                    child: TextButton(
                      onPressed: _changeSpeed,
                      child: Text(_slow ? '0.7×' : '1×'),
                    ),
                  ),
                ],
              ],
            ),
          const SizedBox(height: 4),
          _primaryAction(),
        ],
      ),
    );
  }

  Widget _primaryAction() {
    if (_listening) {
      final playing = _playing != null;
      return ActionButton(
        label: playing ? 'Pause' : 'Play',
        leading: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
        onPressed: playing ? () => setState(_stop) : _startLine,
      );
    }
    if (_checking) {
      return ActionButton(
        label: 'Check',
        onPressed: _choice == null ? null : _advance,
      );
    }
    final finish = _last && (_checked || _line.question == null);
    final wrong = _checked && _choice != _line.question!.answer;
    return ActionButton(
      label: finish ? 'Finish' : 'Continue',
      color: wrong ? InkColors.red : null,
      onPressed: _saving ? null : _advance,
    );
  }
}
