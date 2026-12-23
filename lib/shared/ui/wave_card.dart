import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_shape.dart';
import 'wave_pressable.dart';

/// A filled tile or panel, without a frame or a shadow.
class WaveCard extends StatelessWidget {
  const WaveCard({
    super.key,
    this.child,
    this.builder,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.semanticLabel,
  }) : assert((child == null) != (builder == null), 'child or builder');

  final Widget? child;

  /// Use instead of [child] to show something on hover.
  final Widget Function(BuildContext context, bool hovered)? builder;

  /// Without it the card is a plain panel.
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final String? semanticLabel;

  Widget _panel(BuildContext context, Color fill, bool hovered) =>
      AnimatedContainer(
        duration: WaveMotion.fade(context, WaveMotion.hover),
        padding: padding,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(WaveShape.radiusPanel),
        ),
        child: builder?.call(context, hovered) ?? child,
      );

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    if (onTap == null) return _panel(context, colors.surface, false);
    return WavePressable(
      onTap: onTap,
      label: semanticLabel,
      radius: WaveShape.radiusPanel,
      builder: (context, states) => _panel(
        context,
        states.hovered || states.focused ? colors.surface2 : colors.surface,
        states.hovered || states.focused,
      ),
    );
  }
}
