import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_motion.dart';
import 'ink.dart';
import 'wave_play_pause_icon.dart';
import 'wave_pressable.dart';
import 'wave_spinner.dart';

/// The round play/pause button.
class WavePlayButton extends StatelessWidget {
  const WavePlayButton({
    super.key,
    required this.playing,
    this.onTap,
    this.size = 44,
    this.accent = false,
    this.loading = false,
    this.label,
  });

  final bool playing;
  final VoidCallback? onTap;

  /// Diameter.
  final double size;

  /// Orange instead of the text colour: the play button of a page.
  final bool accent;
  final bool loading;

  /// Defaults to "Play" or "Pause".
  final String? label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final base = accent ? colors.accent : colors.textHi;
    final foreground = accent ? onFill(base, colors.bg) : colors.bg;
    return WavePressable(
      onTap: onTap,
      radius: size / 2,
      label: label ?? (playing ? 'Pause' : 'Play'),
      builder: (context, states) => AnimatedOpacity(
        opacity: states.disabled ? 0.4 : 1,
        duration: WaveMotion.fade(context, WaveMotion.hover),
        child: AnimatedContainer(
          duration: WaveMotion.fade(context, WaveMotion.hover),
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: states.hovered ? Color.lerp(base, foreground, 0.1)! : base,
          ),
          child: loading
              ? WaveSpinner(color: foreground, size: size * 0.4)
              : WavePlayPauseIcon(
                  playing: playing,
                  color: foreground,
                  size: size * 0.46,
                ),
        ),
      ),
    );
  }
}
