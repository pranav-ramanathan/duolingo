import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Original Senda artwork. The first six glyphs are the navigation set.
enum Glyph {
  home,
  practice,
  talk,
  league,
  quest,
  profile,
  flame,
  gem,
  energy,
  infinity,
  chest,
  chestOpen,
  trophy,
  crown,
  star,
  guide,
  shield,
  heart,
  medal,
  timer,
  headphones,
  microphone,
  book,
  target,
  bolt,
  snow,
  mistake,
  words,
  radio,
  moon,
  learners,
}

/// A square, scalable illustration. Use [muted] for inactive or locked items.
/// Supply the accessible label on the enclosing control.
class SendaIcon extends StatelessWidget {
  const SendaIcon(this.glyph, {super.key, this.size = 32, this.muted = false});

  final Glyph glyph;
  final double size;
  final bool muted;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _IconPainter(
      glyph,
      muted,
      Theme.of(context).brightness == Brightness.dark,
    ),
  );
}

/// The Spanish course flag in a square slot matching [SendaIcon].
class CourseFlag extends StatelessWidget {
  const CourseFlag(this.code, {super.key, this.size = 32});

  final String code;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _FlagPainter(
      code,
      Theme.of(context).brightness == Brightness.dark,
    ),
  );
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.glyph, this.muted, this.dark);

  final Glyph glyph;
  final bool muted;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    _fit(canvas, size);
    _Art(canvas, dark, muted).draw(glyph);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_IconPainter oldDelegate) =>
      glyph != oldDelegate.glyph ||
      muted != oldDelegate.muted ||
      dark != oldDelegate.dark;
}

class _FlagPainter extends CustomPainter {
  const _FlagPainter(this.code, this.dark);

  final String code;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    _fit(canvas, size);
    _Art(canvas, dark, false).flag(code);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FlagPainter oldDelegate) =>
      code != oldDelegate.code || dark != oldDelegate.dark;
}

// All silhouettes share a 48-unit square, with the optical center at (24, 24).
void _fit(Canvas canvas, Size size) {
  final side = size.shortestSide;
  canvas.translate((size.width - side) / 2, (size.height - side) / 2);
  canvas.scale(side / 48);
}

class _Art {
  _Art(this.canvas, this.dark, this.muted);

  final Canvas canvas;
  final bool dark;
  final bool muted;

  final _fill = Paint();
  final _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  Color ink(int rgb) {
    if (!muted) return Color(0xff000000 | rgb);
    // Preserve light and shadow separation even for inactive items.
    final value =
        ((rgb >> 16) * 3 + ((rgb >> 8) & 255) * 6 + (rgb & 255)) / 2550;
    return dark
        ? Color.lerp(const Color(0xff415863), const Color(0xffb2c5cf), value)!
        : Color.lerp(const Color(0xff738998), const Color(0xffdce6ec), value)!;
  }

  void box(int rgb, double x, double y, double w, double h, double r) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
      _fill..color = ink(rgb),
    );
  }

  void dot(int rgb, double x, double y, double r) =>
      canvas.drawCircle(Offset(x, y), r, _fill..color = ink(rgb));

  void oval(int rgb, double x, double y, double w, double h) =>
      canvas.drawOval(Rect.fromLTWH(x, y, w, h), _fill..color = ink(rgb));

  void fill(int rgb, Path path) =>
      canvas.drawPath(path, _fill..color = ink(rgb));

  void stroke(int rgb, double width, Path path) => canvas.drawPath(
    path,
    _stroke
      ..color = ink(rgb)
      ..strokeWidth = width,
  );

  Path points(List<double> xy) {
    final path = Path()..moveTo(xy[0], xy[1]);
    for (var i = 2; i < xy.length; i += 2) {
      path.lineTo(xy[i], xy[i + 1]);
    }
    return path;
  }

  void line(int rgb, double width, List<double> xy) =>
      stroke(rgb, width, points(xy));

  void poly(int rgb, List<double> xy, {double round = 0}) {
    final path = points(xy)..close();
    fill(rgb, path);
    if (round > 0) stroke(rgb, round * 2, path);
  }

  void flag(String code) {
    box(dark ? 0x8196a3 : 0xb3c4d0, 1, 6, 46, 36, 9);
    box(dark ? 0xbdcdd5 : 0xe0e8ed, 1, 5, 46, 35, 9);
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(3, 7, 42, 31),
        const Radius.circular(7),
      ),
    );
    if (code == 'es') {
      box(0xf23447, 3, 7, 42, 31, 0);
      box(0xffd53e, 3, 15, 42, 15, 0);
      box(0xb94836, 12, 20, 8, 8, 3);
      box(0xfff5df, 13, 21, 6, 5.5, 1.5);
      box(0xe74a39, 13, 21, 3, 3, 0);
      box(0xe74a39, 16, 24, 3, 2.5, 0.4);
      line(0xbe4932, 2, [13, 17.5, 14, 19, 18, 19, 19, 17.5]);
      dot(0xbe4932, 16, 17.5, 1.1);
      for (final x in [10.0, 22.0]) {
        box(0xfff9da, x - 1, 20, 2, 6.5, 0.7);
        box(0xc37635, x - 1.5, 25.5, 3, 1.5, 0.5);
      }
    } else {
      box(0x9eb6c5, 3, 7, 42, 31, 0);
    }
    canvas.drawRect(
      const Rect.fromLTWH(3, 35, 42, 3),
      Paint()..color = const Color(0x1f142c48),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(7, 9, 12, 2.5),
        const Radius.circular(1.25),
      ),
      Paint()..color = const Color(0x52ffffff),
    );
    canvas.restore();
  }

  void draw(Glyph glyph) {
    switch (glyph) {
      case Glyph.home:
        home();
      case Glyph.practice:
        practice();
      case Glyph.talk:
        talk();
      case Glyph.league:
        league();
      case Glyph.quest:
        quest();
      case Glyph.profile:
        profile();
      case Glyph.flame:
        flame();
      case Glyph.gem:
        gem();
      case Glyph.energy:
        energy();
      case Glyph.infinity:
        infinity();
      case Glyph.chest:
        chest(open: false);
      case Glyph.chestOpen:
        chest(open: true);
      case Glyph.trophy:
        trophy();
      case Glyph.crown:
        crown();
      case Glyph.star:
        goldStar();
      case Glyph.guide:
        guide();
      case Glyph.shield:
        shield();
      case Glyph.heart:
        heart();
      case Glyph.medal:
        medal();
      case Glyph.timer:
        timer();
      case Glyph.headphones:
        headphones();
      case Glyph.microphone:
        microphone();
      case Glyph.book:
        book();
      case Glyph.target:
        target();
      case Glyph.bolt:
        bolt();
      case Glyph.snow:
        snow();
      case Glyph.mistake:
        mistake();
      case Glyph.words:
        words();
      case Glyph.radio:
        radio();
      case Glyph.moon:
        moon();
      case Glyph.learners:
        learners();
    }
  }

  void moon() {
    final crescent = Path()
      ..moveTo(30, 5)
      ..cubicTo(15, 5, 7, 14, 7, 26)
      ..cubicTo(7, 38, 16, 44, 27, 44)
      ..cubicTo(35, 44, 41, 40, 44, 34)
      ..cubicTo(31, 36, 20, 26, 22, 16)
      ..cubicTo(23, 11, 26, 7, 30, 5)
      ..close();
    canvas.drawPath(crescent, _fill..color = ink(0x7951b5));
    canvas.save();
    canvas.translate(0, -3);
    canvas.drawPath(crescent, _fill..color = ink(0xb48bea));
    canvas.restore();
    star(36, 12, 5, 0xffd85a);
  }

  void learners() {
    dot(0x1889bf, 31, 16, 9);
    box(0x1889bf, 20, 25, 24, 16, 8);
    dot(0x72d2f2, 30, 14, 8);
    box(0x72d2f2, 20, 24, 22, 14, 7);
    dot(0xd77a20, 16, 20, 8);
    box(0xd77a20, 4, 29, 25, 15, 7);
    dot(0xffbd4a, 15, 18, 8);
    box(0xffbd4a, 4, 28, 24, 13, 7);
  }

  void star(double x, double y, double r, int color) {
    final vertices = <double>[];
    for (var i = 0; i < 10; i++) {
      final angle = i * math.pi / 5;
      final radius = i.isEven ? r : r * 0.54;
      vertices.addAll([
        x + math.sin(angle) * radius,
        y - math.cos(angle) * radius,
      ]);
    }
    poly(color, vertices, round: r * 0.12);
  }

  void home() {
    box(0xca4056, 33.5, 5, 7, 15, 2.5);
    box(0xff7964, 32.5, 4, 9, 4, 1.8);
    box(0xffb09a, 34, 4.6, 4, 1.6, 0.8);
    box(0xe99926, 7, 18, 34, 26, 5);
    box(0xffcf4a, 7, 17, 34, 24, 4);
    poly(0xffcf4a, [7.5, 19, 24, 7, 40.5, 19]);
    line(0xf6a52e, 5, [10, 23, 24, 12, 38, 23]);
    line(0xcf3850, 8, [5.5, 21, 22.5, 7.5, 25.5, 7.5, 42.5, 21]);
    line(0xff555a, 8, [5.5, 18.5, 22.5, 5.5, 25.5, 5.5, 42.5, 18.5]);
    line(0xff9583, 2.7, [8, 15.5, 17.5, 8.3]);
    box(0xffeb96, 10, 25, 3.5, 11, 1.75);
    box(0xffe78b, 15, 22, 18, 18, 8);
    box(0x1265b6, 16.5, 24, 15, 20, 7.5);
    box(0x1265b6, 16.5, 32, 15, 12, 0);
    box(0x2599e8, 18.5, 26, 13, 17, 6.5);
    box(0x2599e8, 18.5, 33, 13, 10, 0);
    dot(0xfff1aa, 27.5, 35, 1.6);
    box(0xbd7038, 14, 41, 20, 3.5, 1.75);
    box(0xfff4c0, 14, 40, 20, 2.7, 1.35);
  }

  void practice() {
    canvas.translate(24, 24);
    canvas.rotate(-math.pi / 4);
    box(0x427abf, -23, -4.5, 46, 10, 3.5);
    box(0x73d7ff, -23, -5, 46, 7.5, 3.5);
    box(0xd6f6ff, -7, -3.5, 14, 2.7, 1.35);
    for (final x in [-20.5, 13.0]) {
      box(0x5530ac, x, -9, 7.5, 20, 3.5);
      box(0x8150e9, x, -10.5, 7.5, 18.5, 3.5);
      box(0xb38cff, x + 1.5, -9, 4.5, 4, 2);
    }
    for (final x in [-15.5, 6.5]) {
      box(0x592dc3, x, -12, 9, 26, 4);
      box(0x9255fa, x, -14, 9, 24.5, 4);
      box(0xbe90ff, x + 1.5, -12.5, 6, 6.5, 2.5);
      box(0xe2caff, x + 2.5, -11.5, 4, 2.8, 1.4);
    }
  }

  void talk() {
    box(0x2269c8, 12, 13, 34, 27, 12);
    poly(0x2269c8, [33, 38, 41, 43, 40, 34], round: 2);
    box(0x2ca3fa, 14, 12, 32, 25, 11);
    poly(0x2ca3fa, [32, 35, 41, 40, 40, 31], round: 2);
    box(0x1381d8, 10, 12, 30, 23, 11);
    box(0x009d79, 2, 6, 35, 28, 12);
    poly(0x009d79, [8, 29, 7, 37, 19, 31], round: 2);
    box(0x19d495, 2, 4, 35, 27, 12);
    poly(0x19d495, [8, 26, 7, 34, 19, 28], round: 2);
    stroke(
      0x78edb8,
      3,
      Path()
        ..moveTo(7, 12)
        ..quadraticBezierTo(9, 8, 14, 8),
    );
    for (final x in [11.5, 19.5, 27.5]) {
      dot(0xffffff, x, 18, 2.65);
    }
  }

  Path crest() => Path()
    ..moveTo(21.5, 2.8)
    ..quadraticBezierTo(24, 1.7, 26.5, 2.8)
    ..lineTo(41, 8.3)
    ..quadraticBezierTo(44, 9.5, 44, 13)
    ..lineTo(44, 21)
    ..cubicTo(44, 33, 36, 40, 26, 45.3)
    ..quadraticBezierTo(24, 46.4, 22, 45.3)
    ..cubicTo(12, 40, 4, 33, 4, 21)
    ..lineTo(4, 13)
    ..quadraticBezierTo(4, 9.5, 7, 8.3)
    ..close();

  void insetCrest(int color, double scale, double dy) {
    canvas.save();
    canvas.translate(24, 24 + dy);
    canvas.scale(scale);
    canvas.translate(-24, -24);
    fill(color, crest());
    canvas.restore();
  }

  void league() {
    fill(0x4931aa, crest());
    insetCrest(0x8b64fa, 0.97, -0.7);
    insetCrest(0x5e3ae1, 0.79, -0.6);
    poly(0x7751f4, [24, 6.6, 39.5, 13, 24, 29, 8.5, 13]);
    line(0xb695ff, 2.6, [9, 10, 18.5, 6.4]);
    line(0xeba127, 4.5, [13, 29.5, 24, 37.5, 35, 29.5]);
    line(0xffda40, 4.5, [13, 28, 24, 36, 35, 28]);
    star(24, 19.5, 10, 0xc87428);
    star(24, 17.7, 10, 0xffcf28);
    poly(0xffec76, [24, 8, 24, 18, 14, 15, 20.5, 14], round: 0.75);
    line(0xfff6c0, 1.9, [23.7, 10.3, 21.5, 14.4]);
  }

  void quest() {
    box(0xc76722, 6, 6, 36, 40, 6);
    box(0xffa123, 6, 5, 36, 38, 6);
    box(0xe68919, 10, 11, 28, 30, 3);
    box(0xfff9da, 10, 9, 28, 30, 3);
    box(0xffffff, 10, 9, 28, 24, 3);
    poly(0xffffff, [10, 30, 36, 30, 30, 36, 13, 36], round: 1);
    poly(0xffcf53, [30, 32, 37, 32, 30, 39], round: 0.7);
    box(0x2679a8, 15, 6, 18, 8, 3);
    box(0x37b5df, 15, 4, 18, 7.5, 3);
    dot(0x37b5df, 24, 6, 4.8);
    dot(0xd7f6ff, 24, 5.4, 1.8);
    box(0x9de9f8, 17, 6, 4.5, 2, 1);
    for (final y in [19.5, 29.0]) {
      line(0x19bd71, 3.4, [14, y, 16.4, y + 2.3, 20, y - 2.4]);
      box(0x7dadc0, 23, y - 1.5, 10, 3, 1.5);
    }
  }

  void profile() {
    dot(0x228bde, 24, 24, 22);
    dot(0x60d8ff, 24, 22.5, 20.5);
    canvas.clipPath(Path()..addOval(const Rect.fromLTWH(2, 2, 44, 44)));
    oval(0x0ca184, 7, 33, 34, 23);
    oval(0x2ed89f, 9, 33, 30, 19);
    oval(0x099f86, 17, 32, 14, 8);
    box(0xed9056, 19, 28, 10, 10, 4);
    box(0x532e45, 8, 8, 32, 23, 10);
    for (final x in [10.5, 37.5]) {
      dot(0xef9552, x, 24.5, 4);
    }
    box(0xe2884e, 11, 10, 26, 25.5, 11.5);
    box(0xffbd77, 11, 9, 26, 24.5, 11.5);
    fill(
      0x532e45,
      Path()
        ..moveTo(8, 21)
        ..cubicTo(4, 9, 15, 5, 21, 5)
        ..cubicTo(26, 1, 34, 4, 38, 9)
        ..quadraticBezierTo(41, 14, 38, 22)
        ..quadraticBezierTo(34, 20, 31, 13)
        ..cubicTo(25, 20, 14, 15, 8, 21),
    );
    stroke(
      0x92534a,
      3.2,
      Path()
        ..moveTo(14, 12)
        ..quadraticBezierTo(17, 9, 22, 9),
    );
    for (final x in [18.5, 29.5]) {
      box(0x442a41, x - 1.75, 20, 3.5, 5.2, 1.75);
    }
    dot(0xff9367, 14.5, 26.2, 1.7);
    dot(0xff9367, 33.5, 26.2, 1.7);
    stroke(
      0x953d3b,
      2.2,
      Path()
        ..moveTo(21, 27.5)
        ..quadraticBezierTo(24, 30.7, 27, 27.5),
    );
  }

  void flame() {
    final outline = Path()
      ..moveTo(23, 1.8)
      ..cubicTo(25, 0, 37, 10, 35, 19)
      ..quadraticBezierTo(38, 18, 39, 15)
      ..cubicTo(40, 12, 44, 21, 43, 29)
      ..cubicTo(42, 40, 33, 46.5, 23.5, 46.5)
      ..cubicTo(12, 46.5, 4, 38.5, 4.5, 27)
      ..cubicTo(4.5, 20, 8, 15, 12, 12)
      ..cubicTo(15, 10, 12, 18, 16, 19)
      ..cubicTo(15, 12, 21, 9, 23, 1.8);
    fill(0xf65319, outline);
    canvas.save();
    canvas.clipPath(outline);
    oval(0xff861e, 2, -6, 43, 48);
    canvas.restore();
    fill(
      0xffbc20,
      Path()
        ..moveTo(24, 9)
        ..cubicTo(27, 11, 32, 19, 29, 26)
        ..quadraticBezierTo(32, 25, 34, 22)
        ..cubicTo(41, 34, 33, 44, 24, 44)
        ..cubicTo(14, 44, 9, 36, 12.5, 25)
        ..quadraticBezierTo(15, 29, 18, 29)
        ..cubicTo(16, 20, 24, 18, 24, 9),
    );
    fill(
      0xffed5b,
      Path()
        ..moveTo(24, 23)
        ..cubicTo(26, 28, 31, 30, 31, 35.5)
        ..cubicTo(31, 45, 16, 45, 16, 35.5)
        ..cubicTo(16, 31, 20, 30, 24, 23),
    );
    stroke(
      0xffcb56,
      2.6,
      Path()
        ..moveTo(20.5, 13)
        ..quadraticBezierTo(21, 11, 23, 8.5),
    );
  }

  void glint(double x, double y, double r, {int color = 0xffffff}) {
    fill(
      color,
      Path()
        ..moveTo(x, y - r)
        ..quadraticBezierTo(x + r * 0.18, y - r * 0.18, x + r, y)
        ..quadraticBezierTo(x + r * 0.18, y + r * 0.18, x, y + r)
        ..quadraticBezierTo(x - r * 0.18, y + r * 0.18, x - r, y)
        ..quadraticBezierTo(x - r * 0.18, y - r * 0.18, x, y - r),
    );
  }

  void gem() {
    final stone = points([11, 7, 37, 7, 45, 18, 24, 42, 3, 18])..close();
    fill(0x1471d9, stone);
    stroke(0x1471d9, 4, stone);
    final top = points([11, 6, 37, 6, 45, 17, 24, 40, 3, 17])..close();
    fill(0x1db5fd, top);
    stroke(0x1db5fd, 3, top);
    poly(0x69e4ff, [11, 6, 37, 6, 45, 17, 3, 17], round: 1.3);
    poly(0x10a1ff, [3, 18, 15, 18, 24, 41], round: 0.55);
    poly(0x1684ed, [33, 18, 45, 18, 24, 41], round: 0.55);
    poly(0x3cd6ff, [15, 18, 33, 18, 24, 40]);
    poly(0xa1f3ff, [15, 18, 24, 5, 33, 18]);
    poly(0x33c5ff, [24, 5, 36, 5, 33, 18]);
    poly(0x37b8ff, [12, 5, 24, 5, 15, 18]);
    glint(13, 14.5, 7.7);
    dot(0xe0ffff, 18.5, 9, 1.35);
  }

  Path flash() =>
      points([27, 4, 9, 25.5, 21, 25.5, 17, 42, 39, 18, 26, 18])..close();

  void energy() {
    canvas.translate(24, 24);
    canvas.rotate(math.pi / 8);
    canvas.translate(-24, -24);
    box(0x16956d, 17, 1.5, 14, 9, 3);
    box(0x7ce89c, 18, 1.5, 12, 4, 2);
    box(0x099570, 8, 6, 32, 39, 7.5);
    box(0x2fd47e, 8, 5.5, 32, 36, 7.5);
    box(0x67ed8f, 11.5, 8.5, 25, 19, 4.5);
    box(0xc2ffa8, 13, 9.5, 11, 3, 1.5);
    final mark = flash();
    canvas.translate(24, 25);
    canvas.scale(0.65);
    canvas.translate(-24, -23);
    fill(0x079d65, mark);
    stroke(0x079d65, 5, mark);
    canvas.translate(0, -2.5);
    fill(0xffffdd, mark);
    stroke(0xffffdd, 4, mark);
  }

  void infinity() {
    final loop = Path()
      ..moveTo(24, 23)
      ..cubicTo(30, 15, 32, 12, 36, 12)
      ..cubicTo(46, 12, 46, 34, 36, 34)
      ..cubicTo(28, 34, 21, 12, 12, 12)
      ..cubicTo(2, 12, 2, 34, 12, 34)
      ..cubicTo(16, 34, 19, 30, 24, 23);
    stroke(0x5033c7, 7.6, loop.shift(const Offset(0, 2.8)));
    stroke(0x9258ff, 7.6, loop);
    stroke(
      0x454cd0,
      7.6,
      Path()
        ..moveTo(16.5, 32)
        ..cubicTo(20, 29, 25, 20, 30, 15),
    );
    stroke(
      0x27baf4,
      7.6,
      Path()
        ..moveTo(5.2, 27)
        ..cubicTo(6.2, 32, 9, 34, 12, 34)
        ..cubicTo(20, 34, 27.5, 12, 36, 12)
        ..quadraticBezierTo(42, 12, 43, 21),
    );
    stroke(
      0x8beaff,
      2.3,
      Path()
        ..moveTo(28, 15.5)
        ..quadraticBezierTo(33, 9.5, 37, 10.6),
    );
    stroke(
      0xd6bdff,
      2.3,
      Path()
        ..moveTo(6, 15.5)
        ..quadraticBezierTo(9, 9, 14, 11),
    );
  }

  void chest({required bool open}) {
    if (open) {
      box(0xbe6023, 5, 4, 38, 24, 8);
      box(0xffbf29, 5, 3, 38, 23, 8);
      box(0x9b343b, 9, 6, 30, 20, 5);
      box(0x642848, 10, 10, 28, 14, 4);
      box(0x853246, 14, 9, 20, 4, 2);
      box(0xef8b31, 3, 18, 42, 10, 4);
      box(0x783344, 6, 19, 36, 9, 3);
      for (final x in [11.0, 19.0, 29.0, 37.0]) {
        dot(0xf29417, x, 21, 5);
        dot(0xffd83e, x, 20, 4.5);
        dot(0xfff59b, x - 0.7, 18.5, 2);
      }
      canvas.save();
      canvas.translate(13, 4.5);
      canvas.scale(0.46);
      gem();
      canvas.restore();
    } else {
      box(0xb74527, 3, 7, 42, 22, 10);
      box(0xffbf26, 3, 5, 42, 22, 10);
      box(0xe44e3a, 7, 5, 34, 21, 9);
      box(0xff7151, 8, 5, 32, 15, 9);
      box(0xffac7c, 15, 8, 17, 3, 1.5);
      box(0xc53a35, 7, 16, 34, 2.5, 1.2);
      for (final x in [10.0, 33.0]) {
        box(0xf28a17, x - 1, 6, 6, 18, 2.5);
        box(0xffcf34, x, 5, 5.5, 19, 2.5);
        box(0xffef92, x + 1, 7, 3, 6, 1.5);
      }
    }
    box(0xb24a22, 4, 24, 40, 20, 5);
    box(0xffb622, 4, 23, 40, 18, 4);
    box(0xd43f30, 9, 24, 30, 17, 2);
    box(0xf45a38, 10, 27, 28, 10, 1.5);
    line(0xca392c, 2.5, [10, 34, 38, 34]);
    box(0x963539, 4, 24, 40, 4.2, 1.7);
    box(0xd77c19, 2, 21.5, 44, 5.5, 2.5);
    box(0xffd33b, 2, 20.5, 44, 4.3, 2);
    box(0xffef94, 4, 21, 10, 2.2, 1.1);
    box(0xb85b22, 16.5, 20, 15, 17, 4.5);
    box(0xffcf34, 16.5, 19, 15, 15, 4);
    box(0xffeb78, 18, 20, 12, 4, 2);
    dot(0x612d43, 24, 25.5, 3);
    box(0x612d43, 22.3, 26, 3.4, 5.5, 1.3);
    if (open) {
      glint(7.5, 9, 7, color: 0xffd82e);
      glint(41, 7, 6, color: 0xffe547);
      glint(7.5, 9, 3.1);
    }
  }

  void trophy() {
    const gold = 0xffbe1d;
    final handles = Path()
      ..moveTo(11, 11)
      ..lineTo(6, 11)
      ..quadraticBezierTo(1, 11, 5.5, 19)
      ..quadraticBezierTo(9, 25, 16, 25)
      ..moveTo(37, 11)
      ..lineTo(42, 11)
      ..quadraticBezierTo(47, 11, 42.5, 19)
      ..quadraticBezierTo(39, 25, 32, 25);
    stroke(0xd37614, 4.6, handles.shift(const Offset(0, 1.4)));
    stroke(gold, 4.6, handles);
    box(0xe4870f, 20, 26, 8, 12, 2);
    box(0xffcd34, 23, 29, 4, 9, 1);
    box(0x663648, 11, 37, 26, 8, 3);
    box(0xa4543b, 12, 36, 24, 6, 2);
    box(0xffcc2c, 16, 34, 16, 4.5, 2);
    box(0xffe997, 19, 39.5, 10, 2.5, 1.25);
    final bowl = Path()
      ..moveTo(10, 7)
      ..lineTo(38, 7)
      ..lineTo(37, 18)
      ..cubicTo(35.5, 35.5, 12.5, 35.5, 11, 18)
      ..close();
    fill(0xe88412, bowl.shift(const Offset(0, 2)));
    fill(gold, bowl);
    fill(
      0xffd942,
      Path()
        ..moveTo(12, 8)
        ..lineTo(32, 8)
        ..cubicTo(32, 32, 16, 35, 12, 16),
    );
    box(0xe78a11, 8, 5, 32, 6, 3);
    box(0xffd431, 8, 3.5, 32, 5.5, 2.75);
    box(0xfff595, 11, 4.5, 12.5, 2.7, 1.35);
    star(24, 19.6, 6.5, 0xe48a13);
    star(24, 18.4, 6.5, 0xfff3a1);
    line(0xfff699, 2.3, [14, 13, 14.7, 17.5]);
  }

  void crown() {
    const body = [
      5.0,
      13.5,
      15.5,
      22.0,
      24.0,
      7.0,
      32.5,
      22.0,
      43.0,
      13.5,
      39.0,
      37.0,
      9.0,
      37.0,
    ];
    poly(0xe88019, body, round: 2.4);
    final face = points(body)..close();
    fill(0xffc225, face.shift(const Offset(0, -1)));
    stroke(0xffc225, 3.8, face.shift(const Offset(0, -1)));
    poly(0xffdc3b, [6, 16, 15, 22, 24, 8, 24, 35, 10, 35]);
    poly(0xffe575, [9.5, 20, 13.5, 23, 16, 33, 12, 33]);
    for (final center in const [
      Offset(5.5, 13),
      Offset(24, 6.5),
      Offset(42.5, 13),
    ]) {
      dot(0xe68917, center.dx, center.dy + 1, 4.4);
      dot(0xffd133, center.dx, center.dy, 4.5);
      dot(0xfff49f, center.dx - 1.1, center.dy - 1.4, 1.7);
    }
    poly(0xd3761c, [24, 17, 30, 25, 24, 33, 18, 25], round: 1.3);
    poly(0xfa425e, [24, 16, 29.5, 24, 24, 31.5, 18.5, 24], round: 1.2);
    poly(0xff9c9b, [24, 17, 24, 24, 19, 24]);
    poly(0xcf2355, [24, 24, 29.5, 24, 24, 31]);
    glint(22.4, 22, 3);
    box(0xcf671c, 7, 35, 34, 8, 4);
    box(0xffad1c, 7, 33.5, 34, 7, 3.5);
    box(0xffe46a, 8, 33.5, 32, 3.2, 1.6);
    box(0xfff8b7, 11, 34, 10, 2.1, 1);
  }

  void goldStar() {
    star(24, 27.5, 19.7, 0xe78815);
    star(24, 24.5, 19.7, 0xffc024);
    poly(0xffdc37, [
      24,
      5,
      30,
      17,
      42,
      19,
      31,
      24,
      24,
      24,
      13,
      35,
      15,
      26,
      5.5,
      18.5,
      18,
      17,
    ], round: 1.3);
    poly(0xffa41c, [24, 24, 34, 27, 35.5, 39.5, 24, 33.5]);
    line(0xfff59d, 3.7, [19, 17.5, 23.5, 9]);
    line(0xfff59d, 3.7, [9, 20, 13, 19.2]);
    glint(17, 19, 5.7);
  }

  void guide() {
    box(0x17766d, 6, 4, 36, 41, 6);
    box(0xffd67b, 9, 31, 31, 11, 3.5);
    box(0xfff9d7, 9, 33, 31, 7, 3);
    poly(0xf15841, [29, 37, 36, 37, 36, 45, 32.5, 42, 29, 45], round: 0.85);
    box(0x0b9c7b, 6, 4, 36, 33, 5);
    box(0x1cd198, 6, 3, 36, 31, 5);
    box(0x15b787, 6, 3, 9, 32, 4.5);
    box(0x79edbd, 9, 6.5, 2.8, 22, 1.4);
    dot(0x019775, 27, 19.5, 10.5);
    dot(0xffffda, 27, 18, 10.5);
    dot(0x9aeacb, 27, 18, 8);
    poly(0xf05148, [32, 12, 29.7, 20.5, 24.5, 15.8], round: 0.7);
    poly(0x16709e, [22, 24, 24.5, 15.8, 29.7, 20.5], round: 0.7);
    dot(0xffffff, 27, 18, 1.9);
  }

  void shield() {
    fill(0x126cc0, crest());
    insetCrest(0x5ad9ff, 0.98, -0.6);
    insetCrest(0x1588dc, 0.8, -0.5);
    insetCrest(0x16b6f1, 0.73, 0.3);
    fill(
      0x20cbfa,
      Path()
        ..moveTo(24, 7.8)
        ..lineTo(24, 40)
        ..quadraticBezierTo(8, 32, 9.5, 15)
        ..lineTo(10, 13),
    );
    line(0xb3faff, 2.5, [9, 10.4, 20, 6]);
    line(0x0c7dc6, 5.8, [15, 24, 21.5, 30.5, 33, 18]);
    line(0xffffff, 5.8, [15, 22.5, 21.5, 29, 33, 16.5]);
  }

  void heart() {
    final heart = Path()
      ..moveTo(24, 11)
      ..cubicTo(14, -2, -2, 8, 3, 22)
      ..cubicTo(5, 29, 15, 37, 21.2, 41)
      ..quadraticBezierTo(24, 43, 26.8, 41)
      ..cubicTo(33, 37, 43, 29, 45, 22)
      ..cubicTo(50, 8, 34, -2, 24, 11);
    fill(0xcd274c, heart.shift(const Offset(0, 2.8)));
    fill(0xff465e, heart);
    canvas.clipPath(heart);
    oval(0xff5d68, 1, 1, 41, 32);
    stroke(
      0xffa9a4,
      4,
      Path()
        ..moveTo(8, 17)
        ..quadraticBezierTo(9.5, 10.5, 15.5, 11),
    );
    dot(0xffb3ab, 9.5, 22, 1.65);
  }

  void medal() {
    poly(0x225dd1, [5, 5, 18, 5, 31, 22, 20, 27], round: 2);
    poly(0x338cf8, [5, 4, 18, 4, 29, 20, 19, 23], round: 1.5);
    poly(0x7bcdff, [10, 2.5, 14, 2.5, 24, 17, 20, 17]);
    poly(0x166ed7, [30, 5, 43, 5, 28, 27, 17, 23], round: 2);
    poly(0x22b4fe, [30, 4, 43, 4, 29, 23, 18, 21], round: 1.5);
    poly(0x81ecff, [34, 2.5, 38, 2.5, 29, 17, 25, 17]);
    dot(0xcb6c17, 24, 31, 15.2);
    dot(0xffcf2c, 24, 28.5, 15.4);
    dot(0xe98a12, 24, 28.5, 11.5);
    dot(0xffac15, 24, 29.5, 10.5);
    star(24, 29.8, 8.4, 0xdd7c15);
    star(24, 28, 8.4, 0xffee7b);
    stroke(
      0xfff392,
      2.5,
      Path()
        ..moveTo(12.5, 21.5)
        ..quadraticBezierTo(15, 17, 20, 15.8),
    );
  }

  void timer() {
    box(0x207ab6, 20, 4, 8, 10, 2);
    box(0xdf781b, 16, 2.5, 16, 6, 2.5);
    box(0xffc22a, 16, 1, 16, 5.5, 2.5);
    box(0xffed9b, 18, 1.8, 7, 2.1, 1);
    line(0x236fc9, 5, [35, 16, 39.5, 11.5]);
    line(0x48c7ff, 5.5, [37.5, 9.5, 42, 14]);
    dot(0x186ac3, 24, 27.5, 19);
    dot(0x21aff8, 24, 26, 19);
    dot(0x237cc4, 24, 25, 15.5);
    dot(0xf5fdff, 24, 26, 14.5);
    final sector = Path()
      ..moveTo(24, 26)
      ..lineTo(24, 11.5)
      ..arcTo(
        const Rect.fromLTWH(9.5, 11.5, 29, 29),
        -math.pi / 2,
        math.pi * 0.8,
        false,
      )
      ..close();
    fill(0xb9ebff, sector);
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2;
      dot(0x529cc7, 24 + 11.75 * math.sin(a), 26 + 11.75 * math.cos(a), 1.5);
    }
    line(0xf94158, 3.9, [21, 29, 31, 18.5]);
    dot(0xd63248, 24, 26.5, 4);
    dot(0xff555c, 24, 25.5, 4);
    dot(0xffc0a3, 23.5, 25, 1.5);
    stroke(
      0x94e9ff,
      2.6,
      Path()
        ..moveTo(10, 16.5)
        ..quadraticBezierTo(13, 12, 18, 10),
    );
  }

  void headphones() {
    final band = Path()
      ..moveTo(6, 29)
      ..lineTo(6, 22)
      ..cubicTo(6, 1, 42, 1, 42, 22)
      ..lineTo(42, 29);
    stroke(0x303da0, 7.2, band.shift(const Offset(0, 2)));
    stroke(0x5278f6, 7.2, band);
    stroke(
      0x98c7ff,
      2.8,
      Path()
        ..moveTo(7.5, 13.5)
        ..quadraticBezierTo(11, 6.7, 20, 5.3),
    );
    for (var i = 0; i < 2; i++) {
      canvas.save();
      if (i == 1) {
        canvas.translate(48, 0);
        canvas.scale(-1, 1);
      }
      box(0x2061b9, 1.8, 23.5, 13.2, 18.5, 6.5);
      box(0x20b8f7, 1.8, 22, 13.2, 17, 6.5);
      box(0x87ebff, 4.5, 25.5, 3, 7, 1.5);
      box(0x34299a, 9.2, 20, 9, 24.5, 4.5);
      box(0x7854ed, 9.2, 19.5, 9, 21.5, 4.5);
      box(0xb69cff, 11, 21, 5, 6, 2.5);
      canvas.restore();
    }
  }

  void microphone() {
    final stand = Path()
      ..moveTo(8, 20)
      ..cubicTo(8, 40, 40, 40, 40, 20);
    line(0x284993, 5.5, [24, 32, 24, 43]);
    line(0x284993, 5, [16, 43, 32, 43]);
    line(0x3a9bee, 4, [16, 41.5, 32, 41.5]);
    stroke(0x284993, 5, stand.shift(const Offset(0, 1.5)));
    stroke(0x39abef, 5, stand);
    box(0x5630aa, 13.5, 2.5, 21, 28, 10.5);
    box(0x9259ed, 13.5, 1.5, 21, 26, 10.5);
    box(0xb77bff, 16, 2, 15, 23, 7.5);
    stroke(
      0xe8c7ff,
      3,
      Path()
        ..moveTo(18.8, 8)
        ..quadraticBezierTo(20.5, 4.7, 24, 4.8),
    );
    for (final y in [11.5, 17.5]) {
      line(0x6733ba, 3.2, [14.5, y, 19, y]);
      line(0x6733ba, 3.2, [29, y, 33.5, y]);
    }
  }

  void radio() {
    line(0x657ca6, 3.5, [11, 16, 35, 4]);
    dot(0x405386, 35, 4, 2.7);
    box(0x3b427c, 30, 10, 10, 7, 2);
    box(0xc85123, 2, 15, 44, 30, 7);
    box(0xff9224, 2, 13, 44, 29, 7);
    box(0xffc24b, 3, 13, 42, 23, 6);
    box(0xffe397, 7, 14, 25, 2, 1);
    dot(0xf5821f, 16, 29, 10.5);
    dot(0x363974, 16, 28, 10.5);
    dot(0x6160ad, 16, 27, 8);
    dot(0x383b78, 16, 28, 4.5);
    dot(0x9a9fea, 15, 26.5, 2.1);
    box(0x3b427c, 29, 19, 13, 7, 2);
    box(0x91edf9, 30.5, 20.5, 10, 4, 1);
    box(0xef4054, 36, 20, 2, 5, 1);
    for (final x in [32.0, 39.0]) {
      dot(0xb54e2e, x, 34, 3.2);
      dot(0xfff7da, x, 32.5, 3.2);
    }
  }

  void book() {
    final cover = Path()
      ..moveTo(2, 12)
      ..quadraticBezierTo(13, 7, 24, 12)
      ..quadraticBezierTo(35, 7, 46, 12)
      ..lineTo(46, 38)
      ..quadraticBezierTo(46, 41, 42, 40)
      ..quadraticBezierTo(33, 38, 27, 42)
      ..quadraticBezierTo(24, 44, 21, 42)
      ..quadraticBezierTo(15, 38, 6, 40)
      ..quadraticBezierTo(2, 41, 2, 38)
      ..close();
    fill(0x185cbd, cover.shift(const Offset(0, 2)));
    fill(0x339ffa, cover);
    final page = Path()
      ..moveTo(24, 9)
      ..quadraticBezierTo(17, 3.5, 7, 6)
      ..quadraticBezierTo(5, 6.5, 5, 9)
      ..lineTo(5, 32)
      ..quadraticBezierTo(5, 34.5, 8, 34)
      ..quadraticBezierTo(17, 32, 24, 38)
      ..close();
    for (var i = 0; i < 2; i++) {
      canvas.save();
      if (i == 1) {
        canvas.translate(48, 0);
        canvas.scale(-1, 1);
      }
      fill(0x97d6ee, page.shift(const Offset(0, 2.5)));
      stroke(0xb8dfeb, 1.75, page);
      fill(i == 0 ? 0xfff9de : 0xfffff6, page);
      for (final y in [14.0, 20.5, 27.0]) {
        stroke(
          0x86b4c9,
          2.7,
          Path()
            ..moveTo(9.5, y)
            ..quadraticBezierTo(14, y - 1, 19, y + 1),
        );
      }
      canvas.restore();
    }
    line(0xf2d498, 2, [24, 10, 24, 37]);
    poly(0xec3b57, [31, 5, 38, 5, 38, 20, 34.5, 17, 31, 20], round: 0.8);
    box(0xff6c6d, 31, 4.5, 7, 8.5, 0.8);
  }

  void target() {
    dot(0xc6274a, 22, 26, 20.5);
    dot(0xfc4356, 22, 24, 20.5);
    dot(0xfff8e2, 22, 24, 15.5);
    dot(0xff4d5a, 22, 24, 11);
    dot(0xfff8e2, 22, 24, 6.5);
    dot(0xfc4056, 22, 24, 3.3);
    stroke(
      0xff9191,
      2.5,
      Path()
        ..moveTo(7, 14.5)
        ..quadraticBezierTo(10.5, 9, 16, 7),
    );
    line(0xb93947, 5, [22, 25, 37, 10]);
    line(0x146fb1, 4.8, [22, 23.5, 39, 7.5]);
    line(0x54dfff, 2.1, [22, 22.5, 38, 7]);
    poly(0x108e7d, [
      30.5,
      15,
      30.5,
      10,
      39,
      3,
      39,
      9,
      45,
      9,
      37,
      17,
    ], round: 1.15);
    poly(0x29d688, [30.5, 14, 30.5, 9, 38.5, 2, 38.5, 8], round: 1);
    poly(0x18bf9a, [32, 15, 39, 8, 45, 8, 37, 15], round: 1);
  }

  void bolt() {
    final shape = flash();
    final base = shape.shift(const Offset(0, 2.3));
    fill(0xe47b10, base);
    stroke(0xe47b10, 4, base);
    fill(0xffc224, shape);
    stroke(0xffc224, 4, shape);
    poly(0xffdf37, [26.5, 4, 20, 20.5, 38, 18, 9, 25.5], round: 1.3);
    poly(0xffde37, [22, 24, 32, 22.5, 18, 40], round: 0.5);
    line(0xfff6a2, 3.4, [15.6, 20, 23, 11.5]);
  }

  void snow() {
    final branch = Path()
      ..moveTo(0, 0)
      ..lineTo(0, -19)
      ..moveTo(-5, -15.5)
      ..lineTo(0, -10.5)
      ..lineTo(5, -15.5);
    for (final (color, offset) in const [(0x107fc8, 1.5), (0x39ceff, 0.0)]) {
      canvas.save();
      canvas.translate(24, 23.25 + offset);
      for (var i = 0; i < 6; i++) {
        stroke(color, 4.6, branch);
        canvas.rotate(math.pi / 3);
      }
      canvas.restore();
    }
    poly(0x76e6ff, [
      24,
      15,
      31.5,
      19,
      31.5,
      27.5,
      24,
      32,
      16.5,
      27.5,
      16.5,
      19,
    ]);
    poly(0x159fe3, [24, 18, 29, 20.5, 29, 26, 24, 29, 19, 26, 19, 20.5]);
    glint(24, 23.5, 5.8, color: 0xecffff);
    line(0xbcf6ff, 2, [24, 4.5, 24, 10]);
    line(0xbcf6ff, 2, [7.5, 13.5, 12, 16.1]);
  }

  void mistake() {
    final bubble = Path()
      ..moveTo(14, 4)
      ..lineTo(34, 4)
      ..quadraticBezierTo(45, 4, 45, 15)
      ..lineTo(45, 25)
      ..quadraticBezierTo(45, 36, 34, 36)
      ..lineTo(23, 36)
      ..lineTo(13, 42.5)
      ..quadraticBezierTo(10, 44, 10.5, 41)
      ..lineTo(11, 35.5)
      ..quadraticBezierTo(3, 34, 3, 25)
      ..lineTo(3, 15)
      ..quadraticBezierTo(3, 4, 14, 4);
    fill(0xc62c4c, bubble.shift(const Offset(0, 2.7)));
    fill(0xff5060, bubble);
    stroke(
      0xff9d91,
      3.5,
      Path()
        ..moveTo(8, 13)
        ..quadraticBezierTo(9, 8, 15, 8),
    );
    for (final (color, y) in const [(0xd6334d, 2.2), (0xffffff, 0.0)]) {
      line(color, 5.7, [17, 13 + y, 31, 27 + y]);
      line(color, 5.7, [31, 13 + y, 17, 27 + y]);
    }
  }

  void words() {
    canvas.save();
    canvas.translate(20, 21.5);
    canvas.rotate(-0.25);
    box(0x643ab7, -15.5, -16, 31, 34, 5.5);
    box(0xa560f6, -15.5, -17, 31, 31.5, 5.5);
    box(0xd8abff, -12.5, -14.5, 17, 3.3, 1.6);
    canvas.restore();
    canvas.translate(27, 27);
    canvas.rotate(0.13);
    box(0x137db9, -16.5, -16.5, 33, 34, 5.5);
    box(0x20b8ef, -16.5, -17.5, 33, 32.5, 5.5);
    box(0xf8ffff, -13, -14.2, 26, 25.8, 3.2);
    box(0xb3ebff, -10, -11.3, 20, 11, 2.5);
    dot(0xffb828, 5.8, -7.8, 2.4);
    poly(0x16c290, [-9.5, -1, -4, -8.5, 0.5, -3, 3, -5, 9, -1], round: 0.8);
    box(0x4485bf, -10, 2.5, 20, 2.7, 1.35);
    box(0x72b9da, -10, 7, 12, 2.5, 1.25);
  }
}

/// The shared gradient badge for unlimited energy and lesson attempts.
class EnergyBadge extends StatelessWidget {
  const EnergyBadge({super.key, this.width = 60});

  final double width;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(width, width * .4), painter: const _EnergyBadge());
}

class _EnergyBadge extends CustomPainter {
  const _EnergyBadge();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 60, size.height / 24);
    final badge = Path()
      ..moveTo(12, 1)
      ..lineTo(54, 1)
      ..quadraticBezierTo(61, 1, 58, 8)
      ..lineTo(53, 19)
      ..quadraticBezierTo(51, 23, 47, 23)
      ..lineTo(6, 23)
      ..quadraticBezierTo(-1, 23, 2, 16)
      ..lineTo(7, 5)
      ..quadraticBezierTo(9, 1, 12, 1)
      ..close();
    const gradient = LinearGradient(
      begin: Alignment.bottomLeft,
      end: Alignment.topRight,
      colors: [
        Color(0xff18e6b0),
        Color(0xff168cf9),
        Color(0xff6849fa),
        Color(0xffd155ff),
      ],
      stops: [0, .38, .70, 1],
    );
    canvas.drawPath(
      badge,
      Paint()
        ..shader = gradient.createShader(const Rect.fromLTWH(0, 0, 60, 24)),
    );
    final loop = Path()
      ..moveTo(30, 12)
      ..cubicTo(33, 8, 36, 6.5, 39, 6.5)
      ..cubicTo(46, 6.5, 44, 17.5, 37, 17.5)
      ..cubicTo(31, 17.5, 29, 6.5, 23, 6.5)
      ..cubicTo(16, 6.5, 14, 17.5, 21, 17.5)
      ..cubicTo(24, 17.5, 27, 16, 30, 12);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.3;
    canvas.drawPath(
      loop.shift(const Offset(0, 1.4)),
      stroke..color = const Color(0x66411aad),
    );
    canvas.drawPath(loop, stroke..color = Colors.white);
    final spark = Path()
      ..moveTo(14, 5)
      ..lineTo(9, 10)
      ..lineTo(11.8, 10)
      ..lineTo(10, 14)
      ..lineTo(15, 8)
      ..lineTo(12.5, 8)
      ..close();
    canvas.drawPath(spark, Paint()..color = const Color(0xffaffff2));
    canvas.drawPath(
      spark.shift(const Offset(35, 5)),
      Paint()..color = const Color(0xffeed3ff),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EnergyBadge oldDelegate) => false;
}
