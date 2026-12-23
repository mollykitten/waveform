import 'package:flutter/material.dart';

import '../../app/theme/wave_shape.dart';

/// Tiles in equal columns, as many as fit at [minTile] or wider.
class CoverGrid extends StatelessWidget {
  const CoverGrid({super.key, required this.children, this.minTile = 128});

  final List<Widget> children;
  final double minTile;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = WaveShape.tileGap;
      final width = constraints.maxWidth;
      final columns = ((width + gap) / (minTile + gap)).floor().clamp(1, 99);
      final tile = (width - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final child in children) SizedBox(width: tile, child: child),
        ],
      );
    },
  );
}
