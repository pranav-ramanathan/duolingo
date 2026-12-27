// Adapted from Fluento's progress_bar.dart (MIT), revision 266d4b286913.
// Copyright (c) 2026 Muhammad Taezeem Tariq and Fluento Contributors.
// See assets/licenses/fluento.txt and docs/attribution.md.
import 'package:flutter/material.dart';

import 'foundation.dart';

/// Animated pill with a directional fill and a narrow highlight near the top.
class LessonProgress extends StatelessWidget {
  const LessonProgress({required this.progress, super.key});

  final double progress;
  static const _pill = BorderRadius.all(Radius.circular(8));

  @override
  Widget build(BuildContext context) {
    final clamped = fraction(progress);
    return Semantics(
      container: true,
      label: 'Lesson progress',
      value: '${(clamped * 100).round()}%',
      child: ClipRRect(
        borderRadius: _pill,
        child: SizedBox(
          height: 16,
          width: double.infinity,
          child: ColoredBox(
            color: InkColors.line(context),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: clamped),
              duration: reduceMotion(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              builder: (context, animatedValue, child) {
                if (animatedValue <= 0) return const SizedBox.shrink();
                return FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: animatedValue,
                  heightFactor: 1,
                  child: child,
                );
              },
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  color: InkColors.green,
                  borderRadius: _pill,
                ),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(6, 3, 6, 0),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Color(0x52FFFFFF),
                        borderRadius: _pill,
                      ),
                      child: SizedBox(height: 3.5, width: double.infinity),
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
