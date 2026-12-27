import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:senda/art/fox.dart';
import 'package:senda/art/icons.dart';
import 'package:senda/core/model.dart';
import 'package:senda/ui/kit.dart';

import 'progress.dart';

part 'art.dart';
part 'league.dart';
part 'quests.dart';
part 'week.dart';

bool _dark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color _success(BuildContext context) =>
    _dark(context) ? const Color(0xFF9BE459) : const Color(0xFF367400);

Duration _motion(BuildContext context, int ms) =>
    MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context)
    ? Duration.zero
    : Duration(milliseconds: ms);

/// A minute-aligned clock for visible tabs. The app also refreshes the model
/// on resume, but an open leaderboard can roll into Monday without a resume.
class _TimedTab extends StatefulWidget {
  const _TimedTab({
    required this.state,
    required this.now,
    required this.builder,
  });

  final LearningState state;
  final DateTime Function()? now;
  final Widget Function(BuildContext, Activity) builder;

  @override
  State<_TimedTab> createState() => _TimedTabState();
}

class _TimedTabState extends State<_TimedTab> with WidgetsBindingObserver {
  Timer? _timer;
  bool _visible = false;
  DateTime get _now => (widget.now ?? DateTime.now)().toLocal();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.of(context);
    _schedule();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _timer?.cancel();
    if (state == AppLifecycleState.resumed && _visible) {
      setState(() {});
      _schedule();
    }
  }

  void _schedule() {
    _timer?.cancel();
    if (!_visible) return;
    final start = _now;
    final delay =
        const Duration(minutes: 1) -
        Duration(seconds: start.second, milliseconds: start.millisecond);
    _timer = Timer(delay, () {
      if (!DateUtils.isSameDay(start, _now)) {
        unawaited(widget.state.refreshDay());
      }
      setState(() {});
      _schedule();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) =>
        widget.builder(context, Activity.read(_now, widget.state.xpOn)),
  );
}

class _Countdown extends StatelessWidget {
  const _Countdown(this.remaining, {this.color});
  final Duration remaining;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ink =
        color ??
        (_dark(context) ? const Color(0xFFFFBF57) : const Color(0xFFA44D00));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.schedule_rounded, size: 18, color: ink),
        const SizedBox(width: 4),
        Text(
          countdown(remaining),
          semanticsLabel: '${countdown(remaining)} left',
          style: Theme.of(context).textTheme.labelMedium!.copyWith(color: ink),
        ),
      ],
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter(
    this.value,
    this.target, {
    this.color = InkColors.yellow,
    this.unit = '',
  });
  final int value;
  final int target;
  final Color color;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final fraction = (value / target).clamp(0.0, 1.0);
    final label = '$value / $target$unit';
    final style = Theme.of(context).textTheme.labelMedium!;
    const radius = BorderRadius.all(Radius.circular(36));

    return Semantics(
      label: '$value of $target$unit',
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        duration: _motion(context, 340),
        tween: Tween(begin: fraction, end: fraction),
        curve: Curves.easeOutCubic,
        builder: (context, filled, child) => Stack(
          alignment: AlignmentDirectional.centerStart,
          children: [
            Container(
              alignment: Alignment.center,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 2),
              decoration: BoxDecoration(
                color: InkColors.line(context),
                borderRadius: radius,
              ),
              child: Text(label, style: style, textAlign: TextAlign.center),
            ),
            if (filled > 0)
              ClipRRect(
                borderRadius: radius,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: filled,
                  child: child,
                ),
              ),
          ],
        ),
        child: Container(
          decoration: BoxDecoration(color: color, borderRadius: radius),
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                left: 8,
                right: 8,
                top: 1,
                child: Container(
                  height: 5,
                  decoration: const BoxDecoration(
                    color: Colors.white38,
                    borderRadius: radius,
                  ),
                ),
              ),
              RichText(
                text: TextSpan(
                  text: label,
                  style: style.copyWith(color: const Color(0xFF30273C)),
                ),
                textScaler: MediaQuery.textScalerOf(context),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _details(
  BuildContext context, {
  required String title,
  required Widget body,
  Widget? art,
  String button = 'Got it',
}) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  sheetAnimationStyle: _motion(context, 200) == Duration.zero
      ? AnimationStyle.noAnimation
      : null,
  builder: (context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42,
            height: 5,
            decoration: BoxDecoration(
              color: InkColors.line(context),
              borderRadius: BorderRadius.circular(5),
            ),
          ),
          const SizedBox(height: 16),
          if (art != null) ...[art, const SizedBox(height: 8)],
          Semantics(
            header: true,
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ),
          const SizedBox(height: 12),
          DefaultTextStyle(
            style: Theme.of(context).textTheme.bodyLarge!,
            textAlign: TextAlign.center,
            child: body,
          ),
          const SizedBox(height: 20),
          ActionButton(
            label: button,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    ),
  ),
);
