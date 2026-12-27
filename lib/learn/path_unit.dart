part of 'learn_screen.dart';

/// A unit and the vertical coordinates shared by scrolling and painting.
class _UnitLayout {
  const _UnitLayout({
    required this.unit,
    required this.index,
    required this.top,
    required this.prompt,
    required this.dividerHeight,
  });

  final CourseUnit unit;
  final int index;
  final double top;
  final int prompt;
  final double dividerHeight;
  int get current => prompt == chest ? -1 : prompt;

  static const _colors = [
    InkColors.green,
    InkColors.blue,
    InkColors.purple,
    InkColors.orange,
    Color(0xff00c6a5),
    Color(0xffff6680),
  ];

  Color get color => _colors[index % _colors.length];
  static const perSection = Course.unitsPerSection;
  int get section => index ~/ perSection + 1;
  int get number => index % perSection + 1;
  int get chest => unit.lessons.length;
  int get trophy => chest + 1;

  double _baseCenter(int row) =>
      48 + row * 87 - (row > 0 ? 7 : 0) + (row >= chest ? 7 : 0);

  double get _promptSpace {
    if (prompt < 0) return 0;
    if (prompt == 0) return _Callout.minCenter - _baseCenter(0);
    final pitch = _baseCenter(prompt) - _baseCenter(prompt - 1);
    // Allow 31 dp for the lower disc face and 2 dp of visible clearance.
    return math.max(0, _Callout.aboveCenter + 33 - pitch);
  }

  double center(int row) =>
      _baseCenter(row) + (row >= prompt ? _promptSpace : 0);

  double get extent => center(trophy) + math.max(108, 44 + dividerHeight);
}

class _PathUnit extends StatelessWidget {
  const _PathUnit({
    required this.layout,
    required this.path,
    required this.nextTitle,
    required this.onStart,
    required this.onCheckpoint,
    required this.onCurrent,
    required this.onGuide,
    required this.onPreview,
    required this.previewOpen,
  });

  final _UnitLayout layout;
  final _CoursePath path;
  final String? nextTitle;
  final void Function(Lesson, LessonMode) onStart;
  final VoidCallback onCheckpoint;
  final VoidCallback onCurrent;
  final VoidCallback onGuide;
  final ValueChanged<_Preview> onPreview;
  final bool previewOpen;

  CourseUnit get unit => layout.unit;
  int get completed =>
      unit.lessons.where((lesson) => path.completed.contains(lesson.id)).length;
  bool get finished => completed == unit.lessons.length;
  bool get claimed => path.claimed.contains(unit.id);

  Future<void> _open(BuildContext context, int row, Offset center) async {
    final anchor = center.translate(
      0,
      layout.top - Scrollable.of(context).position.pixels,
    );
    if (row == layout.chest) {
      if (!finished) {
        onPreview(
          _locked(
            anchor,
            'Treasure chest',
            'Finish all ${unit.lessons.length} lessons in this unit to earn ${LearningState.chestReward} gems.',
          ),
        );
        return;
      }
      final reward = !claimed && await path.state.claimChest(unit.id);
      if (!context.mounted) return;
      onPreview(
        _Preview(
          // Claiming removes the OPEN prompt and its space above this chest.
          anchor: reward ? anchor.translate(0, -layout._promptSpace) : anchor,
          color: InkColors.yellow,
          title: reward
              ? '+${LearningState.chestReward} gems!'
              : 'Chest collected',
          detail: reward
              ? 'Unit ${layout.number} complete! You now have ${path.state.gems} gems.'
              : 'You already collected ${LearningState.chestReward} gems for this unit.',
          primary: 'Continue',
          onPrimary: onCurrent,
        ),
      );
    } else {
      onPreview(row == layout.trophy ? _trophy(anchor) : _lesson(anchor, row));
    }
  }

  _Preview _locked(Offset anchor, String title, String detail) => _Preview(
    anchor: anchor,
    title: title,
    detail: detail,
    primary: 'Go to current lesson',
    onPrimary: onCurrent,
  );

  _Preview _lesson(Offset anchor, int row) {
    final lesson = unit.lessons[row];
    if (!path.state.isUnlocked(lesson)) {
      final lessons = path.state.course.lessons;
      final remaining = lessons.indexOf(lesson) - lessons.indexOf(path.current);
      final message = remaining == 1
          ? 'Finish “${path.current.title}” to unlock this lesson.'
          : 'Complete $remaining more lessons, starting with “${path.current.title}”.';
      if (layout.index > path.state.currentUnit) {
        return _Preview(
          anchor: anchor,
          title: lesson.title,
          detail: '$message Or pass a checkpoint to start this unit.',
          primary: 'Take checkpoint',
          onPrimary: onCheckpoint,
        );
      }
      return _locked(anchor, lesson.title, message);
    }
    final done = path.completed.contains(lesson.id);
    final gold = path.legendary.contains(lesson.id);
    final status = gold
        ? ' · Legendary'
        : done
        ? ' · Completed'
        : '';
    return _Preview(
      anchor: anchor,
      color: gold ? InkColors.yellow : layout.color,
      title: lesson.title,
      detail: 'Lesson ${row + 1} of ${unit.lessons.length}$status',
      primary: done ? 'Replay +15 XP' : 'Start +15 XP',
      onPrimary: () => onStart(lesson, LessonMode.normal),
      onLegendary: done ? () => onStart(lesson, LessonMode.legendary) : null,
    );
  }

  _Preview _trophy(Offset anchor) {
    if (!finished) {
      return _locked(
        anchor,
        'Unit ${layout.number} trophy',
        '$completed of ${unit.lessons.length} lessons complete. Finish this unit to earn its trophy.',
      );
    }
    final next = unit.lessons
        .where((lesson) => !path.legendary.contains(lesson.id))
        .firstOrNull;
    return _Preview(
      anchor: anchor,
      color: InkColors.yellow,
      title: next == null
          ? 'Legendary unit!'
          : 'Unit ${layout.number} complete!',
      detail: next == null
          ? 'You earned Legendary on every lesson. Revisit your favorite phrases.'
          : 'Try “${next.title}” on Legendary to turn its star gold.',
      primary: next == null ? 'Open guidebook' : 'Try Legendary',
      onPrimary: next == null
          ? onGuide
          : () => onStart(next, LessonMode.legendary),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final mirror = layout.index.isOdd != rtl;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        Offset center(int row) => Offset(
          width / 2 + (mirror ? -1 : 1) * pathOffset(row, width),
          layout.center(row),
        );
        final foxSize = math.min(112.0, width * .32);
        final foxX = width / 2 + (mirror ? -1 : 1) * math.min(width / 4, 96.0);
        final foxRow = math.min(2, layout.chest);
        final prompt = layout.prompt;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            if (width >= 260 && unit.lessons.length >= 2)
              Positioned(
                top: layout.center(foxRow) - foxSize / 2 - 6,
                left: foxX - foxSize / 2,
                child: _Companion(
                  size: foxSize,
                  index: layout.index,
                  finished: finished,
                  progress: completed / unit.lessons.length,
                  onGuide: onGuide,
                ),
              ),
            for (int row = 0; row <= layout.trophy; row++)
              Positioned.fromRect(
                rect: Rect.fromCenter(
                  center: center(row),
                  width: 88,
                  height: 80,
                ),
                child: _node(row, () => _open(context, row, center(row))),
              ),
            if (prompt >= 0 && !previewOpen)
              Positioned(
                left: center(prompt).dx - 36,
                top: center(prompt).dy - _Callout.aboveCenter,
                child: _Callout(
                  label: finished ? 'OPEN' : 'START',
                  color: finished ? InkColors.orange : layout.color,
                  onTap: () => _open(context, prompt, center(prompt)),
                ),
              ),
            if (nextTitle != null)
              Positioned(
                left: 16,
                right: 16,
                bottom: 0,
                height: layout.dividerHeight,
                child: Row(
                  children: [
                    Expanded(
                      child: Divider(
                        thickness: 2,
                        color: InkColors.line(context),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: math.max(0, width - 104),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          nextTitle!,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(color: InkColors.muted(context)),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Divider(
                        thickness: 2,
                        color: InkColors.line(context),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _node(int row, VoidCallback onTap) {
    if (row == layout.chest) {
      final status = claimed
          ? 'collected'
          : finished
          ? 'open for ${LearningState.chestReward} gems'
          : 'locked';
      return Semantics(
        label: 'Unit ${layout.number} chest, $status',
        child: InkWell(
          key: ValueKey('chest-${unit.id}'),
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Center(
            child: SendaIcon(
              claimed ? Glyph.chestOpen : Glyph.chest,
              size: 80,
              muted: !finished,
            ),
          ),
        ),
      );
    }
    final trophy = row == layout.trophy;
    final lesson = trophy ? null : unit.lessons[row];
    final gold = !trophy && path.legendary.contains(lesson!.id);
    final locked = trophy ? !finished : !path.state.isUnlocked(lesson!);
    final current = row == layout.current;
    final available =
        !trophy && !locked && !current && !path.completed.contains(lesson!.id);
    final label = trophy
        ? 'Unit ${layout.number} trophy'
        : 'Lesson ${row + 1}, ${lesson!.title}';
    final status = locked
        ? 'Locked'
        : current
        ? 'Current lesson'
        : gold
        ? 'Legendary'
        : available
        ? 'Available'
        : 'Completed';
    final node = LessonNode(
      color: gold || (trophy && finished) ? InkColors.yellow : layout.color,
      current: current,
      progress: current ? completed / unit.lessons.length : 0,
      locked: locked,
      onTap: locked ? null : onTap,
      child: CustomPaint(
        painter: current ? const _CurrentGleam() : null,
        child: Center(
          child: available
              ? const Icon(Icons.play_arrow_rounded)
              : _NodeIcon(row: row, locked: locked, gold: gold, trophy: trophy),
        ),
      ),
    );
    return Semantics(
      key: ValueKey(trophy ? 'trophy-${unit.id}' : 'lesson-${lesson!.id}'),
      label: '$label, $status',
      button: true,
      excludeSemantics: true,
      onTap: onTap,
      child: locked
          ? InkWell(
              customBorder: const StadiumBorder(),
              onTap: onTap,
              child: IgnorePointer(child: node),
            )
          : node,
    );
  }
}

class _CurrentGleam extends CustomPainter {
  const _CurrentGleam();

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = (Offset.zero & size).deflate(5);
    const bands = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Colors.white30,
        Colors.white30,
        Colors.transparent,
        Colors.transparent,
        Colors.white24,
        Colors.white24,
        Colors.transparent,
        Colors.transparent,
      ],
      stops: [0, .35, .35, .42, .42, .64, .64, 1],
    );
    canvas.drawOval(bounds, Paint()..shader = bands.createShader(bounds));
  }

  @override
  bool shouldRepaint(_CurrentGleam oldDelegate) => false;
}

class _NodeIcon extends StatelessWidget {
  const _NodeIcon({
    required this.row,
    required this.locked,
    required this.gold,
    required this.trophy,
  });

  final int row;
  final bool locked;
  final bool gold;
  final bool trophy;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = MediaQuery.highContrastOf(context)
        ? locked
              ? InkColors.muted(context)
              : IconTheme.of(context).color
        : locked
        ? dark
              ? const Color(0xff657985)
              : const Color(0xffb7b7b7)
        : Colors.white;
    final icon = trophy
        ? Icons.emoji_events_rounded
        : gold
        ? Icons.workspace_premium_rounded
        : row % 4 == 2
        ? Icons.menu_book_rounded
        : locked
        ? Icons.lock_rounded
        : row % 4 == 3
        ? Icons.headphones_rounded
        : Icons.star_rounded;
    return Icon(
      icon,
      size: trophy || icon == Icons.star_rounded ? 36 : 30,
      color: color,
    );
  }
}

class _Companion extends StatelessWidget {
  const _Companion({
    required this.size,
    required this.index,
    required this.finished,
    required this.progress,
    required this.onGuide,
  });

  final double size;
  final int index;
  final bool finished;
  final double progress;
  final VoidCallback onGuide;

  @override
  Widget build(BuildContext context) {
    const poses = [
      FoxPose.wave,
      FoxPose.read,
      FoxPose.listen,
      FoxPose.think,
      FoxPose.speak,
      FoxPose.rest,
    ];
    return Semantics(
      label: 'Study this unit with the fox',
      button: true,
      child: InkWell(
        onTap: onGuide,
        borderRadius: BorderRadius.circular(size / 2),
        child: Column(
          children: [
            SendaFox(
              size: size,
              pose: finished ? FoxPose.cheer : poses[index % poses.length],
              animate: !MediaQuery.accessibleNavigationOf(context),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int i = 0; i < 3; i++)
                  Transform.translate(
                    offset: Offset(0, i == 1 ? 6 : 0),
                    child: Transform.rotate(
                      angle: (i - 1) * .22,
                      child: Icon(
                        Icons.star_rounded,
                        size: 22,
                        color: progress * 3 >= i + 1
                            ? InkColors.yellow
                            : InkColors.line(context),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
