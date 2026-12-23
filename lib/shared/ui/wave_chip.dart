import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import 'wave_pressable.dart';

/// A small squared button: track actions, filters, sort menus.
class WaveChip extends StatelessWidget {
  const WaveChip({
    super.key,
    required this.label,
    this.icon,
    this.trailingIcon,
    this.onTap,
    this.selected = false,
    this.semanticLabel,
  });

  final String label;
  final IconData? icon;

  /// A chevron on chips that open a menu.
  final IconData? trailingIcon;
  final VoidCallback? onTap;
  final bool selected;

  /// Say more than [label], for a chip that shows only a count.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return WavePressable(
      onTap: onTap,
      label: semanticLabel ?? label,
      selected: selected ? true : null,
      builder: (context, states) {
        final base = selected ? colors.surface2 : colors.surface;
        final fill = states.hovered || states.pressed
            ? Color.lerp(base, colors.textHi, 0.07)!
            : base;
        return AnimatedOpacity(
          opacity: states.disabled ? 0.4 : 1,
          duration: WaveMotion.fade(context, WaveMotion.hover),
          child: AnimatedContainer(
            duration: WaveMotion.fade(context, WaveMotion.hover),
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(WaveShape.radiusControl),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 7,
              children: [
                if (icon != null) Icon(icon, size: 15, color: colors.textHi),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.numbers.copyWith(color: colors.textHi),
                  ),
                ),
                if (trailingIcon != null)
                  Icon(trailingIcon, size: 13, color: colors.textMid),
              ],
            ),
          ),
        );
      },
    );
  }
}
