// Adapted from Fluento's lesson_node.dart and home_path_screen.dart (MIT).
// Copyright (c) 2026 Muhammad Taezeem Tariq and Fluento Contributors.
// See assets/licenses/fluento.txt and docs/attribution.md.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'depth_button.dart';
import 'foundation.dart';

/// Horizontal translation relative to the center of a learning path.
/// The caller mirrors this logical offset for right-to-left layouts.
double pathOffset(int index, double availableWidth) {
  // Fluento's sine wave, retimed to eight rows. The shoulders sit slightly
  // closer to center than a pure sine to match the Android path.
  final waveX = -math.sin((index % 8) * math.pi / 4) * 65;
  final signedX = index.isOdd ? waveX.sign * 42 : waveX.roundToDouble();
  final scale = fraction((availableWidth - _ringSize.width) / (2 * 65));
  return signedX * scale;
}

const _ringSize = Size(92, 88);

/// A perspective lesson disc. The caller supplies the glyph and its label.
class LessonNode extends StatelessWidget {
  const LessonNode({
    required this.child,
    required this.color,
    required this.onTap,
    this.progress = 0,
    this.current = false,
    this.locked = false,
    super.key,
  });

  final Widget child;
  final Color color;
  final VoidCallback? onTap;
  final double progress;
  final bool current;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final disabled = locked || onTap == null;
    final fill = disabled ? InkColors.line(context) : color;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final lip = !disabled
        ? lipFor(color)
        : dark
        ? const Color(0xFF25363F)
        : const Color(0xFFB7B7B7);
    final clamped = fraction(progress);
    final showProgressArc =
        !locked && (current || (clamped > 0 && clamped < 1));
    final value = locked
        ? 'Locked'
        : [
            if (current) 'Current lesson',
            if (clamped > 0) '${(clamped * 100).round()}% complete',
          ].join(', ');

    return Center(
      widthFactor: 1,
      heightFactor: 1,
      child: SizedBox(
        width: 88,
        height: 80,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            if (showProgressArc)
              Positioned.fromRect(
                rect: Rect.fromCenter(
                  center: const Offset(44, 40),
                  width: _ringSize.width,
                  height: _ringSize.height,
                ),
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: clamped),
                  duration: reduceMotion(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  builder: (context, progress, _) => CustomPaint(
                    painter: _ProgressRingPainter(
                      progress: progress,
                      trackColor: InkColors.line(context),
                      progressColor: color,
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              child: DepthButton(
                onTap: locked ? null : onTap,
                value: value.isEmpty ? null : value,
                fill: fill,
                lip: lip,
                depth: 7,
                insets: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 9.5,
                ),
                radius: const BorderRadius.all(Radius.elliptical(33, 27)),
                child: CustomPaint(
                  painter: !disabled && !current ? const _GleamPainter() : null,
                  child: Center(
                    child: IconTheme.merge(
                      data: IconThemeData(
                        size: 32,
                        color: disabled
                            ? InkColors.muted(context)
                            : accentLabel(context, fill),
                      ),
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressRingPainter extends CustomPainter {
  const _ProgressRingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
  });

  final double progress;
  final Color trackColor;
  final Color progressColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 7.5;
    final bounds = (Offset.zero & size).deflate(strokeWidth / 2);
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawOval(bounds, trackPaint);

    if (progress > 0) {
      final arcPaint = Paint()
        ..color = progressColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        bounds,
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_ProgressRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.progressColor != progressColor;
}

/// Two short bands follow the curvature of a polished, completed lesson.
class _GleamPainter extends CustomPainter {
  const _GleamPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 66, size.height / 54);
    final shine = Path()
      ..moveTo(8, 35)
      ..cubicTo(-2, 18, 16, 3, 36, 5)
      ..quadraticBezierTo(39, 5, 37, 8)
      ..lineTo(11, 35)
      ..quadraticBezierTo(9, 37, 8, 35)
      ..close()
      ..moveTo(17, 41)
      ..lineTo(47, 10)
      ..quadraticBezierTo(49, 8, 51, 10)
      ..quadraticBezierTo(55, 12, 57, 16)
      ..quadraticBezierTo(58, 18, 56, 20)
      ..lineTo(30, 47)
      ..quadraticBezierTo(29, 48, 27, 48)
      ..quadraticBezierTo(21, 47, 17, 44)
      ..quadraticBezierTo(15, 43, 17, 41)
      ..close();
    canvas.drawPath(shine, Paint()..color = const Color(0x38FFFFFF));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GleamPainter oldDelegate) => false;
}
