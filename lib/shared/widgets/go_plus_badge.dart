import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';

/// Marks a track that needs a SoundCloud GO+ subscription. A note, not a
/// button, so it stays neutral.
class GoPlusBadge extends StatelessWidget {
  const GoPlusBadge({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 5),
    decoration: BoxDecoration(
      color: context.colors.surface2,
      borderRadius: BorderRadius.circular(WaveShape.radiusThumb),
    ),
    child: Text('GO+', style: context.type.small.copyWith(height: 1.3)),
  );
}
