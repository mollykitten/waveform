import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_shape.dart';
import 'wave_pressable.dart';
import 'wave_tooltip.dart';

/// An icon-only button. [label] is its tooltip and screen reader name.
class WaveIconButton extends StatelessWidget {
  const WaveIconButton({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.size = 20,
    this.box = 36,
    this.selected = false,
    this.semanticLabel,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  /// Glyph size.
  final double size;

  /// Side of the pressable square.
  final double box;
  final bool selected;

  /// A longer name for a screen reader, where [label] repeats down a list.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return WaveTooltip(
      message: label,
      child: WavePressable(
        onTap: onTap,
        label: semanticLabel ?? label,
        selected: selected ? true : null,
        builder: (context, states) {
          // Washes of the text colour show on any surface, cover ones too.
          final wash = states.pressed
              ? 0.14
              : selected
              ? (states.hovered ? 0.16 : 0.12)
              : states.hovered
              ? 0.07
              : 0.0;
          return AnimatedContainer(
            duration: WaveMotion.fade(context, WaveMotion.hover),
            width: box,
            height: box,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.textHi.withValues(alpha: wash),
              borderRadius: BorderRadius.circular(WaveShape.radiusControl),
            ),
            child: Icon(
              icon,
              size: size,
              color: states.disabled
                  ? colors.textMid.withValues(alpha: 0.4)
                  : colors.textHi,
            ),
          );
        },
      ),
    );
  }
}
