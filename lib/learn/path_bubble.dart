part of 'learn_screen.dart';

class _Callout extends StatelessWidget {
  const _Callout({
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  static const height = 42.0;
  // Tuck into the upper progress ring while clearing the star.
  static const aboveCenter = height + 2 + 8 + 20;
  static const minCenter = aboveCenter + 4;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ExcludeSemantics(
      child: CustomPaint(
        painter: _BubblePainter(
          color: InkColors.surface(context),
          line: InkColors.line(context),
          depth: 2,
          tipX: 36,
          above: true,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          canRequestFocus: false,
          onTap: onTap,
          child: SizedBox(
            width: 72,
            height: height,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: MediaQuery.highContrastOf(context)
                          ? InkColors.text(context)
                          : dark
                          ? color
                          : Color.alphaBlend(const Color(0x26000000), color),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Preview {
  const _Preview({
    required this.anchor,
    required this.title,
    required this.detail,
    required this.primary,
    required this.onPrimary,
    this.onLegendary,
    this.color,
  });

  final Offset anchor;
  final String title;
  final String detail;
  final String primary;
  final VoidCallback onPrimary;
  final VoidCallback? onLegendary;
  final Color? color;
}

class _PathBubble extends StatelessWidget {
  const _PathBubble({required this.preview, required this.dismiss});

  final _Preview preview;
  final VoidCallback dismiss;

  @override
  Widget build(BuildContext context) {
    final anchor = preview.anchor;
    final reduce =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    final locked = preview.color == null;
    final fill = preview.color ?? InkColors.surface(context);
    final ink = locked
        ? InkColors.text(context)
        : MediaQuery.highContrastOf(context) || fill == InkColors.yellow
        ? Color.alphaBlend(const Color(0xcc000000), fill)
        : Colors.white;
    final edgeShadow = ink == Colors.white && !locked
        ? const [Shadow(color: Color(0x40000000), offset: Offset(0, .7))]
        : null;
    final theme = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = constraints.biggest;
        final width = math.min(294.0, viewport.width - 32);
        final left = (viewport.width - width) / 2;
        final above = anchor.dy > viewport.height / 2;
        final edge = (above ? viewport.height - anchor.dy : anchor.dy) + 60;
        final available = math.max(0.0, viewport.height - edge - 8);
        final tipX = (anchor.dx - left).clamp(22.0, width - 22);
        return Stack(
          children: [
            Positioned(
              left: left,
              top: above ? null : edge,
              bottom: above ? edge : null,
              width: width,
              child: TapRegion(
                onTapOutside: (_) => dismiss(),
                child: TweenAnimationBuilder<double>(
                  key: ObjectKey(preview),
                  tween: Tween(begin: .94, end: 1),
                  duration: reduce
                      ? Duration.zero
                      : const Duration(milliseconds: 130),
                  curve: Curves.easeOutBack,
                  builder: (_, scale, child) => Transform.scale(
                    scale: scale,
                    alignment: Alignment(2 * tipX / width - 1, above ? 1 : -1),
                    child: child,
                  ),
                  child: CustomPaint(
                    key: const ValueKey('learn-bubble'),
                    painter: _BubblePainter(
                      color: fill,
                      line: locked ? InkColors.line(context) : null,
                      above: above,
                      tipX: tipX,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: available),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                if (locked) ...[
                                  Icon(
                                    Icons.lock_rounded,
                                    color: InkColors.muted(context),
                                    size: 22,
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Expanded(
                                  child: Semantics(
                                    header: true,
                                    liveRegion: true,
                                    child: Text(
                                      preview.title,
                                      style: theme.titleLarge?.copyWith(
                                        fontSize: 18,
                                        color: ink,
                                        shadows: edgeShadow,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              preview.detail,
                              style: theme.bodyLarge?.copyWith(
                                color: ink,
                                shadows: edgeShadow,
                              ),
                            ),
                            const SizedBox(height: 16),
                            if (locked)
                              ActionButton(
                                label: preview.primary,
                                color: InkColors.blue,
                                onPressed: () {
                                  dismiss();
                                  preview.onPrimary();
                                },
                              )
                            else
                              _PreviewButton(
                                label: preview.primary,
                                color: fill,
                                onPressed: () {
                                  dismiss();
                                  preview.onPrimary();
                                },
                              ),
                            if (preview.onLegendary != null) ...[
                              const SizedBox(height: 14),
                              _PreviewButton(
                                label: 'Legendary +40 XP',
                                color: fill,
                                secondary: true,
                                onPressed: () {
                                  dismiss();
                                  preview.onLegendary!();
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PreviewButton extends StatelessWidget {
  const _PreviewButton({
    required this.label,
    required this.color,
    required this.onPressed,
    this.secondary = false,
  });

  final String label;
  final Color color;
  final VoidCallback onPressed;
  final bool secondary;

  @override
  Widget build(BuildContext context) {
    final strong =
        MediaQuery.highContrastOf(context) || color == InkColors.yellow;
    final lip = secondary
        ? Color.alphaBlend(const Color(0x33000000), color)
        : Color.lerp(Colors.white, color, .5)!;
    final ink = strong
        ? Color.alphaBlend(const Color(0xc4000000), color)
        : secondary
        ? Colors.white
        : color;
    return DepthButton(
      label: label,
      onTap: onPressed,
      fill: secondary ? color : Colors.white,
      lip: lip,
      border: secondary ? lip : null,
      depth: 4,
      minHeight: 52,
      radius: BorderRadius.circular(16),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      child: Center(
        heightFactor: 1,
        child: Text(
          label.toUpperCase(),
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(color: ink, letterSpacing: .7),
        ),
      ),
    );
  }
}

/// Paint the outline as one continuous path, including the rounded pointer.
class _BubblePainter extends CustomPainter {
  const _BubblePainter({
    required this.color,
    required this.line,
    required this.tipX,
    required this.above,
    this.depth = 0,
  });

  final double depth;
  final Color color;
  final Color? line;
  final double tipX;
  final bool above;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = math.min(16.0, w / 6);
    final path = Path()
      ..moveTo(r, 0)
      ..lineTo(w - r, 0)
      ..arcToPoint(Offset(w, r), radius: Radius.circular(r))
      ..lineTo(w, h - r)
      ..arcToPoint(Offset(w - r, h), radius: Radius.circular(r))
      ..lineTo(tipX + 9, h)
      ..lineTo(tipX + 2, h + 7)
      ..quadraticBezierTo(tipX, h + 9, tipX - 2, h + 7)
      ..lineTo(tipX - 9, h)
      ..lineTo(r, h)
      ..arcToPoint(Offset(0, h - r), radius: Radius.circular(r))
      ..lineTo(0, r)
      ..arcToPoint(Offset(r, 0), radius: Radius.circular(r))
      ..close();
    canvas.save();
    if (!above) {
      canvas.translate(0, h);
      canvas.scale(1, -1);
    }
    if (line case final lip? when depth > 0) {
      canvas.drawPath(path.shift(Offset(0, depth)), Paint()..color = lip);
    }
    canvas.drawPath(path, Paint()..color = color);
    if (line != null) {
      canvas.drawPath(
        path,
        Paint()
          ..color = line!
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BubblePainter oldDelegate) =>
      color != oldDelegate.color ||
      line != oldDelegate.line ||
      tipX != oldDelegate.tipX ||
      above != oldDelegate.above ||
      depth != oldDelegate.depth;
}
