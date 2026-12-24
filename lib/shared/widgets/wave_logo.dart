import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_type.dart';

/// The Waveform mark: five bars, the first three already played.
class WaveLogo extends StatelessWidget {
  const WaveLogo({super.key, this.size = 20, this.color});

  /// Heights of the bars on a grid of 25 by 20.
  static const bars = [8.0, 16.0, 10.0, 18.0, 6.0];

  /// Height; the mark is a quarter wider.
  final double size;

  /// Colour of the played bars; the theme's accent by default.
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Waveform',
    image: true,
    child: CustomPaint(
      size: Size(size * 1.25, size),
      painter: _LogoPainter(
        played: color ?? context.colors.accent,
        rest: context.type.body.color!.withValues(alpha: 0.45),
      ),
    ),
  );
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter({required this.played, required this.rest});

  final Color played;
  final Color rest;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.height / 20;
    for (final (i, height) in WaveLogo.bars.indexed) {
      canvas.drawRect(
        Rect.fromLTWH(
          i * 5.5 * unit,
          (20 - height) / 2 * unit,
          3 * unit,
          height * unit,
        ),
        Paint()..color = i < 3 ? played : rest,
      );
    }
  }

  @override
  bool shouldRepaint(_LogoPainter old) =>
      old.played != played || old.rest != rest;
}
