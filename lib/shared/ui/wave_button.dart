import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_type.dart';
import 'wave_pressable.dart';
import 'wave_spinner.dart';

enum WaveButtonKind {
  /// The main action of a page, filled with the text colour.
  primary,
  secondary,

  /// No fill until hovered.
  quiet,
}

/// A capsule button with a text label.
class WaveButton extends StatelessWidget {
  const WaveButton({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.kind = WaveButtonKind.secondary,
    this.height = 36,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final WaveButtonKind kind;
  final double height;

  /// Shows a spinner and ignores presses.
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final foreground = kind == WaveButtonKind.primary
        ? colors.bg
        : colors.textHi;
    return WavePressable(
      onTap: loading ? null : onTap,
      radius: height / 2,
      label: label,
      builder: (context, states) {
        final active = states.hovered || states.pressed;
        final fill = switch (kind) {
          WaveButtonKind.primary =>
            active
                ? Color.lerp(colors.textHi, colors.bg, 0.12)!
                : colors.textHi,
          WaveButtonKind.secondary =>
            active
                ? Color.lerp(colors.surface2, colors.textHi, 0.08)!
                : colors.surface2,
          WaveButtonKind.quiet =>
            active ? colors.surface2 : colors.surface2.withValues(alpha: 0),
        };
        return AnimatedOpacity(
          opacity: states.disabled && !loading ? 0.4 : 1,
          duration: WaveMotion.fade(context, WaveMotion.hover),
          child: AnimatedContainer(
            duration: WaveMotion.fade(context, WaveMotion.hover),
            height: height,
            padding: EdgeInsets.symmetric(horizontal: icon == null ? 16 : 14),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(height / 2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 8,
              children: [
                if (loading)
                  WaveSpinner(color: foreground)
                else if (icon != null)
                  Icon(icon, size: 16, color: foreground),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.bodyStrong.copyWith(color: foreground),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
