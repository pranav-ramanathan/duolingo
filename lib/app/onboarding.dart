import 'package:flutter/material.dart';

import '../art/fox.dart';
import '../art/icons.dart';
import '../core/model.dart';
import '../placement/placement_flow.dart';
import '../profile/settings_screen.dart' show showLearners;
import '../ui/kit.dart';

class Onboarding extends StatefulWidget {
  const Onboarding({required this.state, super.key});

  final LearningState state;

  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> with RestorationMixin {
  final _started = RestorableBool(false);
  late final _goal = RestorableInt(widget.state.goal);
  final _name = RestorableTextEditingController();
  bool _saving = false;

  bool get _named => widget.state.learners.length > 1;

  @override
  String get restorationId => 'onboarding';

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(_started, 'started');
    registerForRestoration(_goal, 'goal');
    registerForRestoration(_name, 'name');
  }

  @override
  void dispose() {
    _started.dispose();
    _goal.dispose();
    _name.dispose();
    super.dispose();
  }

  void _back() {
    if (_saving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _started.value = false);
  }

  Future<void> _finish({bool quick = false, bool placement = false}) async {
    if (_saving) return;
    setState(() => _saving = true);
    FocusManager.instance.primaryFocus?.unfocus();
    int? unit;
    if (placement) {
      unit = await showPlacement(context, widget.state);
      if (!mounted) return;
      if (unit == null) {
        setState(() => _saving = false);
        return;
      }
    }
    await widget.state.configure(
      goal: quick ? null : _goal.value,
      name: quick || _named ? null : _name.value.text.trim(),
      onboarded: true,
      startingUnit: unit,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: !_started.value && !_saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: _started.value
                  ? _setup(context)
                  : _Welcome(
                      learner: _named ? widget.state : null,
                      start: _saving
                          ? null
                          : () => setState(() => _started.value = true),
                      quick: _saving ? null : () => _finish(quick: true),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _setup(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_rounded, size: 28),
                color: InkColors.muted(context),
                onPressed: _saving ? null : _back,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  label: 'Setup',
                  value: 'Step 2 of 2',
                  excludeSemantics: true,
                  child: const LessonProgress(progress: 1),
                ),
              ),
            ],
          ),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _Prompt(),
                  const SizedBox(height: 16),
                  Text(
                    _named
                        ? 'Choose a goal for ${widget.state.name}.'
                        : 'Earn XP with lessons and practice.',
                    style: text.bodyLarge?.copyWith(
                      color: InkColors.muted(context),
                    ),
                  ),
                  for (final (xp, icon) in const [
                    (10, Glyph.star),
                    (20, Glyph.bolt),
                    (30, Glyph.trophy),
                  ]) ...[
                    const SizedBox(height: 12),
                    AnswerOption(
                      leading: SendaIcon(icon),
                      label: '$xp XP a day',
                      selected: _goal.value == xp,
                      onTap: _saving
                          ? null
                          : () => setState(() => _goal.value = xp),
                    ),
                  ],
                  if (!_named) ...[
                    const SizedBox(height: 24),
                    TextField(
                      controller: _name.value,
                      enabled: !_saving,
                      textCapitalization: TextCapitalization.words,
                      keyboardType: TextInputType.name,
                      textInputAction: TextInputAction.done,
                      maxLength: 24,
                      decoration: InputDecoration(
                        labelText: 'Name (optional)',
                        floatingLabelStyle: text.titleMedium?.copyWith(
                          color: InkColors.muted(context),
                        ),
                        counterText: '',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          ActionButton(
            label: 'Start learning',
            onPressed: _saving ? null : _finish,
          ),
          const SizedBox(height: 12),
          ActionButton(
            label: 'Take a placement test',
            outlined: true,
            onPressed: _saving ? null : () => _finish(placement: true),
          ),
        ],
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.start, required this.quick, this.learner});

  final LearningState? learner;
  final VoidCallback? start;
  final VoidCallback? quick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SendaFox(size: 168, pose: FoxPose.wave),
                    const SizedBox(height: 8),
                    Text(
                      'Senda',
                      style: theme.textTheme.displayLarge?.copyWith(
                        color: dark
                            ? const Color(0xFF49E1BD)
                            : const Color(0xFF00877D),
                        fontSize: 48,
                        letterSpacing: -2,
                        height: 1.05,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      learner == null
                          ? 'Learn Spanish for free,\none lesson at a time.'
                          : 'Learning as ${learner!.name}',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontSize: 18,
                        color: InkColors.muted(context),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          ActionButton(label: 'Get started', onPressed: start),
          const SizedBox(height: 12),
          ActionButton(
            label: 'Try Spanish',
            leading: const CourseFlag('es', size: 28),
            outlined: true,
            onPressed: quick,
          ),
          if (learner != null)
            TextButton(
              onPressed: start == null
                  ? null
                  : () => showLearners(context, learner!),
              child: const Text('Switch learner'),
            ),
        ],
      ),
    );
  }
}

class _Prompt extends StatelessWidget {
  const _Prompt();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SendaFox(size: 104, pose: FoxPose.think),
        const SizedBox(width: 12),
        Expanded(
          child: CustomPaint(
            painter: _Bubble(InkColors.line(context)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Semantics(
                header: true,
                child: Text(
                  'What’s your\ndaily goal?',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Bubble extends CustomPainter {
  const _Bubble(this.line);

  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final body = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)),
      );
    final tail = Path()
      ..moveTo(1, size.height / 2 - 9)
      ..lineTo(-10, size.height / 2)
      ..lineTo(1, size.height / 2 + 9)
      ..close();
    canvas.drawPath(
      Path.combine(PathOperation.union, body, tail),
      Paint()
        ..color = line
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_Bubble oldDelegate) => line != oldDelegate.line;
}
