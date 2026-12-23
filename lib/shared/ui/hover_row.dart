import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_shape.dart';
import 'wave_pressable.dart';

/// A list row that lights up under the pointer. Buttons inside it keep their
/// own presses.
class HoverRow extends StatelessWidget {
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
  }) : assert((child == null) != (builder == null), 'child or builder');

  final Widget? child;

  /// Use instead of [child] to show something on hover.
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

  Widget _row(BuildContext context, {required bool hovered}) {
    final colors = context.colors;
    final fill = selected
        ? (hovered ? colors.surface2 : colors.surface)
        : (hovered ? colors.surface : colors.surface.withValues(alpha: 0));
    return AnimatedContainer(
      duration: WaveMotion.fade(context, WaveMotion.hover),
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(WaveShape.radiusControl),
      ),
      child: builder?.call(context, hovered) ?? child,
    );
  }

  @override
  Widget build(BuildContext context) => WavePressable(
    onTap: onTap ?? () {},
    onSecondaryTap: onSecondaryTap,
    label: semanticLabel,
    selected: selected ? true : null,
    scale: 1,
    builder: (context, states) => _row(context, hovered: states.hovered),
  );
}
