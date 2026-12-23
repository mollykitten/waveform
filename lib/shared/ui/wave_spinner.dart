import 'package:flutter/material.dart';

import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_motion.dart';

/// Busy mark for buttons that wait. A still clock when motion is reduced.
class WaveSpinner extends StatelessWidget {
  const WaveSpinner({super.key, required this.color, this.size = 16});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: WaveMotion.reduced(context)
        ? Icon(WaveIcons.clock, size: size, color: color)
        : CircularProgressIndicator(strokeWidth: 2, color: color),
  );
}
