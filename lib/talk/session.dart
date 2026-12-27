import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:senda/app/system_bars.dart';
import 'package:senda/art/fox.dart';
import 'package:senda/audio/speech.dart';
import 'package:senda/core/model.dart';
import 'package:senda/ui/kit.dart';

import 'call_stage.dart';
import 'dialogue.dart';
import 'help_sheet.dart';
import 'transcript.dart';

enum _Audio { idle, speaking, listening }

class ConversationScreen extends StatefulWidget {
  const ConversationScreen({
    super.key,
    required this.scene,
    required this.state,
    required this.startInCall,
    this.openRecap = false,
  }) : assert(!openRecap || !startInCall);

  final Scene scene;
  final LearningState state;
  final bool startInCall;
  final bool openRecap;

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen>
    with WidgetsBindingObserver {
  late final _dialogue = Dialogue(widget.scene);
  late final _course = widget.state.course;
  late bool _call = widget.startInCall;
  late bool _usedCall = widget.startInCall;
  late bool _recap = widget.openRecap;
  late bool _muted = !widget.state.sound;
  final _draft = TextEditingController();
  final _chat = ScrollController();
  bool _typing = false;
  bool _captions = true;
  bool _review = false;
  bool _saving = false;
  bool _awarded = false;
  int _earned = 0;
  String? _notice;
  _Audio _audio = _Audio.idle;
  int _operation = 0;

  bool get _listening => _audio == _Audio.listening;
  bool get _hasReplies =>
      _dialogue.completed > 0 || _dialogue.current.attempts.isNotEmpty;
  String get _prompt => _dialogue.current.turn.prompt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_call && !_muted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_play(_prompt));
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      setState(_stop);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stop();
    _draft.dispose();
    _chat.dispose();
    super.dispose();
  }

  // A stopped operation can still deliver a late result from the platform.
  void _stop() {
    _operation++;
    if (_audio != _Audio.idle) unawaited(Speech.stop());
    _audio = _Audio.idle;
    _notice = null;
  }

  Future<void> _play(String text, {double rate = 1}) =>
      _playLines([text], rate: rate);

  Future<void> _playLines(List<String> lines, {double rate = 1}) async {
    final id = ++_operation;
    setState(() {
      _audio = _Audio.speaking;
      _notice = null;
    });
    var played = true;
    for (final text in lines) {
      played = await Speech.speak(text, locale: _course.locale, rate: rate);
      if (!mounted || id != _operation) return;
      if (!played) break;
    }
    setState(() {
      _audio = _Audio.idle;
      if (!played) {
        _captions = true;
        _notice = 'Audio unavailable. Follow the text instead.';
      }
    });
  }

  Future<void> _listen() async {
    if (_listening) {
      setState(_stop);
      return;
    }
    FocusScope.of(context).unfocus();
    final id = ++_operation;
    setState(() {
      _audio = _Audio.listening;
      _notice = null;
    });
    final result = await Speech.listen(locale: _course.locale);
    if (!mounted || id != _operation) return;
    if (result == null) {
      setState(() {
        _audio = _Audio.idle;
        _notice = 'No speech detected. Try again or type a reply.';
      });
    } else {
      _submit(result);
    }
  }

  void _submit(String input) {
    if (_review ||
        _recap ||
        _saving ||
        widget.state.course.code != _course.code) {
      return;
    }
    final reply = _dialogue.submit(input);
    if (reply == null) return;
    _draft.clear();
    setState(_stop);
    if (_dialogue.finished) {
      FocusScope.of(context).unfocus();
      setState(() {
        _saving = true;
        _review = true;
      });
      unawaited(_saveRoleplay());
      return;
    }
    if (_chat.hasClients) _chat.jumpTo(0);
    if (_call && !_muted) {
      unawaited(_play(_prompt, rate: reply.accepted ? 1 : .78));
    }
  }

  void _retry({required bool call}) {
    setState(() {
      _stop();
      _recap = false;
      _usedCall = _call = call;
    });
    if (call && !_muted) unawaited(_play(_prompt));
  }

  Future<void> _saveRoleplay() async {
    if (_awarded) return;
    _awarded = true;
    final before = widget.state.xp;
    await widget.state.completeRoleplay(
      widget.scene.id,
      recap: _dialogue.recap(call: _usedCall),
    );
    if (!mounted) return;
    setState(() {
      _earned = widget.state.xp - before;
      _saving = false;
    });
  }

  Future<void> _retrySave() async {
    if (_saving) return;
    setState(() => _saving = true);
    await widget.state.refreshDay();
    if (!mounted) return;
    setState(() => _saving = false);
  }

  void _end() {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    setState(_stop);
    if (!_hasReplies || _review) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _review = true);
  }

  void _toggleSound() {
    setState(() {
      _stop();
      _muted = !_muted;
      if (_muted) _captions = true;
    });
    if (!_muted) unawaited(_play(_prompt));
  }

  Future<void> _help({bool suggestions = false}) async {
    FocusScope.of(context).unfocus();
    setState(_stop);
    _dialogue.requestHelp();
    final reply = await showModalBottomSheet<String>(
      context: context,
      routeSettings: RouteSettings(arguments: ModalRoute.of(context)),
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => HelpSheet(
        dialogue: _dialogue,
        showReplies: suggestions,
        onPlay: _play,
      ),
    );
    if (!mounted) return;
    setState(_stop);
    if (reply != null) _submit(reply);
  }

  Future<void> _recent() async {
    FocusScope.of(context).unfocus();
    setState(_stop);
    final openChat = await showModalBottomSheet<bool>(
      context: context,
      routeSettings: RouteSettings(arguments: ModalRoute.of(context)),
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: .82,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Row(
                children: [
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      'Recent turns',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  CloseButton(onPressed: Navigator.of(context).pop),
                ],
              ),
              Expanded(
                child: Transcript(
                  dialogue: _dialogue,
                  review: true,
                  onReplay: _play,
                ),
              ),
              TextButton.icon(
                onPressed: () => Navigator.of(context).pop(true),
                icon: const Icon(Icons.chat_bubble_outline_rounded),
                label: const Text('Continue in chat'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      _stop();
      if (openChat == true) {
        _call = false;
        _typing = false;
      }
    });
  }

  FoxPose get _pose => switch (_audio) {
    _Audio.listening => FoxPose.listen,
    _Audio.speaking => FoxPose.speak,
    _Audio.idle when _dialogue.current.attempts.isNotEmpty => FoxPose.think,
    _Audio.idle when _typing => FoxPose.read,
    _Audio.idle when _dialogue.completed > 0 => FoxPose.cheer,
    _Audio.idle => FoxPose.wave,
  };

  @override
  Widget build(BuildContext context) {
    final call = _call && !_review;
    final page = Scaffold(
      backgroundColor: call ? callBarColor : null,
      appBar: call
          ? null
          : _recap
          ? _recapHeader()
          : _header(),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) => Column(
            children: [
              if (!call && !_review && !_recap) _progress(),
              Expanded(
                child: _recap
                    ? ListenableBuilder(
                        listenable: widget.state,
                        builder: (context, _) => ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 600),
                          child: RecapTranscript(
                            scene: widget.scene,
                            recap: widget.scene.recapFrom(
                              widget.state.roleplayRecaps,
                            ),
                            onReplay: _play,
                          ),
                        ),
                      )
                    : _conversation(call),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: bounds.maxHeight * .55),
                child: SingleChildScrollView(
                  reverse: true,
                  child: _controls(call),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return PopScope(
      canPop: !_saving && (_review || !_hasReplies),
      onPopInvokedWithResult: (popped, _) {
        if (popped) {
          _stop();
        } else if (!_saving) {
          _end();
        }
      },
      child: call
          ? AnnotatedRegion<SystemUiOverlayStyle>(
              value: systemBarsFor(Brightness.dark),
              child: page,
            )
          : page,
    );
  }

  AppBar _recapHeader() {
    final playing = _audio == _Audio.speaking;
    return AppBar(
      leading: const BackButton(),
      title: const Text('Recap'),
      actions: [
        IconButton(
          tooltip: playing ? 'Stop playback' : 'Play conversation',
          icon: Icon(
            playing
                ? Icons.stop_circle_outlined
                : Icons.play_circle_outline_rounded,
          ),
          onPressed: () {
            if (playing) {
              setState(_stop);
              return;
            }
            final scene = widget.scene;
            final recap = scene.recapFrom(widget.state.roleplayRecaps);
            unawaited(
              _playLines([
                for (final (index, turn) in scene.turns.indexed) ...[
                  turn.prompt,
                  turn.replyFor(recap?.turns[index]),
                ],
              ]),
            );
          },
        ),
      ],
    );
  }

  AppBar _header() => AppBar(
    leading: IconButton(
      tooltip: _review ? 'Done' : 'End roleplay',
      onPressed: _saving ? null : _end,
      icon: const Icon(Icons.close_rounded),
    ),
    title: Text(_review ? 'Transcript' : widget.scene.title),
    actions: [
      if (!_review)
        IconButton(
          tooltip: 'Switch to call',
          icon: const Icon(Icons.call_rounded),
          onPressed: () {
            FocusScope.of(context).unfocus();
            setState(() {
              _stop();
              _call = true;
              _usedCall = true;
              _typing = _draft.text.isNotEmpty;
            });
            if (!_muted) unawaited(_play(_prompt));
          },
        ),
    ],
  );

  Widget _progress() {
    final total = widget.scene.turns.length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: LessonProgress(progress: _dialogue.completed / total),
          ),
          const SizedBox(width: 12),
          Text(
            '${_dialogue.completed}/$total',
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ],
      ),
    );
  }

  Widget _conversation(bool call) => call
      ? CallStage(
          dialogue: _dialogue,
          pose: _pose,
          muted: _muted,
          captions: _captions,
          onEnd: _end,
          onToggleSound: _toggleSound,
          onRecent: _recent,
          onHelp: _help,
          onReplay: () => _play(_prompt),
        )
      : Transcript(
          key: ValueKey(_review),
          dialogue: _dialogue,
          review: _review,
          onReplay: _play,
          scrollController: _review ? null : _chat,
          summary: _review
              ? ListenableBuilder(
                  listenable: widget.state,
                  builder: (context, _) => ConversationSummary(
                    dialogue: _dialogue,
                    earned: _earned,
                    alreadyCompleted: widget.state.completedRoleplays.contains(
                      widget.scene.id,
                    ),
                    saving: _saving,
                    saveFailed: widget.state.saveFailed,
                  ),
                )
              : null,
        );

  Widget _controls(bool call) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
    child: Column(
      children: [
        if (_notice != null)
          Semantics(
            liveRegion: true,
            child: Text(
              _notice!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: call ? Colors.white : InkColors.text(context),
              ),
            ),
          ),
        if (_recap)
          _retryButtons()
        else if (_review) ...[
          if (!_dialogue.finished)
            TextButton(
              onPressed: () => setState(() {
                _stop();
                _review = false;
              }),
              child: const Text('Resume practice'),
            ),
          ListenableBuilder(
            listenable: widget.state,
            builder: (context, _) {
              final showRetry =
                  !_saving && _dialogue.finished && widget.state.saveFailed;
              return Column(
                children: [
                  if (showRetry) ...[
                    const Text(
                      'Progress is in memory. Saving to this device failed.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    ActionButton(
                      label: 'Retry save',
                      color: InkColors.blue,
                      onPressed: _retrySave,
                    ),
                    const SizedBox(height: 8),
                  ],
                  ActionButton(
                    label: _saving ? 'Saving…' : 'Done',
                    onPressed: _saving ? null : _end,
                  ),
                ],
              );
            },
          ),
        ] else ...[
          _tools(),
          if (_call && !_typing) _callBar() else _composer(),
        ],
      ],
    ),
  );

  Widget _retryButtons() {
    final chat = ActionButton(
      label: 'Chat again',
      outlined: true,
      onPressed: () => _retry(call: false),
    );
    final call = ActionButton(
      label: 'Call again',
      outlined: true,
      onPressed: () => _retry(call: true),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 568),
      child: MediaQuery.textScalerOf(context).scale(16) > 19
          ? Column(children: [chat, const SizedBox(height: 8), call])
          : Row(
              children: [
                Expanded(child: chat),
                const SizedBox(width: 8),
                Expanded(child: call),
              ],
            ),
    );
  }

  Widget _tools() {
    final large = MediaQuery.textScalerOf(context).scale(16) > 19;
    final color = _call ? const Color(0xFF91DEFF) : null;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: color),
          onPressed: () => _help(),
          icon: const Icon(Icons.lightbulb_outline_rounded, size: 20),
          label: const Text('Hint'),
        ),
        if (!large)
          Flexible(
            child: TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: color),
              onPressed: () => _help(suggestions: true),
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
              label: const Text('Replies'),
            ),
          )
        else
          IconButton(
            tooltip: 'Replies',
            color: color,
            onPressed: () => _help(suggestions: true),
            icon: const Icon(Icons.chat_bubble_outline_rounded),
          ),
        IconButton(
          tooltip: 'Play slowly',
          color: color,
          onPressed: () => _play(_prompt, rate: .72),
          icon: const Icon(Icons.slow_motion_video_rounded),
        ),
      ],
    );
  }

  Widget _callBar() {
    return Row(
      children: [
        IconButton(
          tooltip: 'Type a reply',
          color: Colors.white,
          onPressed: () => setState(() {
            _stop();
            _typing = true;
          }),
          icon: const Icon(Icons.keyboard_rounded),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ActionButton(
            label: _listening ? 'Listening…' : 'Tap to speak',
            leading: Icon(_listening ? Icons.stop_rounded : Icons.mic_rounded),
            color: _listening ? InkColors.yellow : InkColors.blue,
            onPressed: _listen,
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: _captions ? 'Hide captions' : 'Show captions',
          onPressed: () => setState(() => _captions = !_captions),
          color: _captions ? const Color(0xFF79DBFF) : Colors.white,
          icon: Icon(
            _captions
                ? Icons.closed_caption_rounded
                : Icons.closed_caption_off_rounded,
          ),
        ),
      ],
    );
  }

  Widget _composer() => Row(
    children: [
      IconButton(
        tooltip: _call
            ? 'Back to voice'
            : _listening
            ? 'Stop listening'
            : 'Speak a reply',
        onPressed: _call
            ? () {
                FocusScope.of(context).unfocus();
                setState(() => _typing = false);
              }
            : _listen,
        color: _call ? Colors.white : null,
        icon: Icon(_listening ? Icons.stop_circle_rounded : Icons.mic_rounded),
      ),
      Expanded(
        child: TextField(
          controller: _draft,
          enabled: !_listening,
          autofocus: _call,
          maxLength: 320,
          maxLines: 2,
          minLines: 1,
          textInputAction: TextInputAction.send,
          onSubmitted: _submit,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            counterText: '',
            filled: true,
            fillColor: InkColors.surface(context),
            hintText: _listening
                ? 'Listening…'
                : MediaQuery.textScalerOf(context).scale(16) > 22
                ? 'Reply'
                : 'Reply in ${_course.name}',
          ),
        ),
      ),
      ValueListenableBuilder(
        valueListenable: _draft,
        builder: (context, value, _) => IconButton(
          tooltip: 'Send reply',
          color: _call ? Colors.white : null,
          onPressed: value.text.trim().isEmpty || _listening
              ? null
              : () => _submit(value.text),
          icon: const Icon(Icons.send_rounded),
        ),
      ),
    ],
  );
}
