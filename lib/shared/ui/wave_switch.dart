import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_motion.dart';
import 'ink.dart';
import 'wave_pressable.dart';

/// An on/off switch. [label] is what a screen reader calls it.
class WaveSwitch extends StatelessWidget {
  const WaveSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
  });

  final bool value;

  /// Null disables the switch.
  final ValueChanged<bool>? onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final changed = onChanged;
    return WavePressable(
      onTap: changed == null ? null : () => changed(!value),
      label: label,
      toggled: value,
      radius: 12,
      builder: (context, states) {
        final fill = value ? colors.accent : colors.wave;
        final slide = WaveInput.keyboard
            ? Duration.zero
            : WaveMotion.move(context, WaveMotion.swap);
        return AnimatedOpacity(
          opacity: states.disabled ? 0.4 : 1,
          duration: WaveMotion.fade(context, WaveMotion.hover),
          child: AnimatedContainer(
            duration: WaveMotion.fade(context, WaveMotion.swap),
            width: 42,
            height: 24,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: states.hovered
                  ? Color.lerp(fill, colors.textHi, 0.1)
                  : fill,
              borderRadius: BorderRadius.circular(12),
            ),
            child: AnimatedAlign(
              duration: slide,
              curve: WaveMotion.easeInOut,
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                key: const ValueKey('wave-switch-knob'),
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: onFill(fill, colors.bg),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
