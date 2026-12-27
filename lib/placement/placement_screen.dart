import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../art/fox.dart';
import '../art/icons.dart';
import '../core/model.dart';
import '../ui/kit.dart';
import 'placement_session.dart';

part 'placement_content.dart';

String _unitLabel(int index) {
  const size = Course.unitsPerSection;
  final unit = 'Unit ${index % size + 1}';
  return index < size ? unit : 'Section ${index ~/ size + 1}, $unit';
}

/// Push as an int route. Only accepting the recommendation returns a unit.
/// The caller owns any changes to the learning path.
class PlacementScreen extends StatefulWidget {
  const PlacementScreen({super.key, required this.state, this.targetUnit});

  final LearningState state;
  final int? targetUnit;

  @override
  State<PlacementScreen> createState() => _PlacementScreenState();
}

enum _Exit { restart, leave }

class _PlacementScreenState extends State<PlacementScreen> {
  late PlacementSession _session = _newSession();
  bool _started = false;
  bool _confirming = false;
  bool _leaving = false;
  String? _selected;

  PlacementSession _newSession() =>
      PlacementSession(widget.state.course, targetUnit: widget.targetUnit);

  bool get _active => _started && _session.available && !_session.finished;
  bool get _checkpoint => widget.targetUnit != null;

  @override
  void didUpdateWidget(PlacementScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.targetUnit != oldWidget.targetUnit ||
        widget.state.course != oldWidget.state.course) {
      _session = _newSession();
      _started = false;
      _selected = null;
    }
  }

  void _restart() {
    setState(() {
      _selected = null;
      _session = _newSession();
      _started = true;
    });
  }

  void _leave([int? unit]) {
    if (_leaving || ModalRoute.isCurrentOf(context) == false) return;
    _leaving = true;
    Navigator.of(context).pop<int>(unit);
  }

  Future<void> _exit() async {
    if (_confirming || _leaving) return;
    if (!_active) return _leave();
    _confirming = true;
    final decision = await showModalBottomSheet<_Exit>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              const _Heading('Leave this check?'),
              const Text(
                'Your answers will be cleared. Your course will stay as it is.',
                textAlign: TextAlign.center,
              ),
              ActionButton(
                label: 'Keep going',
                onPressed: () => Navigator.pop(context),
              ),
              ActionButton(
                label: 'Start over',
                outlined: true,
                onPressed: () => Navigator.pop(context, _Exit.restart),
              ),
              ActionButton(
                label: 'Exit',
                outlined: true,
                color: InkColors.red,
                onPressed: () => Navigator.pop(context, _Exit.leave),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    _confirming = false;
    if (decision == _Exit.restart) _restart();
    if (decision == _Exit.leave) _leave();
  }

  void _check(String? choice) {
    if (!_active || _session.answer != null) return;
    setState(() {
      _selected = choice;
      _session.check(choice);
    });
  }

  void _next() {
    if (!_active || _session.answer == null) return;
    setState(() {
      _session.advance();
      _selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: !_active,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) unawaited(_exit());
      },
      child: FocusScope(
        autofocus: true,
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.escape) {
            unawaited(_exit());
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: Scaffold(
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  children: [
                    _header(context),
                    Expanded(
                      child: KeyedSubtree(
                        // Give each prompt and explanation a fresh scroll position.
                        key: ValueKey((
                          _session,
                          _started,
                          _session.answered,
                          _session.answer,
                        )),
                        child: _step(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final session = _session;
    final number = session.answered + (session.answer == null ? 1 : 0);
    final total = session.lastAnswer ? session.answered : session.total;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 4, 16, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: _checkpoint ? 'Exit checkpoint' : 'Exit placement',
            icon: const Icon(Icons.close_rounded, size: 28),
            color: InkColors.muted(context),
            onPressed: _exit,
          ),
          if (_active) ...[
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                label: 'Question $number of $total',
                excludeSemantics: true,
                child: LessonProgress(progress: session.answered / total),
              ),
            ),
            const SizedBox(width: 12),
            ExcludeSemantics(
              child: Text('$number / $total', style: text.titleSmall),
            ),
          ] else ...[
            Expanded(
              child: Text(
                _checkpoint ? 'Unit checkpoint' : 'Spanish placement',
                textAlign: TextAlign.center,
                style: text.titleMedium,
              ),
            ),
            const CourseFlag('es', size: 32),
          ],
        ],
      ),
    );
  }

  Widget _step() {
    final session = _session;
    final decline = ActionButton(
      label: 'Not now',
      outlined: true,
      onPressed: _leave,
    );
    if (!session.available) {
      return _Step(
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            SendaFox(pose: FoxPose.read),
            _Heading('This check is unavailable'),
            Text(
              'You can still learn from your current unit.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [ActionButton(label: 'Go back', onPressed: _leave)],
      );
    }
    if (session.finished) {
      final unit = session.recommendedUnit;
      final jump = _checkpoint && session.answered > 0;
      return _Step(
        content: _Result(session),
        actions: [
          if (unit != null)
            ActionButton(
              label: jump
                  ? 'Jump to ${_unitLabel(unit)}'
                  : 'Start at ${_unitLabel(unit)}',
              onPressed: () => _leave(unit),
            ),
          if (session.answered > 0 && unit == null)
            ActionButton(label: 'Start over', onPressed: _restart),
          decline,
          if (session.answered > 0 && unit != null)
            _TextAction('Start over', _restart),
        ],
      );
    }
    if (!_started) {
      return _Step(
        content: _Intro(session),
        actions: [
          ActionButton(
            label: _checkpoint ? 'Start checkpoint' : 'Start placement',
            onPressed: () => setState(() => _started = true),
          ),
          decline,
        ],
      );
    }
    if (session.answer != null) {
      return _Step(
        content: _Feedback(session, _selected),
        actions: [
          ActionButton(
            label: session.lastAnswer ? 'See result' : 'Continue',
            onPressed: _next,
          ),
        ],
      );
    }
    return _Step(
      content: _Question(
        session.question,
        _selected,
        (choice) => setState(() => _selected = choice),
      ),
      actions: [
        _TextAction('I’m not sure', () => _check(null)),
        ActionButton(
          label: 'Check',
          onPressed: _selected == null ? null : () => _check(_selected),
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.content, required this.actions});

  final Widget content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      primary: false,
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Center(
                    child: SizedBox(width: double.infinity, child: content),
                  ),
                ),
                const SizedBox(height: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: actions,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TextAction extends StatelessWidget {
  const _TextAction(this.label, this.onPressed);
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: InkColors.muted(context),
        textStyle: Theme.of(context).textTheme.titleMedium,
      ),
      onPressed: onPressed,
      child: Text(label, textAlign: TextAlign.center),
    );
  }
}
