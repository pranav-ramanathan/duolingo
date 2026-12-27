import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:senda/app/system_bars.dart';
import 'package:senda/art/fox.dart';
import 'package:senda/ui/kit.dart';

class ProfileBanner extends StatelessWidget {
  const ProfileBanner({super.key, required this.openSettings});

  final VoidCallback openSettings;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final topInset = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemBarsFor(brightness),
      child: CustomPaint(
        painter: _Hills(brightness == Brightness.dark, topInset),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: EdgeInsets.only(top: topInset),
              child: const SizedBox(
                width: double.infinity,
                height: 176,
                child: Center(child: SendaFox(size: 172, pose: FoxPose.wave)),
              ),
            ),
            PositionedDirectional(
              top: topInset + 12,
              end: 16,
              child: IconButton.filled(
                tooltip: 'Settings',
                onPressed: openSettings,
                style: IconButton.styleFrom(
                  fixedSize: const Size.square(48),
                  foregroundColor: InkColors.text(context),
                  backgroundColor: InkColors.surface(context),
                ),
                icon: const Icon(Icons.settings_outlined, size: 26),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A daylight valley or a moonlit one, with the fox on the near ridge.
class _Hills extends CustomPainter {
  const _Hills(this.night, this.topInset);

  final bool night;
  final double topInset;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height - topInset;
    final sky = night ? const Color(0xff243364) : const Color(0xff9fe1ff);
    final paint = Paint();
    void draw(Path path, Color color) =>
        canvas.drawPath(path, paint..color = color);

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, paint..color = sky);
    canvas.translate(0, topInset);
    final sun = Offset(w * .16, 44);
    canvas.drawCircle(sun, 26, paint..color = const Color(0x35ffffff));
    canvas.drawCircle(
      sun,
      19,
      paint..color = night ? const Color(0xfffff7c4) : InkColors.yellow,
    );
    if (night) {
      canvas.drawCircle(sun + const Offset(8, -6), 16, paint..color = sky);
      for (final (x, y) in [
        (.05, 24.0),
        (.27, 55.0),
        (.73, 26.0),
        (.83, 69.0),
        (.36, 19.0),
      ]) {
        final star = Offset(w * x, y);
        draw(
          (Path()
                ..moveTo(0, -6)
                ..quadraticBezierTo(1, -1, 5, 0)
                ..quadraticBezierTo(1, 1, 0, 6)
                ..quadraticBezierTo(-1, 1, -5, 0)
                ..quadraticBezierTo(-1, -1, 0, -6)
                ..close())
              .shift(star),
          const Color(0xfffff7c4),
        );
      }
    } else {
      for (final (x, y) in [(.08, 66.0), (.78, 48.0), (1.0, 82.0)]) {
        final center = Offset(w * x, y);
        paint.color = const Color(0xffedfbff);
        canvas.drawCircle(center, 14, paint);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: center + const Offset(4, 5),
              width: 66,
              height: 14,
            ),
            const Radius.circular(12),
          ),
          paint,
        );
      }
    }

    draw(
      Path()
        ..moveTo(0, 106)
        ..lineTo(w * .21, 70)
        ..quadraticBezierTo(w * .24, 64, w * .27, 72)
        ..lineTo(w * .52, 138)
        ..lineTo(w * .72, 80)
        ..quadraticBezierTo(w * .75, 72, w * .78, 80)
        ..lineTo(w, 121)
        ..lineTo(w, h)
        ..lineTo(0, h),
      night ? const Color(0xff39477e) : const Color(0xff79c7ef),
    );
    draw(
      Path()
        ..moveTo(0, 88)
        ..quadraticBezierTo(w * .16, 86, w * .54, 150)
        ..quadraticBezierTo(w * .85, 84, w, 90)
        ..lineTo(w, h)
        ..lineTo(0, h),
      night ? const Color(0xff425798) : const Color(0xff78b0ee),
    );
    final near = night ? const Color(0xff263f72) : const Color(0xff5799d7);
    for (final (x, y) in [
      (.03, 84.0),
      (.11, 101.0),
      (.89, 90.0),
      (.95, 73.0),
    ]) {
      final stem = w * x;
      draw(
        Path()
          ..moveTo(stem, y)
          ..lineTo(stem + 15, 147)
          ..lineTo(stem - 15, 147)
          ..close(),
        near,
      );
    }
    draw(
      Path()
        ..moveTo(0, 118)
        ..quadraticBezierTo(w * .45, 157, w, 112)
        ..lineTo(w, h)
        ..lineTo(0, h),
      near,
    );
    draw(
      Path()
        ..moveTo(0, h)
        ..quadraticBezierTo(w * .5, 106, w, h)
        ..close(),
      night ? const Color(0xff6374b5) : const Color(0xffbef0ff),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Hills oldDelegate) =>
      oldDelegate.night != night || oldDelegate.topInset != topInset;
}
