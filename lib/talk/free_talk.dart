import 'dart:async';

import 'package:flutter/material.dart';
import 'package:senda/app/system_bars.dart';
import 'package:senda/audio/speech.dart';
import 'package:senda/core/model.dart';

import 'hybrid_tutor.dart';
import 'open_ended_tutor.dart';

class FreeTalkScreen extends StatefulWidget {
  const FreeTalkScreen({super.key, required this.state, this.backend});

  final LearningState state;
  final OpenEndedTutorBackend? backend;

  @override
  State<FreeTalkScreen> createState() => _FreeTalkScreenState();
}

class _FreeTalkScreenState extends State<FreeTalkScreen>
    with WidgetsBindingObserver {
  late final _backend = widget.backend ?? HybridOpenEndedTutorBackend();
  final _draft = TextEditingController();
  final _history = <TalkTurn>[];
  TalkTopic? _topic;
  var _level = LearnerLevel.beginner;
  var _coach = true;
  var _busy = false;
  var _listening = false;
  var _speaking = false;
  var _audioId = 0;
  int? _earned;
  String? _notice;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_backend case HybridOpenEndedTutorBackend hybrid) {
      unawaited(
        hybrid.available.then((_) {
          if (mounted) setState(() {});
        }),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      setState(_stop);
    }
  }

  void _stop() {
    _audioId++;
    if (_listening || _speaking) unawaited(Speech.stop());
    _listening = _speaking = false;
    _notice = null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stop();
    _draft.dispose();
    super.dispose();
  }

  Future<void> _listen() async {
    if (_listening) {
      setState(_stop);
      return;
    }
    FocusScope.of(context).unfocus();
    final id = ++_audioId;
    setState(() {
      _notice = null;
      _listening = true;
      _speaking = false;
    });
    final result = await Speech.listen(locale: widget.state.course.locale);
    if (!mounted || id != _audioId) return;
    setState(() {
      _listening = false;
      if (result == null) {
        _notice = 'No speech detected. Try again or type a reply.';
      } else {
        _draft.text = '${_draft.text} $result'.trim();
      }
    });
  }

  Future<void> _play(String text) async {
    final id = ++_audioId;
    setState(() {
      _notice = null;
      _speaking = true;
      _listening = false;
    });
    final ok = await Speech.speak(text, locale: widget.state.course.locale);
    if (!mounted || id != _audioId) return;
    setState(() {
      _speaking = false;
      if (!ok) _notice = 'Audio unavailable. Follow the text instead.';
    });
  }

  Future<void> _send() async {
    final message = _draft.text.trim();
    if (_busy || message.isEmpty || _earned != null) return;
    setState(() {
      _stop();
      _busy = true;
    });
    try {
      final reply = await _backend.respond(
        history: List.unmodifiable(_history),
        topic: _topic!,
        level: _level,
        message: message,
      );
      if (!mounted) return;
      setState(() {
        _history.add((learner: message, tutor: reply));
        _draft.clear();
      });
    } catch (_) {
      if (mounted) {
        setState(() => _notice = 'Could not reply. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _finish() async {
    if (_busy || _history.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _stop();
      _busy = true;
    });
    final state = widget.state;
    final before = state.xp;
    if (_earned == null) {
      await state.completeFreeTalk(_history.length);
    } else {
      await state.refreshDay();
    }
    if (!mounted) return;
    setState(() {
      _earned ??= state.xp - before;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final topic = _topic;
    final recap = _earned != null;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(
          systemOverlayStyle: systemBarsFor(theme.brightness),
          title: Text(recap ? 'Recap' : 'Free Talk'),
          actions: [
            if (topic != null && !recap) ...[
              IconButton(
                tooltip: _coach ? 'Hide coaching' : 'Show coaching',
                onPressed: () => setState(() => _coach = !_coach),
                icon: Icon(_coach ? Icons.lightbulb : Icons.lightbulb_outline),
              ),
              TextButton(
                onPressed: _busy || _history.isEmpty ? null : _finish,
                child: const Text('End'),
              ),
            ],
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: topic == null
                  ? _picker(theme)
                  : _chat(topic, theme, recap),
            ),
          ),
        ),
      ),
    );
  }

  Widget _picker(ThemeData theme) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text('Choose a topic', style: theme.textTheme.headlineSmall),
      const SizedBox(height: 8),
      const Text(
        'Practice offline with a rule-based partner. Your conversation stays here until you leave.',
      ),
      const SizedBox(height: 16),
      SegmentedButton<LearnerLevel>(
        segments: const [
          ButtonSegment(value: LearnerLevel.beginner, label: Text('Beginner')),
          ButtonSegment(
            value: LearnerLevel.intermediate,
            label: Text('Intermediate'),
          ),
        ],
        selected: {_level},
        showSelectedIcon: false,
        onSelectionChanged: (value) => setState(() => _level = value.single),
      ),
      const SizedBox(height: 12),
      for (final topic in TalkTopic.values)
        Card(
          child: ListTile(
            title: Text(topic.label),
            subtitle: Text(topic.opening),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => setState(() => _topic = topic),
          ),
        ),
      const Text('Earn 2 XP per reply, up to 10 XP per session.'),
    ],
  );

  Widget _chat(TalkTopic topic, ThemeData theme, bool recap) {
    final latest = _history.lastOrNull?.tutor;
    return Column(
      children: [
        if (!recap)
          DecoratedBox(
            decoration: ShapeDecoration(
              color: theme.colorScheme.surfaceContainerHigh,
              shape: const StadiumBorder(),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              child: Text(
                _backend is HybridOpenEndedTutorBackend && _backend.onDevice
                    ? 'On-device AI'
                    : 'Offline Tutor',
                style: theme.textTheme.labelSmall,
              ),
            ),
          ),
        Expanded(
          child: ListView.builder(
            reverse: !recap,
            key: ValueKey(recap),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: _history.length + 1,
            itemBuilder: (context, index) {
              final position = recap ? index : _history.length - index;
              if (position == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(topic.label, style: theme.textTheme.titleMedium),
                    if (recap)
                      Text(
                        '${_history.length} ${_history.length == 1 ? "reply" : "replies"} · +$_earned XP',
                        style: theme.textTheme.headlineSmall,
                      ),
                    _bubble(topic.opening),
                  ],
                );
              }
              final turn = _history[position - 1];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _bubble(turn.learner, mine: true),
                  if (_coach && turn.tutor.note != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        turn.tutor.note!,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  _bubble(turn.tutor.text),
                ],
              );
            },
          ),
        ),
        if (_notice != null) Text(_notice!, textAlign: TextAlign.center),
        if (_busy) const LinearProgressIndicator(),
        if (recap) ...[
          if (widget.state.saveFailed) ...[
            const Text('Progress could not be saved.'),
            TextButton(
              onPressed: _busy ? null : _finish,
              child: const Text('Retry save'),
            ),
          ],
          FilledButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: const Text('Done'),
          ),
        ] else ...[
          if ((latest?.hints ?? topic.hints).isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  for (final hint in latest?.hints ?? topic.hints)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(
                        label: Text(hint),
                        onPressed: _busy
                            ? null
                            : () {
                                setState(_stop);
                                _draft.text = hint;
                              },
                      ),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                IconButton(
                  tooltip: _listening ? 'Stop listening' : 'Speak Spanish',
                  icon: Icon(_listening ? Icons.stop_circle : Icons.mic_none),
                  onPressed: _busy ? null : _listen,
                ),
                Expanded(
                  child: TextField(
                    controller: _draft,
                    enabled: !_busy,
                    onTap: () {
                      if (_listening) setState(_stop);
                    },
                    onSubmitted: (_) => _send(),
                    textInputAction: TextInputAction.send,
                    decoration: InputDecoration(
                      hintText: _listening ? 'Listening…' : 'Reply in Spanish',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Send reply',
                  onPressed: _busy ? null : _send,
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _bubble(String text, {bool mine = false}) {
    final colors = Theme.of(context).colorScheme;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(
          top: 6,
          bottom: 6,
          left: mine ? 36 : 0,
          right: mine ? 0 : 24,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: mine ? colors.primaryContainer : colors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                text,
                style: TextStyle(
                  color: mine ? colors.onPrimaryContainer : colors.onSurface,
                ),
              ),
            ),
            if (!mine)
              IconButton(
                tooltip: 'Hear Spanish',
                onPressed: _busy ? null : () => _play(text),
                icon: const Icon(Icons.volume_up_outlined),
              ),
          ],
        ),
      ),
    );
  }
}
