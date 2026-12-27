import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:senda/app/course_overview.dart';
import 'package:senda/art/fox.dart';
import 'package:senda/art/icons.dart';
import 'package:senda/audio/speech.dart';
import 'package:senda/core/model.dart';
import 'package:senda/lesson/lesson_screen.dart';
import 'package:senda/perf/perf.dart';
import 'package:senda/placement/placement_flow.dart';
import 'package:senda/ui/kit.dart';
import 'package:senda/ui/src/depth_button.dart';

part 'guidebook.dart';
part 'path_bubble.dart';
part 'path_unit.dart';
part 'section_picker.dart';
part 'status_bar.dart';

class LearnScreen extends StatelessWidget {
  const LearnScreen({required this.state, super.key});

  final LearningState state;

  @override
  Widget build(BuildContext context) {
    final title = Theme.of(context).textTheme.titleMedium!;
    final lineHeight =
        MediaQuery.textScalerOf(context).scale(title.fontSize!) *
        (title.height ?? 1);
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => _CoursePath(
        key: ObjectKey(state.course),
        state: state,
        current: state.currentLesson,
        completed: state.completed,
        legendary: state.legendary,
        claimed: state.claimedChests,
        dividerHeight: math.max(56, 2 * lineHeight.ceilToDouble()),
      ),
    );
  }
}

class _CoursePath extends StatefulWidget {
  const _CoursePath({
    required super.key,
    required this.state,
    required this.current,
    required this.completed,
    required this.legendary,
    required this.claimed,
    required this.dividerHeight,
  });

  final LearningState state;
  final Lesson current;
  final Set<String> completed;
  final Set<String> legendary;
  final Set<String> claimed;
  final double dividerHeight;

  @override
  State<_CoursePath> createState() => _CoursePathState();
}

class _CoursePathState extends State<_CoursePath> {
  late final Course _course = widget.state.course;
  late final ScrollController _scroll;
  late List<_UnitLayout> _units;
  late int _header;
  late double _currentY;
  late double _destination;
  int _direction = 0;
  _Preview? _preview;

  void _dismiss() {
    if (_preview != null) setState(() => _preview = null);
  }

  @override
  void initState() {
    super.initState();
    _layout();
    _header = _unitAt(_destination);
    _scroll = ScrollController(initialScrollOffset: _destination)
      ..addListener(_syncScroll)
      ..addListener(_dismiss);
    // PageStorage can restore a different viewport when switching courses.
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncScroll());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(_CoursePath oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.current != oldWidget.current ||
        widget.completed.length != oldWidget.completed.length) {
      final placed = widget.completed.length == oldWidget.completed.length;
      final previousUnit = _unitAt(_currentY);
      _preview = null;
      _layout();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        _syncScroll();
        // A passed checkpoint may already be visible below another banner.
        if (placed) {
          _returnToCurrent();
          return;
        }
        final previous = _units[previousUnit];
        if (previous.prompt == previous.chest) {
          // Leave the earned reward and the next unit's start together.
          final chest = previous.top + previous.center(previous.chest);
          _goTo(chest - _Callout.minCenter);
          return;
        }
        final visibleY = _currentY - _scroll.offset;
        if (visibleY < _Callout.minCenter ||
            visibleY > _scroll.position.viewportDimension - 56) {
          _returnToCurrent();
        }
      });
    } else if (widget.claimed.length != oldWidget.claimed.length ||
        widget.dividerHeight != oldWidget.dividerHeight) {
      final oldTop = _units[_header].top;
      _layout();
      // Enlarging the dividers above this unit must not move it offscreen.
      final shift = _units[_header].top - oldTop;
      if (shift == 0 || !_scroll.hasClients) return;
      final target = _scroll.offset + shift;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        _scroll.jumpTo(target.clamp(0.0, _scroll.position.maxScrollExtent));
      });
    }
  }

  void _layout() {
    double top = 0;
    _units = [];
    final done = widget.completed.contains(widget.current.id);
    for (final (index, unit) in _course.units.indexed) {
      final row = unit.lessons.indexOf(widget.current);
      final reward =
          !widget.claimed.contains(unit.id) &&
          unit.lessons.every((lesson) => widget.completed.contains(lesson.id));
      final layout = _UnitLayout(
        unit: unit,
        index: index,
        top: top,
        prompt: reward ? unit.lessons.length : (done ? -1 : row),
        dividerHeight: widget.dividerHeight,
      );
      _units.add(layout);
      if (row >= 0) {
        _currentY = top + layout.center(row);
        // Keep the preceding lesson in view alongside the start prompt.
        _destination = row == 0 ? top : top + layout.center(row - 1) - 48;
      }
      top += layout.extent;
    }
  }

  int _unitAt(double y) =>
      math.max(0, _units.lastIndexWhere((unit) => unit.top <= y + 1));

  void _syncScroll() {
    if (!mounted ||
        !_scroll.hasClients ||
        !_scroll.position.hasContentDimensions) {
      return;
    }
    final y = _scroll.offset;
    final header = _unitAt(y);
    final height = _scroll.position.viewportDimension;
    final direction = _currentY < y + 20
        ? -1
        : _currentY > y + height - 20
        ? 1
        : 0;
    if (_header == header && _direction == direction) return;
    setState(() {
      _header = header;
      _direction = direction;
    });
  }

  void _returnToCurrent() => _goTo(_destination);

  void _goTo(double offset) {
    if (!_scroll.hasClients) return;
    final target = math.min(offset, _scroll.position.maxScrollExtent);
    if (MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context)) {
      _scroll.jumpTo(target);
    } else {
      unawaited(
        _scroll.animateTo(
          target,
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  Future<void> _browseUnits() async {
    final target = await showModalBottomSheet<_UnitLayout>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: InkColors.surface(context),
      builder: (context) => _SectionPicker(
        units: _units,
        active: _units[_header],
        currentUnit: widget.state.currentUnit,
        completed: widget.completed,
      ),
    );
    if (mounted && target != null) _goTo(target.top);
  }

  void _guide(_UnitLayout layout) {
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => _Guidebook(course: _course, layout: layout),
        ),
      ),
    );
  }

  Future<void> _start(Lesson lesson, LessonMode mode) async {
    if (!mounted || !widget.state.isUnlocked(lesson)) return;
    final trace = Perf.start(PerfOp.lessonOpen);
    final route = Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            LessonScreen(state: widget.state, lesson: lesson, mode: mode),
      ),
    );
    trace?.finish();
    await route;
  }

  @override
  Widget build(BuildContext context) {
    final active = _units[_header];
    return PopScope<Object?>(
      canPop: _preview == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _dismiss();
      },
      child: Material(
        color: InkColors.surface(context),
        child: Column(
          children: [
            _StatusBar(state: widget.state, onContinue: _returnToCurrent),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15),
              child: Stack(
                children: [
                  // The compact Android banner is 208 px at 3x. Keep the
                  // bottom lip fixed and leave enlarged text at full height.
                  Transform.scale(
                    alignment: Alignment.bottomCenter,
                    scaleY: MediaQuery.textScalerOf(context).scale(17) > 17
                        ? 1
                        : 208 / 210,
                    child: UnitHeader(
                      title: active.unit.title,
                      subtitle:
                          'SECTION ${active.section}, UNIT ${active.number}',
                      color: active.color,
                      onGuide: () => _guide(active),
                    ),
                  ),
                  PositionedDirectional(
                    start: 0,
                    end: 54,
                    top: 0,
                    bottom: 4,
                    child: Material(
                      color: Colors.transparent,
                      child: Semantics(
                        button: true,
                        label: 'Browse sections and units',
                        child: InkWell(
                          key: const ValueKey('learn-units'),
                          borderRadius: BorderRadius.circular(15),
                          onTap: _browseUnits,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  NotificationListener<ScrollMetricsNotification>(
                    onNotification: (_) {
                      WidgetsBinding.instance.addPostFrameCallback(
                        (_) => _syncScroll(),
                      );
                      return false;
                    },
                    child: ListView.builder(
                      key: PageStorageKey('learn-path-${_course.code}'),
                      controller: _scroll,
                      padding: EdgeInsets.zero,
                      itemCount: _units.length,
                      itemExtentBuilder: (index, _) => _units[index].extent,
                      itemBuilder: (context, index) => _PathUnit(
                        layout: _units[index],
                        nextTitle: index + 1 < _units.length
                            ? _units[index + 1].unit.title
                            : null,
                        path: widget,
                        previewOpen: _preview != null,
                        onPreview: (preview) =>
                            setState(() => _preview = preview),
                        onStart: _start,
                        onCheckpoint: () =>
                            showCheckpoint(context, widget.state, index),
                        onCurrent: _returnToCurrent,
                        onGuide: () => _guide(_units[index]),
                      ),
                    ),
                  ),
                  if (_preview != null)
                    _PathBubble(preview: _preview!, dismiss: _dismiss)
                  else if (_direction != 0)
                    PositionedDirectional(
                      end: 15,
                      bottom: 16,
                      child: _ReturnButton(
                        up: _direction < 0,
                        onPressed: _returnToCurrent,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReturnButton extends StatelessWidget {
  const _ReturnButton({required this.up, required this.onPressed});

  final bool up;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: InkColors.surface(context),
      border: Border.all(color: InkColors.line(context), width: 2),
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(color: InkColors.line(context), offset: const Offset(0, 2)),
      ],
    ),
    child: IconButton(
      key: const ValueKey('learn-return'),
      tooltip: 'Return to current lesson',
      icon: Icon(
        up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
      ),
      iconSize: 28,
      color: InkColors.blue,
      onPressed: onPressed,
    ),
  );
}
