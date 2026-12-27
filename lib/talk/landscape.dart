import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The same mountain path frames the call and its preview in the Talk tab.
class Landscape extends StatelessWidget {
  const Landscape({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _Valley(Theme.of(context).brightness == Brightness.dark),
    child: child,
  );
}

class _Valley extends CustomPainter {
  const _Valley(this.night);

  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * 1.4);
    final paint = Paint();
    final bounds = Offset.zero & size;
    canvas.save();
    canvas.clipRect(bounds);
    final sky = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: night
          ? const [Color(0xFF213269), Color(0xFF435B9D), Color(0xFF9C97E8)]
          : const [Color(0xFF82DBFF), Color(0xFFB9EDFF), Color(0xFFFFF1BA)],
    );
    canvas.drawRect(bounds, Paint()..shader = sky.createShader(bounds));

    final sun = Offset(w * .82, h * .21);
    canvas.drawCircle(sun, unit * .117, paint..color = const Color(0x29FFFFFF));
    canvas.drawCircle(sun, unit * .085, paint..color = const Color(0xFFFFEFAB));
    if (night) {
      canvas.drawCircle(
        sun.translate(unit * .035, -unit * .025),
        unit * .078,
        Paint()..shader = sky.createShader(bounds),
      );
      for (final (x, y) in const [
        (.07, .35),
        (.2, .1),
        (.35, .30),
        (.57, .09),
        (.68, .29),
        (.93, .32),
      ]) {
        if (w > h && x < .5 && y > .12) continue;
        final center = Offset(x * w, y * h);
        final r = unit * .009;
        paint.color = const Color(0xFFF7EFC4);
        canvas.drawOval(Rect.fromCircle(center: center, radius: r), paint);
        canvas.drawOval(
          Rect.fromCenter(center: center, width: r * .8, height: r * 4),
          paint,
        );
      }
    }
    paint.color = night ? const Color(0x285994DE) : const Color(0xA8FFFFFF);
    for (final (x, y, scale) in const [
      (.02, .33, 1.0),
      (.96, .29, .82),
      (.54, .41, .48),
    ]) {
      final r = unit * .066 * scale;
      final center = Offset(w * x, h * y);
      final cloud = Path()
        ..addOval(Rect.fromCircle(center: center, radius: r))
        ..addOval(
          Rect.fromCircle(
            center: center.translate(1.1 * r, .3 * r),
            radius: r * .7,
          ),
        )
        ..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              center.dx - 1.7 * r,
              center.dy + r * .24,
              4.1 * r,
              r * .76,
            ),
            Radius.circular(r),
          ),
        );
      canvas.drawPath(cloud, paint);
    }

    canvas.scale(w, h);
    void layer(Path path, Color day, Color dusk) {
      path
        ..lineTo(1, 1)
        ..lineTo(0, 1)
        ..close();
      canvas.drawPath(path, paint..color = night ? dusk : day);
    }

    layer(
      Path()
        ..moveTo(0, .51)
        ..quadraticBezierTo(.1, .40, .2, .51)
        ..lineTo(.6, .75)
        ..lineTo(.91, .48)
        ..quadraticBezierTo(.97, .43, 1, .46),
      const Color(0xFF76BCDF),
      const Color(0xFF495D97),
    );
    layer(
      Path()
        ..moveTo(0, .64)
        ..cubicTo(.28, .52, .47, .91, 1, .58),
      const Color(0xFF4EA8BD),
      const Color(0xFF344E88),
    );
    layer(
      Path()
        ..moveTo(0, .76)
        ..quadraticBezierTo(.52, .64, 1, .78),
      const Color(0xFF9AD971),
      const Color(0xFF23667D),
    );
    for (final (x, y) in const [
      (.005, .59),
      (.086, .67),
      (.89, .65),
      (.98, .54),
    ]) {
      final tree = Path()
        ..moveTo(x - .074, .87)
        ..quadraticBezierTo(x, y - .2, x + .074, .87)
        ..close();
      canvas.drawPath(
        tree,
        paint
          ..color = night ? const Color(0xFF154665) : const Color(0xFF419579),
      );
    }
    layer(
      Path()
        ..moveTo(0, .82)
        ..cubicTo(.32, .76, .6, .93, 1, .80),
      const Color(0xFF66C879),
      const Color(0xFF18556B),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Valley oldDelegate) => night != oldDelegate.night;
}
