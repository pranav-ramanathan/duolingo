part of 'lesson_screen.dart';

class _Bubble extends StatelessWidget {
  const _Bubble({required this.child, required this.pointDown});

  final Widget child;
  final bool pointDown;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _BubbleOutline(InkColors.line(context), pointDown),
    child: Padding(padding: const EdgeInsets.all(2), child: child),
  );
}

class _BubbleOutline extends CustomPainter {
  const _BubbleOutline(this.color, this.pointDown);

  final Color color;
  final bool pointDown;

  @override
  void paint(Canvas canvas, Size size) {
    if (pointDown) {
      canvas.save();
      canvas.translate(0, size.height);
      canvas.rotate(-math.pi / 2);
      size = size.flipped;
    }
    final w = size.width;
    final h = size.height;
    const r = 16.0;
    final cy = h / 2;
    final path = Path()
      ..moveTo(0, cy - 10)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..lineTo(0, cy + 4)
      ..lineTo(-9, cy + 4)
      ..quadraticBezierTo(-14, cy + 4, -10, cy)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
    if (pointDown) canvas.restore();
  }

  @override
  bool shouldRepaint(_BubbleOutline oldDelegate) =>
      color != oldDelegate.color || pointDown != oldDelegate.pointDown;
}

class _Recorder extends StatelessWidget {
  const _Recorder({required this.recording, required this.onTap});

  final bool recording;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final fill = recording ? colors.error : colors.secondary;
    return TextButton(
      onPressed: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            recording ? 'STOP' : 'TAP TO SPEAK',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Container(
            width: 78,
            height: 74,
            margin: const EdgeInsets.only(bottom: 4),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Color.alphaBlend(const Color(0x30000000), fill),
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              recording ? Icons.stop_rounded : Icons.mic_rounded,
              size: 42,
              color: recording ? colors.onError : colors.onSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SpokenAnswer extends StatelessWidget {
  const _SpokenAnswer({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 84),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      border: Border.all(color: InkColors.green, width: 2),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.check_rounded, size: 32),
        const SizedBox(width: 8),
        Flexible(
          child: Text(text, style: Theme.of(context).textTheme.titleLarge),
        ),
      ],
    ),
  );
}

class _PhraseText extends StatelessWidget {
  const _PhraseText({
    required this.text,
    required this.onHint,
    required this.play,
    required this.active,
  });

  final String text;
  final VoidCallback? onHint;
  final VoidCallback? play;
  final bool active;

  static final _word = RegExp(
    r"[\p{L}\p{M}\p{N}]+(?:['’][\p{L}\p{M}\p{N}]+)*",
    unicode: true,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodyMedium?.copyWith(
      fontSize: 18,
      height: 1.45,
    );
    final underline = TextStyle(
      decoration: TextDecoration.underline,
      decorationStyle: TextDecorationStyle.dashed,
      decorationColor: theme.brightness == Brightness.dark
          ? const Color(0xff4b5e69)
          : const Color(0xffc8c8c8),
      decorationThickness: 2,
    );
    var start = 0;
    final spans = <TextSpan>[];
    if (onHint != null) {
      for (final word in _word.allMatches(text)) {
        if (start < word.start) {
          spans.add(TextSpan(text: text.substring(start, word.start)));
        }
        spans.add(TextSpan(text: word[0], style: underline));
        start = word.end;
      }
      if (start < text.length) spans.add(TextSpan(text: text.substring(start)));
    }
    final phrase = onHint == null
        ? Text(text, style: style)
        : Text.rich(TextSpan(children: spans), style: style);
    return Padding(
      padding: EdgeInsets.fromLTRB(play == null ? 12 : 2, 8, 12, 8),
      child: Row(
        children: [
          if (play != null)
            IconButton(
              tooltip: 'Play audio',
              onPressed: play,
              color: active ? const Color(0xFF008AC9) : InkColors.blue,
              iconSize: 32,
              icon: const Icon(Icons.volume_up_rounded),
            ),
          Expanded(
            child: InkWell(
              onTap: onHint,
              borderRadius: BorderRadius.circular(10),
              child: Semantics(
                hint: onHint == null ? null : 'Show translation and tip',
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    heightFactor: 1,
                    child: phrase,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AudioButtons extends StatelessWidget {
  const _AudioButtons({
    required this.active,
    required this.compact,
    required this.play,
  });

  final _Audio? active;
  final bool compact;
  final void Function({bool slow}) play;

  @override
  Widget build(BuildContext context) {
    Widget button(bool slow) {
      final selected = active == (slow ? _Audio.slow : _Audio.normal);
      final ink = selected ? const Color(0xFF008AC9) : InkColors.blue;
      return Expanded(
        child: Tooltip(
          message: slow ? 'Play slowly' : 'Play audio',
          child: InkWell(
            onTap: () => play(slow: slow),
            borderRadius: BorderRadius.circular(14),
            child: ColoredBox(
              color: selected
                  ? InkColors.blue.withValues(alpha: .12)
                  : Colors.transparent,
              child: Center(
                child: slow
                    ? CustomPaint(
                        size: const Size(51, 36),
                        painter: _SlowAudio(ink),
                      )
                    : Icon(Icons.volume_up_rounded, color: ink, size: 48),
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: compact ? 60 : 90,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          button(false),
          VerticalDivider(
            width: 2,
            thickness: 2,
            color: InkColors.line(context),
          ),
          button(true),
        ],
      ),
    );
  }
}

class _SlowAudio extends CustomPainter {
  const _SlowAudio(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    canvas.drawPath(
      Path()
        ..moveTo(1, 21)
        ..cubicTo(2, 4, 25, 4, 27, 17)
        ..lineTo(1, 21),
      paint,
    );
    canvas.drawCircle(const Offset(32, 14), 5, paint);
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(3, 24)
        ..lineTo(25, 21)
        ..quadraticBezierTo(32, 20, 32, 14)
        ..moveTo(10, 24)
        ..lineTo(8, 29)
        ..moveTo(21, 23)
        ..lineTo(24, 27),
      paint,
    );
    paint.strokeWidth = 3;
    for (final radius in [9.0, 15.0]) {
      canvas.drawArc(
        Rect.fromCircle(center: const Offset(34, 14), radius: radius),
        -.76,
        1.52,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SlowAudio oldDelegate) => color != oldDelegate.color;
}

class _WordBank extends StatelessWidget {
  const _WordBank({
    required this.words,
    required this.selected,
    required this.locked,
    required this.onSelect,
    required this.onRemove,
  });

  final List<String> words;
  final List<int> selected;
  final bool locked;
  final ValueChanged<int> onSelect;
  final ValueChanged<int> onRemove;

  static const _height = 49.0;
  static const _tile = BoxConstraints(minHeight: _height);
  static const _gap = 8.0;
  static const _pitch = _height + _gap;

  @override
  Widget build(BuildContext context) {
    final line = InkColors.line(context);
    // Enlarged tiles can span multiple lines. Keep one baseline below the
    // whole response instead of drawing rules through variable-height rows.
    final large = MediaQuery.textScalerOf(context).scale(18) > 24;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CustomPaint(
          painter: _Rules(line, pitch: large ? null : _pitch),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: locked || large ? _pitch : 3 * _pitch,
            ),
            child: Padding(
              padding: const EdgeInsets.only(bottom: _gap),
              child: Wrap(
                spacing: _gap,
                runSpacing: _gap,
                children: [
                  for (final i in selected)
                    ConstrainedBox(
                      key: ValueKey('answer-$i'),
                      constraints: _tile,
                      child: WordTile(
                        label: words[i],
                        selected: locked,
                        onTap: locked ? null : () => onRemove(i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (!locked) ...[
          const SizedBox(height: 20),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: _gap,
            runSpacing: _gap,
            children: [
              for (final (i, word) in words.indexed)
                Container(
                  key: ValueKey('tile-$i'),
                  constraints: _tile,
                  decoration: BoxDecoration(
                    color: line,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Visibility(
                    visible: !selected.contains(i),
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: WordTile(label: word, onTap: () => onSelect(i)),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Rules extends CustomPainter {
  const _Rules(this.color, {required this.pitch});

  final Color color;
  final double? pitch;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2;
    for (var y = size.height - 1; y > 0; y -= pitch ?? size.height) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_Rules oldDelegate) =>
      color != oldDelegate.color || pitch != oldDelegate.pitch;
}
