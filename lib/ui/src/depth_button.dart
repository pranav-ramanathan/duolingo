// Press handling shared by the Fluento ports. See docs/attribution.md and
// assets/licenses/fluento.txt for the upstream MIT notice.
import 'dart:async';

import 'package:flutter/gestures.dart' show kPrimaryButton, kTouchSlop;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'foundation.dart';

/// Draws a stationary bottom lip and moves just the face. The entire footprint
/// receives taps, including the exposed lip and the margins around a path node.
class DepthButton extends StatefulWidget {
  const DepthButton({
    super.key,
    required this.onTap,
    required this.fill,
    required this.lip,
    required this.child,
    this.label,
    this.value,
    this.selected,
    this.border,
    this.depth = 3,
    this.radius = const BorderRadius.all(Radius.circular(14)),
    this.minHeight = 48,
    this.insets = EdgeInsets.zero,
    this.padding = EdgeInsets.zero,
  });

  final VoidCallback? onTap;
  final String? label;
  final String? value;
  final bool? selected;
  final Color fill;
  final Color lip;
  final Color? border;
  final double depth;
  final BorderRadius radius;
  final double minHeight;
  final EdgeInsetsGeometry insets;
  final EdgeInsetsGeometry padding;
  final Widget child;

  @override
  State<DepthButton> createState() => _DepthButtonState();
}

class _DepthButtonState extends State<DepthButton>
    with SingleTickerProviderStateMixin {
  late final _travel = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 70),
    reverseDuration: const Duration(milliseconds: 110),
  )..addStatusListener(_finishPress);
  int? _pointer;
  Offset _origin = Offset.zero;
  bool _focused = false;
  bool _hovered = false;
  bool _reduceMotion = false;

  bool get _enabled => widget.onTap != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = reduceMotion(context);
    if (_reduceMotion) _travel.value = _pointer == null ? 0 : 1;
  }

  @override
  void didUpdateWidget(DepthButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_enabled) {
      _pointer = null;
      _travel.reset();
    }
  }

  @override
  void dispose() {
    _travel.dispose();
    super.dispose();
  }

  void _press(PointerDownEvent event) {
    if (_pointer != null || event.buttons != kPrimaryButton) return;
    _pointer = event.pointer;
    _origin = event.position;
    if (_reduceMotion) {
      _travel.value = 1;
    } else {
      unawaited(_travel.forward());
    }
  }

  void _release(PointerEvent event) {
    if (_pointer != event.pointer) return;
    _pointer = null;
    if (_reduceMotion) {
      _travel.reset();
    } else if (event is! PointerUpEvent || _travel.isCompleted) {
      unawaited(_travel.reverse());
    }
  }

  // A fast tap should still reach full depth before the face springs back.
  void _finishPress(AnimationStatus status) {
    if (status == AnimationStatus.completed && _pointer == null) {
      unawaited(_travel.reverse());
    }
  }

  void _activate() {
    if (!_enabled) return;
    if (!_reduceMotion && _travel.isDismissed) unawaited(_travel.forward());
    unawaited(
      widget.selected == null
          ? HapticFeedback.lightImpact()
          : HapticFeedback.selectionClick(),
    );
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final fill = _enabled && _hovered
        ? Color.alphaBlend(const Color(0x0E000000), widget.fill)
        : widget.fill;
    final face = Container(
      padding: widget.padding,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: widget.radius,
        border: widget.border == null
            ? null
            : Border.all(color: widget.border!, width: 2),
      ),
      foregroundDecoration: _enabled && _focused
          ? BoxDecoration(
              borderRadius: widget.radius,
              border: Border.all(color: onAccent(fill), width: 3),
            )
          : null,
      child: widget.child,
    );

    final button = ConstrainedBox(
      constraints: BoxConstraints(minWidth: 48, minHeight: widget.minHeight),
      child: Padding(
        padding: widget.insets,
        child: AnimatedBuilder(
          animation: _travel,
          builder: (context, child) {
            final offset =
                widget.depth * Curves.easeOutCubic.transform(_travel.value);
            return CustomPaint(
              painter: widget.depth == 0
                  ? null
                  : _LipPainter(widget.lip, widget.radius, offset),
              child: Padding(
                padding: EdgeInsets.only(bottom: widget.depth),
                child: Transform.translate(
                  offset: Offset(0, offset),
                  child: child,
                ),
              ),
            );
          },
          child: face,
        ),
      ),
    );

    return Semantics(
      container: widget.label != null,
      button: true,
      enabled: _enabled,
      selected: widget.selected,
      label: widget.label,
      value: widget.value,
      onTap: _enabled ? _activate : null,
      child: FocusableActionDetector(
        enabled: _enabled,
        mouseCursor: _enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onShowFocusHighlight: (show) => setState(() => _focused = show),
        onShowHoverHighlight: (show) => setState(() => _hovered = show),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => _activate(),
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: _enabled ? _activate : null,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _enabled ? _press : null,
            onPointerUp: _release,
            onPointerCancel: _release,
            onPointerMove: (event) {
              if ((event.position - _origin).distance > kTouchSlop) {
                _release(event);
              }
            },
            child: ExcludeSemantics(
              excluding: widget.label != null,
              child: button,
            ),
          ),
        ),
      ),
    );
  }
}

/// Stretch the side from the moving face to the fixed baseline. Two offset
/// ellipses would leave a notch at each side of a lesson disc.
class _LipPainter extends CustomPainter {
  const _LipPainter(this.color, this.radius, this.top);

  final Color color;
  final BorderRadius radius;
  final double top;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Rect.fromLTRB(0, top, size.width, size.height);
    canvas.drawRRect(radius.toRRect(bounds), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_LipPainter old) =>
      old.color != color || old.radius != radius || old.top != top;
}
