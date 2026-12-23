import 'package:flutter/material.dart';

import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import 'wave_pressable.dart';

/// Text that leads to a page: a track title, an artist. Underlined under the
/// pointer.
class WaveLink extends StatelessWidget {
  const WaveLink({
    super.key,
    required this.text,
    required this.onTap,
    this.style,
  });

  final String text;

  /// Null leaves plain text.
  final VoidCallback? onTap;

  /// `small` by default.
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final style = this.style ?? context.type.small;
    if (onTap == null) {
      return Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }
    return WavePressable(
      onTap: onTap,
      label: text,
      scale: 1,
      radius: WaveShape.radiusThumb,
      builder: (context, states) => AnimatedDefaultTextStyle(
        duration: WaveMotion.fade(context, WaveMotion.hover),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style.copyWith(
          decoration: TextDecoration.underline,
          decorationColor: style.color?.withValues(
            alpha: states.hovered ? 1 : 0,
          ),
        ),
        child: Text(text),
      ),
    );
  }
}
