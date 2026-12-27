import 'package:flutter/material.dart';
import 'package:senda/art/fox.dart';
import 'package:senda/art/icons.dart';
import 'package:senda/ui/kit.dart';

class StoryCover extends StatelessWidget {
  const StoryCover({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 118,
          height: 98,
          decoration: BoxDecoration(
            color: InkColors.purple.withValues(alpha: .23),
            borderRadius: BorderRadius.circular(26),
          ),
        ),
        const SendaFox(size: 140, pose: FoxPose.read),
        const Positioned(
          top: 8,
          left: 0,
          child: SendaIcon(Glyph.star, size: 25),
        ),
        const Positioned(
          bottom: 28,
          right: 4,
          child: SendaIcon(Glyph.star, size: 18),
        ),
      ],
    ),
  );
}

/// A recording booth with Senda behind the mixing desk.
class RadioStudio extends StatelessWidget {
  const RadioStudio({super.key, required this.playing});

  final bool playing;

  @override
  Widget build(BuildContext context) => Center(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: 272,
        height: 208,
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            Positioned(
              top: 20,
              child: Container(
                width: 242,
                height: 162,
                decoration: BoxDecoration(
                  color: InkColors.orange.withValues(alpha: .15),
                  borderRadius: BorderRadius.circular(46),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final side in [-1, 1])
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Row(
                          textDirection: side < 0
                              ? TextDirection.ltr
                              : TextDirection.rtl,
                          spacing: 3,
                          children: [
                            for (final height in [10.0, 24.0, 42.0, 18.0, 8.0])
                              Container(
                                width: 4,
                                height: playing ? height : 6,
                                decoration: BoxDecoration(
                                  color: playing
                                      ? InkColors.blue
                                      : InkColors.orange,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 6,
              child: SendaFox(
                pose: playing ? FoxPose.speak : FoxPose.listen,
                size: 178,
                animate: playing,
              ),
            ),
            Positioned(
              bottom: 0,
              child: CustomPaint(
                size: const Size(252, 68),
                painter: _Desk(playing),
              ),
            ),
            const Positioned(
              right: 24,
              bottom: 40,
              child: SendaIcon(Glyph.microphone, size: 68),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Desk extends CustomPainter {
  const _Desk(this.playing);
  final bool playing;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    void box(int color, double x, double y, double w, double h, double radius) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, w, h),
          Radius.circular(radius),
        ),
        paint..color = Color(color),
      );
    }

    box(0xFFEC9357, 6, 20, 240, 40, 10);
    box(0xFFFFB362, 6, 24, 240, 31, 10);
    box(0xFFDF8552, 0, 6, 252, 30, 10);
    box(0xFFFFD18E, 0, 0, 252, 30, 10);
    box(0xFFFFE4BC, 7, 21, 238, 5, 3);
    box(0xFF35335D, 15, 0, 82, 26, 6);
    box(0xFF4A4A7E, 15, -4, 82, 26, 6);
    for (var i = 0; i < 3; i++) {
      box(0xFF2F2B56, 24 + 13.0 * i, 0, 4, 18, 2);
      box(0xFFB8D3FF, 21 + 13.0 * i, i.isEven ? 4 : 10, 10, 6, 3);
    }
    box(playing ? 0xFFFF677B : 0xFF8585A3, 65, 1, 10, 7, 2);
    box(0xFFFFBC39, 79, 1, 10, 7, 2);
    box(0xFF43DFEC, 65, 11, 24, 6, 2);
    box(0xFFFFFEF6, 112, 3, 52, 20, 3);
    for (var i = 0; i < 3; i++) {
      box(0xFFC4D3E6, 119, 7 + 5.0 * i, i == 2 ? 26 : 38, 2, 1);
    }
  }

  @override
  bool shouldRepaint(_Desk oldDelegate) => playing != oldDelegate.playing;
}

class SpeakerPortrait extends StatelessWidget {
  const SpeakerPortrait({
    super.key,
    required this.speaker,
    required this.speaking,
  });
  final int speaker;
  final bool speaking;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(44),
    painter: _Portrait(speaker, speaking),
  );
}

// Each voice keeps the same animal portrait throughout the episode.
class _Portrait extends CustomPainter {
  const _Portrait(this.speaker, this.speaking);
  final int speaker;
  final bool speaking;

  @override
  void paint(Canvas canvas, Size size) {
    const colors = [0xFF0EC6AA, 0xFFFFA64B, 0xFFBA8AFF, 0xFF64BAF8, 0xFFFF8896];
    const ink = 0xFF342636;
    final fur = colors[speaker % colors.length];
    final paint = Paint();
    void oval(int color, double x, double y, double rx, double ry) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2),
        paint..color = Color(color),
      );
    }

    for (final side in [-1, 1]) {
      final x = 22 + side * 12.0;
      switch (speaker % 3) {
        case 0:
          canvas.drawPath(
            Path()
              ..moveTo(x - 8, 20)
              ..quadraticBezierTo(x + side * 7, -15, x + 8, 20)
              ..close(),
            paint..color = Color(fur),
          );
        case 1:
          oval(fur, x, 13, 8, 8);
          oval(0xFFFFDBAB, x, 13, 5, 5);
        default:
          oval(fur, x, 14, 6, 14);
          oval(0xFFFFD2D6, x, 14, 3, 10);
      }
    }
    oval(fur, 22, 25, 20, 17);
    oval(0xFFFFF9E8, 22, 31, 15, 10);
    for (final side in [-1, 1]) {
      final x = 22 + side * 7.0;
      oval(ink, x, 21, 2.6, 3.4);
      oval(0xFFFFFFFF, x + .7, 20, .85, .85);
      oval(0xFFFFA39A, 22 + side * 12.0, 28, 3, 1.8);
    }
    oval(ink, 22, 27, 3, 2);
    if (speaking) {
      oval(ink, 22, 33, 4, 3.6);
      oval(0xFFFF817D, 22, 34.5, 2.8, 1.5);
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(18, 31)
          ..quadraticBezierTo(22, 36, 26, 31),
        paint
          ..color = const Color(ink)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 1.8,
      );
    }
  }

  @override
  bool shouldRepaint(_Portrait oldDelegate) =>
      speaker != oldDelegate.speaker || speaking != oldDelegate.speaking;
}
