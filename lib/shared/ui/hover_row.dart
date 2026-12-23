import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_shape.dart';
import 'wave_pressable.dart';

/// A list row that lights up under the pointer. Buttons inside it keep their
/// own presses.
class HoverRow extends StatefulWidget {
  const HoverRow({
    super.key,
    this.child,
    this.builder,
    this.onTap,
    this.onSecondaryTap,
    this.selected = false,
    this.height = 48,
    this.padding = const EdgeInsets.symmetric(horizontal: 8),
    this.semanticLabel,
    this.bleed = 0,
    this.passive = false,
  }) : assert((child == null) != (builder == null), 'child or builder');

  final Widget? child;

  /// Use instead of [child] to show something on hover. Its flag is also set
  /// while the keyboard focus is on the row or on a button inside it.
  final Widget Function(BuildContext context, bool hovered)? builder;
  final VoidCallback? onTap;

  /// Right click or the menu key, with a global position for `showWaveMenu`.
  final ValueChanged<Offset>? onSecondaryTap;

  /// The playing or chosen row.
  final bool selected;

  /// Null lets the content decide.
  final double? height;
  final EdgeInsetsGeometry padding;

  /// Replaces the semantics of the whole row; leave null to keep the buttons
  /// inside it reachable.
  final String? semanticLabel;

  /// How far the fill reaches past the content on both sides, so that covers
  /// and numbers line up with the headings above.
  final double bleed;

  /// The buttons inside do everything the row does: Tab and a screen reader go
  /// to them and pass over the row. Always so without [onTap].
  final bool passive;

  @override
  State<HoverRow> createState() => _HoverRowState();
}

class _HoverRowState extends State<HoverRow> {
  bool _focusInside = false;

  Widget _row(BuildContext context, {required bool hovered}) {
    final colors = context.colors;
    final fill = widget.selected
        ? (hovered ? colors.surface2 : colors.surface)
        : (hovered ? colors.surface : colors.surface.withValues(alpha: 0));
    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -widget.bleed,
          right: -widget.bleed,
          top: 0,
          bottom: 0,
          child: AnimatedContainer(
            key: const ValueKey('hover-row-fill'),
            duration: WaveMotion.fade(context, WaveMotion.hover),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(WaveShape.radiusControl),
            ),
          ),
        ),
        Container(
          height: widget.height,
          padding: widget.padding,
          child:
              widget.builder?.call(context, hovered || _focusInside) ??
              widget.child,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    onFocusChange: (inside) => setState(() => _focusInside = inside),
    child: WavePressable(
      onTap: widget.onTap ?? () {},
      onSecondaryTap: widget.onSecondaryTap,
      label: widget.semanticLabel,
      selected: widget.selected ? true : null,
      scale: 1,
      passive: widget.passive || widget.onTap == null,
      builder: (context, states) => _row(context, hovered: states.hovered),
    ),
  );
}
