import 'package:flutter/material.dart';

import '../art/icons.dart';
import '../core/model.dart';
import '../goals/goals_screen.dart';
import '../learn/learn_screen.dart';
import '../perf/perf.dart';
import '../practice/practice_screen.dart';
import '../profile/profile_screen.dart';
import '../talk/talk_screen.dart';
import '../ui/kit.dart';

enum _Tab {
  // The glyphs fill different amounts of their square canvas.
  learn('Learn', Glyph.home, 30, LearnScreen.new),
  quests('Quests', Glyph.chest, 29.75, QuestsScreen.new),
  league('League', Glyph.league, 28, LeagueScreen.new),
  talk('Talk', Glyph.talk, 31, TalkScreen.new),
  practice('Practice', Glyph.practice, 31, PracticeScreen.new),
  profile('Profile', Glyph.profile, 29, ProfileScreen.new);

  const _Tab(this.label, this.glyph, this.iconSize, this.screen);

  final String label;
  final Glyph glyph;
  final double iconSize;
  final Widget Function({required LearningState state}) screen;
}

class SendaShell extends StatefulWidget {
  const SendaShell({required this.state, super.key});

  final LearningState state;

  @override
  State<SendaShell> createState() => _SendaShellState();
}

class _SendaShellState extends State<SendaShell> with RestorationMixin {
  final _current = RestorableEnum(_Tab.learn, values: _Tab.values);
  final _visited = <_Tab>{};

  @override
  String get restorationId => 'main';

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(_current, 'destination');
    _visited.add(_current.value);
  }

  @override
  void dispose() {
    _current.dispose();
    super.dispose();
  }

  void _open(_Tab tab) {
    if (tab == _current.value) return;
    final trace = Perf.enabled
        ? Perf.start(switch (tab) {
            _Tab.learn => PerfOp.learn,
            _Tab.quests => PerfOp.quests,
            _Tab.league => PerfOp.league,
            _Tab.talk => PerfOp.talk,
            _Tab.practice => PerfOp.practice,
            _Tab.profile => PerfOp.profile,
          })
        : null;
    FocusManager.instance.primaryFocus?.unfocus();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() {
      _visited.add(tab);
      _current.value = tab;
    });
    trace?.finish();
  }

  @override
  Widget build(BuildContext context) {
    final current = _current.value;
    final stack = IndexedStack(
      index: current.index,
      sizing: StackFit.expand,
      children: [
        for (final tab in _Tab.values)
          if (!_visited.contains(tab))
            const SizedBox.shrink()
          else
            TickerMode(
              enabled: tab == current,
              child: ExcludeFocus(
                excluding: tab != current,
                child: SafeArea(
                  top: tab != _Tab.practice && tab != _Tab.profile,
                  left: false,
                  right: false,
                  bottom: false,
                  child: tab.screen(state: widget.state),
                ),
              ),
            ),
      ],
    );
    return PopScope<Object?>(
      canPop: current == _Tab.learn,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _open(_Tab.learn);
      },
      child: Scaffold(
        body: SafeArea(
          top: false,
          bottom: false,
          child: Perf.enabled
              ? NotificationListener<ScrollNotification>(
                  onNotification: Perf.onScroll,
                  child: stack,
                )
              : stack,
        ),
        bottomNavigationBar: _TabBar(current: current, onSelect: _open),
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.current, required this.onSelect});

  final _Tab current;
  final ValueChanged<_Tab> onSelect;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final selection = BoxDecoration(
      color: dark ? const Color(0xFF17384A) : const Color(0xFFDDF4FF),
      border: Border.all(color: const Color(0xFF84D8FF), width: 2),
      borderRadius: BorderRadius.circular(10),
    );
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final tab in _Tab.values)
          Expanded(
            child: Semantics(
              container: true,
              button: true,
              selected: current == tab,
              label: tab.label,
              child: Tooltip(
                message: tab.label,
                excludeFromSemantics: true,
                child: InkWell(
                  onTap: () => onSelect(tab),
                  borderRadius: BorderRadius.circular(12),
                  child: Center(
                    child: Container(
                      width: 45,
                      height: 45,
                      alignment: Alignment.center,
                      decoration: current == tab ? selection : null,
                      child: SendaIcon(tab.glyph, size: tab.iconSize),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
    return Material(
      color: InkColors.surface(context),
      child: SafeArea(
        top: false,
        child: Container(
          height: 77.75,
          padding: const EdgeInsets.only(top: 3.25),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(width: 2, color: InkColors.line(context)),
            ),
          ),
          child: LayoutBuilder(
            builder: (context, bounds) {
              final minimum = _Tab.values.length * kMinInteractiveDimension;
              if (bounds.maxWidth < minimum) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(width: minimum, child: row),
                );
              }
              final gutter = ((bounds.maxWidth - minimum) / 2).clamp(0.0, 6.25);
              return Padding(
                padding: EdgeInsets.symmetric(horizontal: gutter),
                child: row,
              );
            },
          ),
        ),
      ),
    );
  }
}
