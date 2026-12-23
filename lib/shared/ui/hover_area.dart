import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../app/theme/wave_motion.dart';
import 'wave_pressable.dart';

/// Tells [builder] whether the pointer is over it or the keyboard focus is
/// somewhere inside.
class HoverArea extends StatefulWidget {
  const HoverArea({super.key, required this.builder});

  final Widget Function(BuildContext context, bool active) builder;

  @override
  State<HoverArea> createState() => _HoverAreaState();
}

class _HoverAreaState extends State<HoverArea> {
  bool _hovered = false;
  bool _focusInside = false;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    onFocusChange: (inside) => setState(() => _focusInside = inside),
    child: MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: widget.builder(
        context,
        _hovered ||
            _focusInside ||
            (WaveForceStates.of(context)?.hovered ?? false),
      ),
    ),
  );
}

/// An extra control that a tile or a row shows while it is pointed at. It stays
/// in the Tab order and in reach of a screen reader while hidden.
class HoverReveal extends StatelessWidget {
  const HoverReveal({
    super.key,
    required this.visible,
    required this.child,
    this.grow = true,
  });

  final bool visible;
  final Widget child;

  /// Grows from 0.9 while it fades in.
  final bool grow;

  @override
  Widget build(BuildContext context) {
    final keyboard = WaveInput.keyboard;
    final still = WaveMotion.reduced(context) || !grow;
    return _Reachable(
      visible: visible,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        alwaysIncludeSemantics: true,
        duration: keyboard ? Duration.zero : WaveMotion.hover,
        curve: WaveMotion.easeOut,
        child: AnimatedScale(
          scale: visible || still ? 1 : 0.9,
          duration: keyboard ? Duration.zero : WaveMotion.hover,
          curve: WaveMotion.easeOut,
          child: child,
        ),
      ),
    );
  }
}

/// `IgnorePointer` would also take the actions of a screen reader away.
class _Reachable extends SingleChildRenderObjectWidget {
  const _Reachable({required this.visible, required super.child});

  final bool visible;

  @override
  _RenderReachable createRenderObject(BuildContext context) =>
      _RenderReachable(visible);

  @override
  void updateRenderObject(BuildContext context, _RenderReachable render) =>
      render.visible = visible;
}

class _RenderReachable extends RenderProxyBox {
  _RenderReachable(this.visible);

  bool visible;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      visible && super.hitTest(result, position: position);
}
