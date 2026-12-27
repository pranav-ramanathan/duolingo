import 'package:flutter/material.dart';

import 'depth_button.dart';
import 'foundation.dart';

/// A primary action or outlined secondary action with a fixed bottom lip.
class ActionButton extends StatelessWidget {
  const ActionButton({
    required this.label,
    required this.onPressed,
    this.color,
    this.outlined = false,
    this.leading,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final bool outlined;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final line = InkColors.line(context);
    final accent = color ?? (outlined ? InkColors.blue : InkColors.green);
    final fill = outlined ? InkColors.surface(context) : accent;
    final lip = enabled && !outlined ? lipFor(accent) : line;
    final foreground = switch ((enabled, outlined)) {
      (false, _) => InkColors.muted(context),
      (true, true) => _outlineInk(context, accent),
      (true, false) => accentLabel(context, accent),
    };

    return DepthButton(
      onTap: onPressed,
      label: label,
      fill: enabled || outlined ? fill : line,
      lip: lip,
      border: outlined ? controlLine(context) : null,
      minHeight: 56,
      depth: enabled ? 4 : 0,
      radius: const BorderRadius.all(Radius.circular(16)),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
      child: Center(
        heightFactor: 1,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leading != null) ...[
              IconTheme.merge(
                data: IconThemeData(color: foreground, size: 24),
                child: leading!,
              ),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label.toUpperCase(),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: foreground,
                  shadows: enabled && !outlined
                      ? labelEdge(foreground, lip)
                      : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _outlineInk(BuildContext context, Color accent) {
    if (accent == InkColors.blue) return linkInk(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final luminosity = accent.computeLuminance();
    if (dark && luminosity < 0.24) {
      return Color.lerp(accent, Colors.white, 0.6)!;
    }
    if (!dark && luminosity > 0.18) {
      return Color.lerp(accent, Colors.black, 0.45)!;
    }
    return accent;
  }
}
