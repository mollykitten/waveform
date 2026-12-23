import 'package:flutter/material.dart';

import '../../../app/theme/wave_shape.dart';
import '../../../app/theme/wave_type.dart';
import '../../../shared/ui/ui.dart';
import 'growing_slivers.dart';

const double _minTile = 150;

int _columns(double width, double minTile) =>
    ((width + WaveShape.tileGap) / (minTile + WaveShape.tileGap)).floor().clamp(
      1,
      99,
    );

double _tileWidth(double width, int columns) =>
    (width - WaveShape.tileGap * (columns - 1)) / columns;

/// Height of a `CollectionCard` of this width: the cover and two lines.
double _tileHeight(BuildContext context, double width) {
  final scaler = MediaQuery.textScalerOf(context);
  double line(TextStyle style) =>
      (scaler.scale(style.fontSize!) * style.height!).ceilToDouble();
  final type = context.type;
  return width + 7 + line(type.bodyStrong) + line(type.small);
}

/// A lazy grid of covers in equal columns: only the tiles in sight are built.
class SliverCoverTiles extends StatelessWidget {
  const SliverCoverTiles({
    super.key,
    required this.count,
    required this.builder,
  });

  final int count;
  final IndexedWidgetBuilder builder;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) {
      final columns = _columns(constraints.crossAxisExtent, _minTile);
      final width = _tileWidth(constraints.crossAxisExtent, columns);
      return SliverTiles(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: WaveShape.tileGap,
          mainAxisSpacing: WaveShape.tileGap,
          mainAxisExtent: _tileHeight(context, width),
        ),
        count: count,
        builder: builder,
      );
    },
  );
}

/// The first tiles of a longer list: as many as fit on one line.
class CoverLine extends StatelessWidget {
  const CoverLine({
    super.key,
    required this.count,
    required this.builder,
    this.minTile = _minTile,
  });

  final int count;
  final IndexedWidgetBuilder builder;
  final double minTile;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = _columns(constraints.maxWidth, minTile);
      final width = _tileWidth(constraints.maxWidth, columns);
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: WaveShape.tileGap,
        children: [
          for (var i = 0; i < count && i < columns; i++)
            SizedBox(width: width, child: builder(context, i)),
        ],
      );
    },
  );
}

/// Where tiles will be.
class TileSkeleton extends StatelessWidget {
  const TileSkeleton({super.key, this.round = false});

  final bool round;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Column(
      crossAxisAlignment: round
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        WaveSkeleton(
          width: constraints.maxWidth,
          height: constraints.maxWidth,
          radius: WaveShape.radiusCover,
          circle: round,
        ),
        const SizedBox(height: 11),
        WaveSkeleton(width: constraints.maxWidth * 0.7, height: 12),
        const SizedBox(height: 8),
        WaveSkeleton(width: constraints.maxWidth * 0.45, height: 11),
      ],
    ),
  );
}
