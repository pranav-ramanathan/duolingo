part of 'goals_screen.dart';

/// Tiny glints and layered hills frame the monthly challenge.
class _NightSky extends CustomPainter {
  const _NightSky();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0x20FFFFFF);
    for (final (x, y, radius) in [
      (0.7, .12, 5),
      (.94, .26, 6),
      (.58, .37, 4),
      (.88, .06, 3),
      (.42, .05, 3),
    ]) {
      canvas.save();
      canvas.translate(size.width * x, size.height * y);
      canvas.scale(radius.toDouble());
      paint.color = const Color(0x9CFFFFFF);
      canvas.drawPath(
        Path()
          ..moveTo(0, -1.3)
          ..quadraticBezierTo(.15, -.15, 1, 0)
          ..quadraticBezierTo(.15, .15, 0, 1.3)
          ..quadraticBezierTo(-.15, .15, -1, 0)
          ..quadraticBezierTo(-.15, -.15, 0, -1.3),
        paint,
      );
      canvas.restore();
    }
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (final (x, y, radius) in [
      (-.04, 1.08, .33),
      (.38, 1.42, .46),
      (.9, 1.2, .42),
    ]) {
      canvas.drawCircle(
        Offset(size.width * x, size.height * y),
        size.shortestSide * radius * 1.6,
        paint..color = const Color(0x18FFFFFF),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_NightSky oldDelegate) => false;
}

class _Shield extends StatelessWidget {
  const _Shield(this.tier, {required this.size, this.locked = false});
  final League tier;
  final double size;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final (edge, fill, highlight, symbol) = switch (tier) {
      League.bronze => (0xFFB8551F, 0xFFED8635, 0xFFFFBF65, Icons.eco_rounded),
      League.silver => (0xFF63849E, 0xFF97B8CE, 0xFFD6EDFC, Icons.bolt_rounded),
      League.gold => (0xFFDA8600, 0xFFFFBC0A, 0xFFFFE550, Icons.star_rounded),
      League.sapphire => (
        0xFF0062BB,
        0xFF0E9FFF,
        0xFF64E1FF,
        Icons.diamond_rounded,
      ),
      League.emerald => (
        0xFF00805C,
        0xFF05BE88,
        0xFF63F4B9,
        Icons.workspace_premium_rounded,
      ),
    };
    final base = InkColors.surface(context);
    Color pigment(int color) =>
        locked ? Color.lerp(Color(color), base, .38)! : Color(color);
    return CustomPaint(
      painter: _ShieldPainter(pigment(edge), pigment(fill), pigment(highlight)),
      child: SizedBox.square(
        dimension: size,
        child: Padding(
          padding: EdgeInsets.only(bottom: size * .08),
          child: Icon(
            locked ? Icons.lock_rounded : symbol,
            color: locked
                ? _dark(context)
                      ? Color.lerp(Color(highlight), Colors.white, .5)
                      : Color.lerp(Color(edge), Colors.black, .25)
                : const Color(0xFFFFF9E4),
            size: size * (locked ? .34 : .45),
            shadows: locked
                ? null
                : [Shadow(color: Color(edge), offset: Offset(0, size * .04))],
          ),
        ),
      ),
    );
  }
}

class _ShieldPainter extends CustomPainter {
  const _ShieldPainter(this.edge, this.fill, this.highlight);
  final Color edge;
  final Color fill;
  final Color highlight;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.shortestSide / 64);
    canvas.translate(
      (size.width - size.shortestSide) * 32 / size.shortestSide,
      0,
    );
    final paint = Paint();
    final shield = Path()
      ..moveTo(26, 5)
      ..quadraticBezierTo(32, 2, 38, 5)
      ..lineTo(54, 11)
      ..quadraticBezierTo(59, 13, 59, 18)
      ..lineTo(58, 30)
      ..cubicTo(57, 45, 46, 54, 36, 59)
      ..quadraticBezierTo(32, 61, 28, 59)
      ..cubicTo(18, 54, 7, 45, 6, 30)
      ..lineTo(5, 18)
      ..quadraticBezierTo(5, 13, 10, 11)
      ..close();
    canvas.drawPath(shield.shift(const Offset(0, 2)), paint..color = edge);
    canvas.drawPath(shield, paint..color = highlight);
    canvas.clipPath(shield);
    canvas.drawPath(
      Path()
        ..moveTo(0, 28)
        ..lineTo(64, 12)
        ..lineTo(64, 64)
        ..lineTo(0, 64)
        ..close(),
      paint..color = fill,
    );
    canvas.translate(32, 30);
    canvas.scale(.8);
    canvas.translate(-32, -30);
    canvas.drawPath(shield, paint..color = edge);
    canvas.drawPath(shield.shift(const Offset(0, 3)), paint..color = fill);
    canvas.clipPath(shield);
    canvas.drawPath(
      Path()
        ..moveTo(0, 58)
        ..lineTo(50, 3)
        ..lineTo(64, 14)
        ..lineTo(64, 64)
        ..lineTo(0, 64)
        ..close(),
      paint..color = const Color(0x22000000),
    );
    canvas.drawPath(
      Path()
        ..moveTo(12, 18)
        ..lineTo(28, 11),
      paint
        ..color = const Color(0x60FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ShieldPainter old) =>
      edge != old.edge || fill != old.fill || highlight != old.highlight;
}

class _Rank extends StatelessWidget {
  const _Rank(this.rank);
  final int rank;

  @override
  Widget build(BuildContext context) {
    final (color, ink) = switch (rank) {
      1 => (const Color(0xFFFFCC18), const Color(0xFF794000)),
      2 => (const Color(0xFFBFDCE9), const Color(0xFF325268)),
      3 => (const Color(0xFFFFAC6B), const Color(0xFF71350B)),
      _ => (Colors.transparent, InkColors.muted(context)),
    };
    return SizedBox(
      width: 26,
      height: 32,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          if (rank <= 3)
            Positioned(
              bottom: -3,
              child: Icon(Icons.bookmark_rounded, color: color, size: 24),
            ),
          Container(
            width: 26,
            height: rank <= 3 ? 26 : 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: rank <= 3
                  ? Border.all(color: ink.withValues(alpha: .32), width: 2)
                  : null,
            ),
            child: FittedBox(
              child: Text(
                '$rank',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium!.copyWith(color: ink),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar(this.rival, {required this.size});
  final Rival? rival;
  final double size;

  @override
  Widget build(BuildContext context) => ClipOval(
    child: SizedBox.square(
      dimension: size,
      child: rival == null
          ? ColoredBox(
              color: const Color(0xFFB1E3FF),
              child: Transform.scale(
                scale: 1.14,
                child: SendaFox(
                  size: size,
                  pose: FoxPose.cheer,
                  animate: false,
                ),
              ),
            )
          : CustomPaint(painter: _AnimalPainter(rival!)),
    ),
  );
}

/// Each offline rival has a different silhouette, face and background.
class _AnimalPainter extends CustomPainter {
  const _AnimalPainter(this.rival);
  final Rival rival;

  @override
  void paint(Canvas canvas, Size size) {
    final (sky, fur, snout) = switch (rival) {
      Rival.cat => (0xFF9F7BFF, 0xFFFFCB5B, 0xFFFFF4DD),
      Rival.rabbit => (0xFFFF89AC, 0xFFFFFAED, 0xFFFFBDAA),
      Rival.penguin => (0xFF6BD6FB, 0xFF355795, 0xFFF5FBFF),
      Rival.frog => (0xFF44B7AF, 0xFF9EE851, 0xFFDCF487),
      Rival.chick => (0xFFFF935B, 0xFFFFDF3C, 0xFFFF9032),
      Rival.bear => (0xFF74B5FF, 0xFFB86847, 0xFFFFDBA0),
    };
    const ink = 0xFF38243B;
    final paint = Paint();
    void oval(int color, double x, double y, double rx, double ry) =>
        canvas.drawOval(
          Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2),
          paint..color = Color(color),
        );
    void shape(int color, Path path) =>
        canvas.drawPath(path, paint..color = Color(color));

    canvas.save();
    canvas.scale(size.width / 48);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 48, 48),
      paint..color = Color(sky),
    );
    oval(fur, 24, 49, 16, 16);
    for (final dir in [-1, 1]) {
      canvas.save();
      canvas.translate(24, 0);
      canvas.scale(dir.toDouble(), 1);
      switch (rival) {
        case Rival.cat:
          shape(
            fur,
            Path()
              ..moveTo(5, 16)
              ..lineTo(14, 6)
              ..quadraticBezierTo(17, 4, 17, 22)
              ..close(),
          );
          shape(
            0xFFEF8354,
            Path()
              ..moveTo(10, 15)
              ..lineTo(14, 10)
              ..lineTo(15, 19)
              ..close(),
          );
        case Rival.rabbit:
          oval(fur, 8, 13, 5, 12);
          oval(snout, 8, 12, 2.4, 7);
        case Rival.penguin:
          oval(fur, 4, 12, 4, 6);
        case Rival.frog:
          oval(fur, 10, 17, 8, 8);
        case Rival.chick:
          oval(fur, 3, 11, 3, 5);
        case Rival.bear:
          oval(fur, 13, 14, 6, 6);
          oval(0xFF864126, 13, 14, 3.5, 3.5);
      }
      canvas.restore();
    }
    oval(fur, 24, rival == Rival.rabbit ? 29 : 27, 18, 15);
    switch (rival) {
      case Rival.penguin:
        oval(snout, 18, 29, 9, 10);
        oval(snout, 30, 29, 9, 10);
        oval(snout, 24, 37, 12, 7);
      case Rival.cat:
        oval(snout, 19, 34, 8, 6);
        oval(snout, 29, 34, 8, 6);
      case Rival.bear:
        oval(snout, 24, 33, 8, 6);
      case Rival.frog:
        oval(snout, 24, 38, 12, 4);
        for (final x in [14.0, 34.0]) {
          oval(0xFFFFFFFF, x, 18, 5.5, 6);
        }
      default:
        break;
    }
    final frog = rival == Rival.frog;
    for (final dir in [-1.0, 1.0]) {
      final x = 24 + dir * (frog ? 10 : 7.5);
      final y = frog ? 18.0 : 26.0;
      oval(ink, x, y, 2.2, 3.1);
      oval(0xFFFFFFFF, x - .5, y - 1.2, .8, .8);
      oval(0x88FA756F, 24 + dir * 12, frog ? 27 : 31, 2.6, 1.6);
    }
    if (rival == Rival.chick || rival == Rival.penguin) {
      oval(0xFFDE6D2A, 24, 33, 4.4, 3);
      oval(0xFFFFA138, 24, 31.5, 5.4, 2.8);
    } else {
      if (!frog) oval(ink, 24, 30, rival == Rival.bear ? 3.6 : 2.3, 1.7);
      final y = frog ? 27.0 : 33.0;
      final w = frog ? 7.0 : 3.2;
      canvas.drawPath(
        Path()
          ..moveTo(24 - w, y)
          ..quadraticBezierTo(24, y + 5, 24 + w, y),
        paint
          ..color = const Color(ink)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 1.7,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AnimalPainter old) => rival != old.rival;
}
