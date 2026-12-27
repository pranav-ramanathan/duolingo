import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

enum FoxPose { wave, cheer, think, read, speak, listen, rest }

/// Senda's illustrated companion. The parent supplies any instructional text.
class SendaFox extends StatefulWidget {
  const SendaFox({
    super.key,
    this.size = 128,
    this.pose = FoxPose.wave,
    this.animate = true,
  });

  final double size;
  final FoxPose pose;
  final bool animate;

  @override
  State<SendaFox> createState() => _SendaFoxState();
}

class _SendaFoxState extends State<SendaFox>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..addStatusListener(_scheduleNext);
  Timer? _pause;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didUpdateWidget(SendaFox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate != oldWidget.animate || widget.pose != oldWidget.pose) {
      _syncMotion();
    }
  }

  void _syncMotion() {
    _pause?.cancel();
    _motion.reset();
    if (widget.animate &&
        TickerMode.of(context) &&
        !MediaQuery.disableAnimationsOf(context)) {
      unawaited(_motion.forward());
    }
  }

  void _scheduleNext(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _pause = Timer(const Duration(milliseconds: 2450), () {
        unawaited(_motion.forward(from: 0));
      });
    }
  }

  @override
  void dispose() {
    _pause?.cancel();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _FoxPainter(widget.pose, _motion),
      ),
    );
  }
}

class _FoxPainter extends CustomPainter {
  _FoxPainter(this.pose, this.motion) : super(repaint: motion);

  final FoxPose pose;
  final Animation<double> motion;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 256;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.translate(-128, -128);
    _FoxArt(canvas, pose, motion.value).draw();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FoxPainter oldDelegate) =>
      oldDelegate.pose != pose || oldDelegate.motion != motion;
}

const _fur = Color(0xFF0EC6AA);
const _light = Color(0xFF49E1BD);
const _mint = Color(0xFF89F1D0);
const _shade = Color(0xFF00A899);
const _teal = Color(0xFF008782);
const _paw = Color(0xFF05666C);
const _deep = Color(0xFF084E5B);
const _cream = Color(0xFFFFFEF6);
const _ice = Color(0xFFC2EDE6);
const _ink = Color(0xFF342636);
const _cocoa = Color(0xFF693939);
const _coral = Color(0xFFFF806F);
const _peach = Color(0xFFFFB39A);
const _sun = Color(0xFFFFC226);
const _honey = Color(0xFFFF9415);
const _amber = Color(0xFFEC6C15);
const _lemon = Color(0xFFFFE776);

/// All artwork shares a 256-unit square. The head and props have local origins
/// so the same features can turn and tilt together without stretching.
class _FoxArt {
  _FoxArt(this.c, this.pose, this.phase);

  final Canvas c;
  final FoxPose pose;
  final double phase;
  final _paint = Paint();

  late final double lift = math.pow(math.sin(math.pi * phase), 2).toDouble();
  late final double sway = lift * math.sin(math.pi * 4 * phase);
  late final double eyeOpen =
      (1 - math.cos(math.pi * ((phase - 0.42).abs() / 0.052).clamp(0.0, 1.0))) /
      2;

  void _fill(Color color, Path path) {
    c.drawPath(path, _paint..color = color);
  }

  void _line(Color color, double width, Path path) {
    _paint
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    c.drawPath(path, _paint);
    _paint.style = PaintingStyle.fill;
  }

  void _oval(Color color, double x, double y, double rx, double ry) {
    c.drawOval(
      Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2),
      _paint..color = color,
    );
  }

  void _at(double x, double y, [double angle = 0]) {
    c.save();
    c.translate(x, y);
    c.rotate(angle);
  }

  void draw() {
    final jumping = pose == FoxPose.cheer;
    final resting = pose == FoxPose.rest;
    _oval(
      const Color(0x240B736B),
      126,
      231,
      jumping ? 55 - lift * 8 : (resting ? 102 : 89),
      jumping ? 7 : 11,
    );
    _at(0, jumping ? -5 * lift : 0);
    if (!resting) {
      _tail();
      _feet();
      if (jumping) _cheeringArms();
      _body();
      _scarfEnds();
    }
    switch (pose) {
      case FoxPose.wave:
        _lowArm();
        _wave();
        _portrait(125, 101, -0.06);
      case FoxPose.cheer:
        _portrait(128, 105, -0.07);
        _confetti();
      case FoxPose.think:
        _portrait(124, 101, 0.085);
        _think();
      case FoxPose.read:
        _portrait(130, 106, 0.035);
        _book();
      case FoxPose.speak:
        _lowArm();
        _speak();
        _portrait(117, 101, -0.055);
      case FoxPose.listen:
        _lowArm();
        _portrait(126, 105, 0.155);
        _listen();
      case FoxPose.rest:
        _rest();
    }
    c.restore();
  }

  void _portrait(double x, double y, double tilt) {
    _scarf();
    _head(x, y - 2.5 * lift, tilt + sway * 0.018);
  }

  void _tail() {
    _at(103, 204, 0.065 * sway + 0.035 * lift);
    c.translate(-103, -204);
    _fill(
      _teal,
      Path()
        ..moveTo(125, 197)
        ..cubicTo(112, 234, 46, 235, 24, 205)
        ..cubicTo(10, 183, 12, 151, 18, 138)
        ..cubicTo(33, 152, 65, 137, 84, 166)
        ..quadraticBezierTo(92, 186, 125, 197),
    );
    _fill(
      _shade,
      Path()
        ..moveTo(110, 192)
        ..cubicTo(84, 224, 35, 216, 19, 190)
        ..quadraticBezierTo(10, 166, 18, 138)
        ..cubicTo(33, 152, 65, 137, 84, 166)
        ..quadraticBezierTo(92, 186, 110, 192),
    );
    _fill(
      _fur,
      Path()
        ..moveTo(24, 143)
        ..cubicTo(68, 140, 78, 159, 89, 176)
        ..quadraticBezierTo(73, 164, 62, 172)
        ..quadraticBezierTo(57, 176, 63, 180)
        ..quadraticBezierTo(41, 182, 24, 169)
        ..close()
        ..moveTo(32, 174)
        ..quadraticBezierTo(42, 194, 73, 193)
        ..lineTo(65, 198)
        ..quadraticBezierTo(78, 199, 93, 187)
        ..cubicTo(82, 211, 35, 210, 32, 174),
    );
    _fill(
      _ice,
      Path()
        ..moveTo(12, 131)
        ..quadraticBezierTo(13, 125, 20, 130)
        ..cubicTo(34, 143, 58, 134, 78, 156)
        ..quadraticBezierTo(62, 151, 54, 162)
        ..lineTo(61, 162)
        ..quadraticBezierTo(42, 172, 42, 191)
        ..lineTo(36, 183)
        ..quadraticBezierTo(32, 191, 34, 205)
        ..cubicTo(11, 192, 5, 163, 12, 131),
    );
    _fill(
      _cream,
      Path()
        ..moveTo(15, 135)
        ..quadraticBezierTo(16, 131, 21, 135)
        ..cubicTo(38, 146, 55, 138, 72, 153)
        ..quadraticBezierTo(58, 149, 48, 165)
        ..lineTo(53, 165)
        ..quadraticBezierTo(40, 171, 39, 181)
        ..lineTo(33, 173)
        ..quadraticBezierTo(29, 180, 29, 188)
        ..quadraticBezierTo(10, 166, 15, 135),
    );
    c.restore();
  }

  void _feet() {
    final jump = pose == FoxPose.cheer;
    final sit = pose == FoxPose.read;
    for (final side in [-1, 1]) {
      final left = side == -1;
      _at(
        133 + side * (jump || sit ? 31.0 : 20.0),
        jump ? (left ? 197 : 192) : 208,
        jump ? -side * (left ? 0.65 : 1.08) : (sit ? -side * 0.35 : 0),
      );
      if (left) c.scale(-1, 1);
      _fill(
        _teal,
        Path()
          ..moveTo(-14, -15)
          ..lineTo(13, -18)
          ..lineTo(13, 13)
          ..lineTo(-14, 13),
      );
      _fill(
        _deep,
        Path()
          ..moveTo(-14, 4)
          ..quadraticBezierTo(-2, 7, 13, 2)
          ..cubicTo(14, 8, 24, 5, 24, 17)
          ..quadraticBezierTo(24, 24, 16, 24)
          ..lineTo(-7, 24)
          ..quadraticBezierTo(-15, 24, -14, 16),
      );
      _fill(
        _paw,
        Path()
          ..moveTo(-14, 4)
          ..quadraticBezierTo(-2, 7, 13, 2)
          ..cubicTo(14, 8, 24, 5, 24, 17)
          ..quadraticBezierTo(24, 19, 16, 19)
          ..lineTo(-2, 19)
          ..quadraticBezierTo(-13, 18, -14, 4),
      );
      _line(
        _teal,
        3,
        Path()
          ..moveTo(12, 10)
          ..quadraticBezierTo(17, 10, 18, 14),
      );
      c.restore();
    }
  }

  void _body() {
    _fill(
      _teal,
      Path()
        ..moveTo(113, 138)
        ..cubicTo(83, 166, 80, 215, 116, 215)
        ..lineTo(155, 215)
        ..cubicTo(194, 210, 170, 149, 153, 139),
    );
    _fill(
      _shade,
      Path()
        ..moveTo(110, 141)
        ..cubicTo(93, 154, 86, 191, 110, 202)
        ..cubicTo(131, 211, 170, 210, 175, 185)
        ..quadraticBezierTo(173, 155, 151, 137),
    );
    _fill(
      _fur,
      Path()
        ..moveTo(108, 155)
        ..cubicTo(102, 175, 110, 201, 149, 204)
        ..quadraticBezierTo(174, 199, 175, 185)
        ..quadraticBezierTo(171, 159, 151, 145),
    );
    _fill(
      _ice,
      Path()
        ..moveTo(115, 154)
        ..cubicTo(129, 174, 106, 192, 130, 203)
        ..cubicTo(151, 213, 174, 198, 162, 175)
        ..lineTo(155, 159),
    );
    _fill(
      _cream,
      Path()
        ..moveTo(127, 161)
        ..cubicTo(131, 174, 114, 193, 137, 199)
        ..cubicTo(151, 203, 168, 194, 162, 175)
        ..lineTo(155, 159),
    );
  }

  void _scarfEnds() {
    _at(103, 153, sway * 0.1);
    _fill(
      _amber,
      Path()
        ..moveTo(1, -5)
        ..quadraticBezierTo(-20, 4, -31, 24)
        ..quadraticBezierTo(-35, 34, -29, 35)
        ..lineTo(-14, 36)
        ..quadraticBezierTo(-9, 36, -6, 26)
        ..lineTo(9, 6),
    );
    _fill(
      _honey,
      Path()
        ..moveTo(4, -9)
        ..cubicTo(-22, -3, -32, 13, -53, 4)
        ..quadraticBezierTo(-58, 3, -57, 9)
        ..lineTo(-54, 18)
        ..lineTo(-59, 23)
        ..quadraticBezierTo(-63, 27, -56, 29)
        ..cubicTo(-28, 38, -16, 14, 5, 13),
    );
    _fill(
      _sun,
      Path()
        ..moveTo(4, -9)
        ..cubicTo(-22, -3, -32, 13, -53, 4)
        ..quadraticBezierTo(-58, 3, -57, 9)
        ..lineTo(-54, 18)
        ..lineTo(-59, 23)
        ..cubicTo(-30, 33, -13, 7, 1, 8),
    );
    _line(
      _lemon,
      5,
      Path()
        ..moveTo(-45, 10)
        ..quadraticBezierTo(-41, 17, -45, 25),
    );
    c.restore();
  }

  void _scarf() {
    _at(0, 3);
    _fill(
      _amber,
      Path()
        ..moveTo(94, 135)
        ..quadraticBezierTo(81, 151, 98, 160)
        ..quadraticBezierTo(134, 180, 169, 158)
        ..quadraticBezierTo(181, 151, 168, 135),
    );
    _fill(
      _sun,
      Path()
        ..moveTo(94, 133)
        ..quadraticBezierTo(85, 148, 101, 156)
        ..quadraticBezierTo(134, 174, 168, 153)
        ..quadraticBezierTo(179, 146, 168, 133),
    );
    _line(
      _lemon,
      4,
      Path()
        ..moveTo(127, 160)
        ..quadraticBezierTo(143, 162, 159, 154),
    );
    _oval(_honey, 99, 151, 14, 14);
    _oval(_sun, 97, 149, 12, 12);
    _oval(_lemon, 92, 151, 3, 4);
    c.restore();
  }

  void _ear({required bool right}) {
    c.save();
    if (!right) c.scale(-1, 1);
    final turn = switch (pose) {
      FoxPose.listen => right ? 0.22 : -0.14,
      FoxPose.rest => right ? 0.32 : 0.19,
      FoxPose.read => 0.075,
      _ => right ? 0.0 : -0.055,
    };
    c.translate(52, -24);
    c.rotate(turn + 0.035 * sway);
    c.translate(-52, 24);
    _fill(
      _shade,
      Path()
        ..moveTo(21, -42)
        ..cubicTo(34, -62, 60, -83, 76, -84)
        ..cubicTo(85, -84, 80, -26, 67, -7)
        ..lineTo(49, -18),
    );
    _fill(
      _fur,
      Path()
        ..moveTo(21, -42)
        ..cubicTo(34, -62, 60, -83, 76, -84)
        ..quadraticBezierTo(80, -84, 80, -71)
        ..quadraticBezierTo(72, -33, 64, -20),
    );
    _fill(
      _light,
      Path()
        ..moveTo(27, -49)
        ..cubicTo(42, -69, 65, -84, 76, -84)
        ..quadraticBezierTo(79, -84, 79, -79)
        ..quadraticBezierTo(60, -77, 35, -47),
    );
    _fill(
      _teal,
      Path()
        ..moveTo(34, -43)
        ..quadraticBezierTo(54, -68, 68, -70)
        ..cubicTo(75, -73, 71, -37, 62, -21),
    );
    _fill(
      _coral,
      Path()
        ..moveTo(36, -41)
        ..quadraticBezierTo(56, -67, 68, -67)
        ..quadraticBezierTo(74, -66, 62, -22),
    );
    _fill(
      _peach,
      Path()
        ..moveTo(37, -40)
        ..quadraticBezierTo(49, -57, 62, -59)
        ..quadraticBezierTo(68, -60, 61, -26),
    );
    _fill(
      _cream,
      Path()
        ..moveTo(37, -38)
        ..quadraticBezierTo(43, -46, 53, -47)
        ..lineTo(50, -40)
        ..quadraticBezierTo(59, -44, 62, -43)
        ..lineTo(60, -35)
        ..lineTo(67, -36)
        ..quadraticBezierTo(68, -28, 58, -19),
    );
    c.restore();
  }

  void _head(double x, double y, double tilt) {
    _at(x, y, tilt);
    _ear(right: false);
    _ear(right: true);
    _fill(
      _shade,
      Path()
        ..moveTo(-70, -13)
        ..cubicTo(-55, -66, 51, -70, 69, -14)
        ..quadraticBezierTo(74, 2, 83, 8)
        ..lineTo(72, 22)
        ..quadraticBezierTo(0, 61, -72, 22)
        ..lineTo(-83, 8)
        ..quadraticBezierTo(-74, 1, -70, -13),
    );
    _fill(
      _fur,
      Path()
        ..moveTo(-68, -17)
        ..cubicTo(-48, -65, 51, -68, 69, -14)
        ..quadraticBezierTo(74, 2, 83, 8)
        ..lineTo(73, 19)
        ..quadraticBezierTo(29, 36, -64, 22)
        ..quadraticBezierTo(-75, 7, -68, -17),
    );
    _fill(
      _light,
      Path()
        ..moveTo(-62, -27)
        ..cubicTo(-43, -51, -12, -51, -2, -53)
        ..quadraticBezierTo(-2, -59, -10, -64)
        ..quadraticBezierTo(-12, -66, -7, -66)
        ..quadraticBezierTo(6, -66, 14, -57)
        ..quadraticBezierTo(18, -61, 28, -60)
        ..quadraticBezierTo(32, -59, 29, -56)
        ..lineTo(25, -51)
        ..quadraticBezierTo(44, -47, 58, -33)
        ..cubicTo(39, -42, 19, -43, 3, -35)
        ..lineTo(5, -41)
        ..quadraticBezierTo(-4, -37, -16, -37)
        ..lineTo(-11, -43)
        ..quadraticBezierTo(-44, -43, -62, -27),
    );
    _line(
      _mint,
      4,
      Path()
        ..moveTo(-32, -42)
        ..quadraticBezierTo(-22, -46, -14, -46),
    );
    _oval(_mint, -40, -38, 2.5, 2.5);

    _fill(
      _ice,
      Path()
        ..moveTo(-83, 8)
        ..quadraticBezierTo(-72, 14, -54, 10)
        ..quadraticBezierTo(-44, 8, -29, 18)
        ..quadraticBezierTo(0, -11, 28, 18)
        ..quadraticBezierTo(44, 8, 54, 10)
        ..quadraticBezierTo(72, 14, 83, 8)
        ..quadraticBezierTo(86, 11, 76, 16)
        ..quadraticBezierTo(82, 18, 81, 20)
        ..cubicTo(70, 42, 24, 53, 0, 53)
        ..cubicTo(-28, 53, -71, 42, -81, 20)
        ..quadraticBezierTo(-82, 18, -76, 16)
        ..quadraticBezierTo(-86, 11, -83, 8),
    );
    _fill(
      _cream,
      Path()
        ..moveTo(-83, 8)
        ..quadraticBezierTo(-72, 14, -54, 10)
        ..quadraticBezierTo(-44, 8, -29, 18)
        ..quadraticBezierTo(0, -11, 28, 18)
        ..quadraticBezierTo(44, 8, 54, 10)
        ..quadraticBezierTo(72, 14, 83, 8)
        ..quadraticBezierTo(86, 11, 73, 17)
        ..lineTo(79, 20)
        ..cubicTo(52, 42, 21, 48, 1, 48)
        ..cubicTo(-18, 48, -51, 42, -79, 20)
        ..lineTo(-73, 17)
        ..quadraticBezierTo(-85, 11, -83, 8),
    );
    for (final side in [-1, 1]) {
      _at(51.0 * side, 21, -side * 0.17);
      _oval(_peach, 0, 0, 10, 4.8);
      _oval(_cream, -3, -1, 2.3, 1.2);
      c.restore();
    }
    final turn = switch (pose) {
      FoxPose.speak => 9.0,
      FoxPose.listen => -4.0,
      FoxPose.think => 4.0,
      _ => 0.0,
    };
    _at(turn, pose == FoxPose.read ? 3 : 0);
    _eye(-1);
    _eye(1);
    _mouth();
    _fill(
      _ink,
      Path()
        ..moveTo(-10, 11)
        ..cubicTo(-9, 7, 9, 7, 10, 11)
        ..cubicTo(12, 16, 4, 22, 0, 22)
        ..cubicTo(-4, 22, -12, 16, -10, 11),
    );
    _oval(const Color(0xFF85565C), -3, 12, 3.8, 1.8);
    c.restore();
    c.restore();
  }

  void _eye(int side) {
    final right = side == 1;
    final (dx, dy) = switch (pose) {
      FoxPose.read => (0.0, 5.0),
      FoxPose.think => (2.9, -3.4),
      FoxPose.speak => (2.9, -0.5),
      FoxPose.listen => (2.9, -2.0),
      _ => (0.0, 0.0),
    };
    final (brow, angle) = switch (pose) {
      FoxPose.think => right ? (-33.0, 0.05) : (-29.5, 0.30),
      FoxPose.listen => right ? (-33.0, -0.1) : (-31.0, -0.28),
      FoxPose.read => (-30.0, -side * 0.16),
      FoxPose.cheer => (-22.0, side * 0.24),
      FoxPose.rest => (-19.0, side * 0.33),
      _ => right ? (-33.0, 0.20) : (-31.0, -0.26),
    };
    _at(side * 28.0, -1);
    _at(0, brow - lift, angle);
    _line(
      _cocoa,
      6.5,
      Path()
        ..moveTo(-9, 2)
        ..quadraticBezierTo(0, -3.5, 9, 1),
    );
    c.restore();
    if (pose == FoxPose.rest) {
      _line(
        _ink,
        5.8,
        Path()
          ..moveTo(-13, 0)
          ..cubicTo(-7, 10, 7, 10, 13, 0),
      );
    } else if (pose == FoxPose.cheer) {
      _line(
        _ink,
        7,
        Path()
          ..moveTo(-13, 4)
          ..cubicTo(-9, -11, 9, -11, 13, 4),
      );
    } else {
      final open = eyeOpen;
      if (open > 0.07) {
        // Clip the iris as the lids close so the pupil stays round.
        final lid = Rect.fromCenter(
          center: Offset(0, 3 * (1 - open)),
          width: 35,
          height: 44 * open,
        );
        c.drawOval(lid, _paint..color = _cream);
        if (open < 1) {
          c.save();
          c.clipPath(Path()..addOval(lid));
        }
        final pupil = dx - side * 2.5;
        _oval(_ink, pupil, dy, 11.8, 16);
        _oval(_cocoa, pupil, dy + 8.6, 7.8, 5.6);
        _oval(const Color(0xFFFFFFFF), pupil - 3.5, dy - 7, 4.3, 4.6);
        _oval(const Color(0xFFFFFFFF), pupil + 4, dy + 3.8, 1.9, 2);
        if (open < 1) c.restore();
      }
      if (open < 0.35) {
        _line(
          _ink,
          5 * (1 - open / 0.35),
          Path()
            ..moveTo(-12, 3)
            ..quadraticBezierTo(0, 0, 12, 3),
        );
      }
    }
    c.restore();
  }

  void _mouth() {
    if (pose == FoxPose.think) {
      _line(
        _ink,
        3.7,
        Path()
          ..moveTo(-7, 32)
          ..quadraticBezierTo(-1, 29, 6, 32),
      );
    } else if (pose == FoxPose.rest ||
        pose == FoxPose.read ||
        pose == FoxPose.listen) {
      _line(
        _ink,
        3.8,
        Path()
          ..moveTo(-11, 27)
          ..quadraticBezierTo(-1, 37, 12, 26),
      );
    } else {
      _at(0, 24);
      if (pose == FoxPose.cheer) c.scale(1.17, 1.28);
      if (pose == FoxPose.speak) c.scale(0.67, 1 + sway * 0.25);
      _fill(
        _ink,
        Path()
          ..moveTo(-15, 2)
          ..quadraticBezierTo(-16, -1, -12, 0)
          ..quadraticBezierTo(0, 4, 12, 0)
          ..quadraticBezierTo(16, -1, 15, 2)
          ..cubicTo(12, 20, -11, 20, -15, 2),
      );
      _fill(
        _coral,
        Path()
          ..moveTo(-10, 11)
          ..quadraticBezierTo(-4, 4, 9, 11)
          ..quadraticBezierTo(0, 20, -10, 11),
      );
      c.restore();
    }
  }

  void _lowArm() {
    _fill(
      _teal,
      Path()
        ..moveTo(97, 158)
        ..cubicTo(80, 163, 74, 182, 84, 198)
        ..quadraticBezierTo(104, 204, 106, 186)
        ..quadraticBezierTo(101, 171, 111, 162),
    );
    _fill(
      _fur,
      Path()
        ..moveTo(96, 159)
        ..quadraticBezierTo(78, 164, 81, 186)
        ..lineTo(97, 184)
        ..quadraticBezierTo(94, 171, 105, 163),
    );
    _at(94, 190, -0.34);
    _oval(_paw, 1, 2, 13.5, 14);
    _oval(_teal, -2, -1, 11.5, 11);
    _line(
      _shade,
      3,
      Path()
        ..moveTo(-9, -3)
        ..quadraticBezierTo(-10, 1, -7, 4),
    );
    c.restore();
  }

  void _palm() {
    _fill(
      _paw,
      Path()
        ..moveTo(-13, 10)
        ..cubicTo(-25, 1, -22, -10, -15, -8)
        ..cubicTo(-16, -19, -9, -22, -5, -17)
        ..cubicTo(-1, -25, 7, -22, 8, -16)
        ..cubicTo(18, -21, 22, -7, 15, 8)
        ..cubicTo(10, 20, -8, 20, -13, 10),
    );
    _fill(
      _teal,
      Path()
        ..moveTo(-13, 10)
        ..cubicTo(-25, 1, -22, -10, -15, -8)
        ..cubicTo(-16, -19, -9, -22, -5, -17)
        ..cubicTo(-1, -25, 7, -22, 8, -16)
        ..cubicTo(18, -21, 19, -6, 11, 5)
        ..quadraticBezierTo(1, 16, -13, 10),
    );
    _oval(_peach, -1, 3, 7.5, 6);
    _oval(_peach, -9, -10, 3, 3.8);
    _oval(_peach, 1, -13, 3, 3.8);
    _oval(_peach, 11, -9, 3, 3.8);
  }

  void _wave() {
    _at(165, 170, 0.11 * sway);
    _fill(
      _teal,
      Path()
        ..moveTo(-11, -6)
        ..cubicTo(-8, 27, 52, 22, 65, -27)
        ..lineTo(40, -36)
        ..quadraticBezierTo(19, -12, -2, -14),
    );
    _fill(
      _fur,
      Path()
        ..moveTo(-4, -10)
        ..quadraticBezierTo(18, 19, 57, -29)
        ..lineTo(40, -36)
        ..quadraticBezierTo(21, -13, 0, -15),
    );
    _line(
      _light,
      4,
      Path()
        ..moveTo(20, -14)
        ..quadraticBezierTo(28, -18, 32, -24),
    );
    _at(58, -33, 0.25 + 0.31 * sway);
    _palm();
    c.restore();
    c.restore();
    _line(
      _sun,
      5,
      Path()
        ..moveTo(223, 91)
        ..lineTo(228 + 2 * lift, 82)
        ..moveTo(234, 100)
        ..lineTo(243 + 2 * lift, 95),
    );
  }

  void _cheeringArms() {
    for (final side in [-1, 1]) {
      _at(130, 154);
      if (side < 0) c.scale(-1, 1);
      _fill(
        _teal,
        Path()
          ..moveTo(24, 19)
          ..cubicTo(63, 40, 97, -1, 106, -42)
          ..lineTo(85, -45)
          ..quadraticBezierTo(60, -3, 22, -8),
      );
      _fill(
        _fur,
        Path()
          ..moveTo(26, 8)
          ..quadraticBezierTo(79, 18, 99, -40)
          ..lineTo(85, -45)
          ..lineTo(35, -8),
      );
      _at(96, -44, 0.34 + sway * 0.08);
      _palm();
      c.restore();
      c.restore();
    }
  }

  void _star(double x, double y, double radius, Color color) {
    _at(x, y, sway * 0.15);
    c.scale(radius * (1 + lift * 0.12));
    _fill(
      color,
      Path()
        ..moveTo(0, -1)
        ..quadraticBezierTo(0.18, -0.2, 0.85, 0)
        ..quadraticBezierTo(0.18, 0.2, 0, 1)
        ..quadraticBezierTo(-0.18, 0.2, -0.85, 0)
        ..quadraticBezierTo(-0.18, -0.2, 0, -1),
    );
    c.restore();
  }

  void _confetti() {
    _star(29, 67, 16, _sun);
    _star(226, 48, 14, _sun);
    _star(201, 192, 10, _honey);
    _oval(_coral, 17, 87, 4, 4);
    _oval(_light, 234, 169, 4, 4);
    _line(
      _coral,
      7,
      Path()
        ..moveTo(29, 30)
        ..lineTo(37, 41)
        ..moveTo(226, 81)
        ..lineTo(239, 75),
    );
  }

  void _think() {
    _fill(
      _teal,
      Path()
        ..moveTo(97, 166)
        ..cubicTo(112, 176, 139, 186, 154, 175)
        ..lineTo(162, 194)
        ..cubicTo(124, 222, 63, 185, 97, 166),
    );
    _fill(
      _fur,
      Path()
        ..moveTo(95, 163)
        ..quadraticBezierTo(116, 174, 139, 176)
        ..lineTo(137, 193)
        ..cubicTo(106, 197, 73, 171, 95, 163),
    );
    _oval(_paw, 146, 188, 16, 12);
    _fill(
      _teal,
      Path()
        ..moveTo(154, 152)
        ..cubicTo(188, 159, 189, 197, 165, 194)
        ..quadraticBezierTo(154, 193, 140, 165),
    );
    _fill(
      _fur,
      Path()
        ..moveTo(157, 152)
        ..quadraticBezierTo(186, 171, 172, 186)
        ..quadraticBezierTo(162, 193, 145, 162),
    );
    _at(147, 153, -0.56);
    _oval(_paw, 0, 1, 13, 15);
    _oval(_paw, -6, -10, 7, 13);
    _oval(_teal, 0, -3, 12, 11);
    _line(
      _shade,
      3,
      Path()
        ..moveTo(-9, -16)
        ..lineTo(-9, -10),
    );
    c.restore();
    _at(231, 52 - 3 * lift, 0.14);
    _line(
      _honey,
      8,
      Path()
        ..moveTo(-11, -8)
        ..cubicTo(-7, -24, 15, -18, 10, -5)
        ..cubicTo(8, 1, 0, 0, 0, 8),
    );
    _oval(_honey, 0, 21, 4.7, 4.7);
    c.restore();
  }

  void _book() {
    _at(132, 163 - 1.4 * lift, -0.045);
    for (final side in [-1, 1]) {
      c.save();
      if (side < 0) c.scale(-1, 1);
      _fill(
        _teal,
        Path()
          ..moveTo(26, -6)
          ..quadraticBezierTo(66, -5, 71, 22)
          ..lineTo(56, 31)
          ..lineTo(22, 21),
      );
      _fill(
        _cream,
        Path()
          ..moveTo(-1, 8)
          ..quadraticBezierTo(19, -10, 53, -7)
          ..lineTo(54, 7)
          ..lineTo(-1, 21),
      );
      _fill(
        _ice,
        Path()
          ..moveTo(-1, 11)
          ..quadraticBezierTo(21, -4, 58, -4)
          ..lineTo(57, 15)
          ..lineTo(-1, 20),
      );
      _fill(
        const Color(0xFFB43B53),
        Path()
          ..moveTo(-2, 12)
          ..quadraticBezierTo(27, -1, 59, -1)
          ..quadraticBezierTo(66, -1, 65, 6)
          ..lineTo(59, 47)
          ..quadraticBezierTo(58, 52, 53, 52)
          ..quadraticBezierTo(25, 52, -2, 64),
      );
      _fill(
        const Color(0xFFFF625F),
        Path()
          ..moveTo(3, 13)
          ..quadraticBezierTo(25, 2, 59, 2)
          ..quadraticBezierTo(65, 2, 64, 7)
          ..lineTo(59, 44)
          ..quadraticBezierTo(57, 48, 52, 48)
          ..quadraticBezierTo(19, 49, 3, 58),
      );
      _line(
        _peach,
        3,
        Path()
          ..moveTo(10, 14)
          ..quadraticBezierTo(24, 8, 48, 7),
      );
      _oval(_paw, 61, 26, 12, 14);
      _oval(_teal, 58, 24, 11, 12);
      _line(
        _shade,
        3,
        Path()
          ..moveTo(52, 21)
          ..lineTo(58, 20),
      );
      c.restore();
    }
    _line(
      const Color(0xFFB43B53),
      6,
      Path()
        ..moveTo(0, 16)
        ..lineTo(0, 62),
    );
    _star(29, 29, 12, _lemon);
    _fill(
      _sun,
      Path()
        ..moveTo(-38, -2)
        ..lineTo(-25, 1)
        ..lineTo(-25, 22)
        ..lineTo(-32, 16)
        ..lineTo(-38, 19),
    );
    c.restore();
  }

  void _speak() {
    _fill(
      _teal,
      Path()
        ..moveTo(153, 163)
        ..cubicTo(156, 195, 192, 203, 213, 174)
        ..lineTo(195, 157)
        ..quadraticBezierTo(182, 173, 163, 153),
    );
    _fill(
      _fur,
      Path()
        ..moveTo(156, 160)
        ..quadraticBezierTo(172, 200, 207, 170)
        ..lineTo(196, 155)
        ..quadraticBezierTo(179, 171, 165, 151),
    );
    _at(210, 161 - lift * 2, 0.98 + sway * 0.065);
    _palm();
    c.restore();
    _at(205, 108, -0.18);
    c.scale(1 + sway * 0.09);
    _line(
      _honey,
      6,
      Path()
        ..moveTo(6, -13)
        ..lineTo(17, -23)
        ..moveTo(12, 0)
        ..lineTo(30, 0)
        ..moveTo(6, 13)
        ..lineTo(17, 23),
    );
    c.restore();
  }

  void _listen() {
    _fill(
      _teal,
      Path()
        ..moveTo(156, 161)
        ..cubicTo(181, 209, 233, 175, 210, 115)
        ..lineTo(188, 124)
        ..quadraticBezierTo(191, 147, 156, 161),
    );
    _fill(
      _fur,
      Path()
        ..moveTo(161, 159)
        ..cubicTo(183, 192, 222, 165, 206, 119)
        ..lineTo(188, 124)
        ..quadraticBezierTo(190, 146, 161, 159),
    );
    _at(199, 116, -0.14 + 0.04 * sway);
    _fill(
      _paw,
      Path()
        ..moveTo(-13, 11)
        ..quadraticBezierTo(-4, 4, -9, -8)
        ..cubicTo(-17, -25, 10, -28, 15, -7)
        ..cubicTo(24, 24, -20, 34, -13, 11),
    );
    _line(
      _teal,
      6,
      Path()
        ..moveTo(-3, -14)
        ..quadraticBezierTo(9, -10, 6, 4),
    );
    c.restore();
    _at(219, 96, 0.06);
    c.scale(1 + lift * 0.07);
    _line(
      _sun,
      6,
      Path()
        ..moveTo(0, -14)
        ..quadraticBezierTo(12, 0, 0, 14)
        ..moveTo(12, -24)
        ..quadraticBezierTo(32, 0, 12, 24),
    );
    c.restore();
  }

  void _rest() {
    _oval(_teal, 151, 185, 78, 46);
    _oval(_fur, 152, 182 - 2 * lift, 76, 45);
    _oval(_shade, 83, 187, 32, 25);
    _oval(_fur, 77, 181, 25, 20);
    _oval(_honey, 150, 186, 35, 32);
    _oval(_sun, 146, 183, 35, 32);
    _line(
      _lemon,
      4,
      Path()
        ..moveTo(172, 173)
        ..quadraticBezierTo(176, 183, 173, 190),
    );
    _head(106, 141 - 3 * lift, -0.105 + 0.02 * sway);
    _fill(
      _teal,
      Path()
        ..moveTo(234, 160)
        ..cubicTo(261, 222, 195, 247, 108, 226)
        ..cubicTo(79, 220, 49, 233, 27, 211)
        ..quadraticBezierTo(21, 205, 30, 205)
        ..cubicTo(76, 207, 118, 177, 170, 187)
        ..quadraticBezierTo(220, 202, 234, 160),
    );
    _fill(
      _shade,
      Path()
        ..moveTo(234, 160)
        ..cubicTo(254, 215, 190, 236, 104, 221)
        ..lineTo(100, 195)
        ..quadraticBezierTo(135, 178, 170, 187)
        ..quadraticBezierTo(216, 200, 229, 159)
        ..quadraticBezierTo(231, 152, 234, 160),
    );
    _fill(
      _fur,
      Path()
        ..moveTo(234, 160)
        ..cubicTo(237, 205, 193, 215, 149, 206)
        ..lineTo(161, 214)
        ..quadraticBezierTo(119, 211, 106, 193)
        ..quadraticBezierTo(136, 177, 170, 187)
        ..quadraticBezierTo(216, 200, 229, 159)
        ..quadraticBezierTo(231, 152, 234, 160),
    );
    _fill(
      _ice,
      Path()
        ..moveTo(134, 182)
        ..quadraticBezierTo(128, 189, 137, 197)
        ..lineTo(125, 195)
        ..quadraticBezierTo(128, 211, 145, 218)
        ..lineTo(130, 218)
        ..lineTo(141, 231)
        ..cubicTo(92, 220, 55, 238, 27, 211)
        ..quadraticBezierTo(21, 205, 30, 205)
        ..cubicTo(76, 207, 94, 182, 134, 182),
    );
    _fill(
      _cream,
      Path()
        ..moveTo(131, 185)
        ..quadraticBezierTo(128, 189, 137, 197)
        ..lineTo(117, 194)
        ..quadraticBezierTo(120, 209, 130, 214)
        ..quadraticBezierTo(67, 225, 31, 210)
        ..quadraticBezierTo(29, 208, 33, 208)
        ..cubicTo(76, 210, 94, 185, 131, 185),
    );
    _line(
      _light,
      4,
      Path()
        ..moveTo(157, 190)
        ..quadraticBezierTo(173, 196, 187, 195),
    );
    _oval(_light, 195, 194, 2.5, 2.5);
    _at(76, 196 - 1.5 * lift, -0.14);
    _oval(_paw, 0, 2, 17, 12);
    _oval(_teal, 0, -1, 16, 11);
    _line(
      _shade,
      3,
      Path()
        ..moveTo(-10, -1)
        ..quadraticBezierTo(-12, 2, -10, 5)
        ..moveTo(-3, 0)
        ..quadraticBezierTo(-5, 4, -3, 7),
    );
    c.restore();
    _star(205, 111 - 4 * lift, 12, _sun);
    _star(177, 35 - 4 * lift, 7, _honey);
    _at(217, 65 - 5 * lift, -0.16);
    _line(
      _teal,
      6,
      Path()
        ..moveTo(-12, -12)
        ..lineTo(9, -12)
        ..lineTo(-10, 11)
        ..lineTo(12, 11),
    );
    c.restore();
  }
}
