import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_type.dart';

/// One key of a keyboard shortcut.
class WaveKey extends StatelessWidget {
  const WaveKey({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      constraints: const BoxConstraints(minWidth: 28),
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          label,
          style: context.type.small.copyWith(color: colors.textHi, height: 1.2),
        ),
      ),
    );
  }
}
