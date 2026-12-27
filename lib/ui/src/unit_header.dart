// Adapted from Fluento's unit_header.dart (MIT), revision 266d4b286913.
// Copyright (c) 2026 Muhammad Taezeem Tariq and Fluento Contributors.
// See assets/licenses/fluento.txt and docs/attribution.md.
import 'package:flutter/material.dart';

import 'depth_button.dart';
import 'foundation.dart';

/// An expanding unit banner with a separately focusable guidebook at the end.
class UnitHeader extends StatelessWidget {
  const UnitHeader({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onGuide,
    super.key,
  });

  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onGuide;

  @override
  Widget build(BuildContext context) {
    final lip = lipFor(color);
    final ink = accentLabel(context, color);
    final edge = labelEdge(ink, lip);
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(15),
              boxShadow: [BoxShadow(color: lip, offset: const Offset(0, 4))],
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 66),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(15, 10, 66, 10),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  heightFactor: 1,
                  child: Semantics(
                    header: true,
                    container: true,
                    label: [
                      if (subtitle.isNotEmpty) subtitle,
                      title,
                    ].join(', '),
                    excludeSemantics: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (subtitle.isNotEmpty) ...[
                          Text(
                            subtitle.toUpperCase(),
                            style: nunito(
                              12.5,
                              FontWeight.w900,
                              color: ink,
                              height: 1.25,
                              spacing: -0.1,
                            ).copyWith(shadows: edge),
                          ),
                          const SizedBox(height: 3),
                        ],
                        Text(
                          title,
                          style: nunito(
                            17,
                            FontWeight.w900,
                            color: ink,
                            height: 1.2,
                            spacing: -0.1,
                          ).copyWith(shadows: edge),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        PositionedDirectional(
          end: 0,
          top: 0,
          bottom: 0,
          width: 54,
          child: _GuidebookButton(
            fill: color,
            lip: lip,
            ink: ink,
            onTap: onGuide,
          ),
        ),
      ],
    );
  }
}

class _GuidebookButton extends StatelessWidget {
  const _GuidebookButton({
    required this.fill,
    required this.lip,
    required this.ink,
    required this.onTap,
  });

  final Color fill;
  final Color lip;
  final Color ink;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const label = 'Guidebook';
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: DepthButton(
        label: label,
        fill: fill,
        lip: lip,
        depth: 4,
        radius: const BorderRadiusDirectional.horizontal(
          end: Radius.circular(15),
        ).resolve(Directionality.of(context)),
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: BorderDirectional(start: BorderSide(width: 2, color: lip)),
          ),
          child: Center(
            child: CustomPaint(
              size: const Size.square(24),
              painter: _NotebookPainter(fill, ink),
            ),
          ),
        ),
      ),
    );
  }
}

class _NotebookPainter extends CustomPainter {
  const _NotebookPainter(this.fill, this.ink);
  final Color fill;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final page = Paint()..color = ink;
    final pen = Paint()
      ..color = fill
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(3, 0.5, 20, 23),
        const Radius.circular(3),
      ),
      page,
    );
    for (final y in [5.0, 10.0, 15.0]) {
      canvas.drawLine(Offset(10, y), Offset(y == 15 ? 16 : 19, y), pen);
    }
    for (final y in [5.0, 12.0, 19.0]) {
      canvas.drawCircle(Offset(3, y), 3, pen);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, y - 1.25, 4.5, 2.5),
          const Radius.circular(1.25),
        ),
        page,
      );
    }
  }

  @override
  bool shouldRepaint(_NotebookPainter oldDelegate) =>
      oldDelegate.fill != fill || oldDelegate.ink != ink;
}
