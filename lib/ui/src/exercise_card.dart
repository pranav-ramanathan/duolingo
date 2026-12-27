// Adapted from Fluento's exercise_card.dart (MIT), revision 266d4b286913.
// Copyright (c) 2026 Muhammad Taezeem Tariq and Fluento Contributors.
// See assets/licenses/fluento.txt and docs/attribution.md.
import 'package:flutter/material.dart';

import 'depth_button.dart';
import 'foundation.dart';

/// A word-bank chip which keeps its intrinsic width inside a Wrap.
class WordTile extends StatelessWidget {
  const WordTile({
    required this.label,
    required this.onTap,
    this.selected = false,
    super.key,
  });

  final String label;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = _OptionColors(context, selected, onTap != null);
    return DepthButton(
      label: label,
      onTap: onTap,
      selected: selected,
      fill: colors.background,
      border: colors.border,
      lip: colors.lip,
      radius: const BorderRadius.all(Radius.circular(12)),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: nunito(
            18,
            selected ? FontWeight.w800 : FontWeight.w700,
            color: colors.text,
          ),
        ),
      ),
    );
  }
}

/// A full-width exercise choice. A locked-in selection retains its blue tint
/// while the screen is showing feedback and the callback is temporarily null.
class AnswerOption extends StatelessWidget {
  const AnswerOption({
    required this.label,
    required this.onTap,
    this.selected = false,
    this.leading,
    super.key,
  });

  final String label;
  final VoidCallback? onTap;
  final bool selected;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final colors = _OptionColors(context, selected, onTap != null);
    return DepthButton(
      label: label,
      onTap: onTap,
      selected: selected,
      fill: colors.background,
      border: colors.border,
      lip: colors.lip,
      minHeight: 60,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        heightFactor: 1,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leading != null) ...[
              IconTheme.merge(
                data: IconThemeData(color: colors.text, size: 28),
                child: leading!,
              ),
              const SizedBox(width: 12),
            ],
            Flexible(
              child: Text(
                label,
                style: nunito(
                  18,
                  selected ? FontWeight.w800 : FontWeight.w700,
                  color: colors.text,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionColors {
  _OptionColors(BuildContext context, bool selected, bool enabled) {
    if (selected) {
      final highContrast = MediaQuery.highContrastOf(context);
      text = linkInk(context);
      background = Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF17384A)
          : const Color(0xFFDDF4FF);
      border = highContrast ? text : const Color(0xFF84D8FF);
      lip = highContrast ? text : const Color(0xFF60C5F6);
    } else {
      text = enabled ? InkColors.text(context) : InkColors.muted(context);
      background = InkColors.surface(context);
      border = lip = controlLine(context);
    }
  }

  late final Color background;
  late final Color border;
  late final Color lip;
  late final Color text;
}
