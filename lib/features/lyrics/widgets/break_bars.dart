import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../app/theme/wave_colors.dart';
import '../../../core/lyrics/lyrics.dart';
import '../../../shared/widgets/wave_logo.dart';

/// A break without singing: the bars of the logo, filling up until the words
/// come back.
class BreakBars extends StatelessWidget {
  const BreakBars({
    super.key,
    required this.line,
    required this.position,
    required this.light,
    required this.height,
  });

  final LyricLine line;
  final ValueListenable<Duration> position;
  final Animation<double> light;
  final double height;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(height * 1.25, height),
    painter: _BarsPainter(
      line: line,
      position: position,
      light: light,
      played: context.colors.textHi,
      rest: context.colors.waveLow,
    ),
  );
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.line,
    required this.position,
    required this.light,
    required this.played,
    required this.rest,
  }) : super(repaint: Listenable.merge([position, light]));

  final LyricLine line;
  final ValueListenable<Duration> position;
  final Animation<double> light;
  final Color played;
  final Color rest;

  double get _done {
    final start = line.start ?? Duration.zero;
    final length = ((line.end ?? start) - start).inMicroseconds;
    if (length <= 0) return 0;
    return ((position.value - start).inMicroseconds / length).clamp(0, 1);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.height / 20;
    final filled = _done * WaveLogo.bars.length;
    for (final (i, height) in WaveLogo.bars.indexed) {
      final share = (filled - i).clamp(0.0, 1.0) * light.value;
      canvas.drawRect(
        Rect.fromLTWH(
          i * 5.5 * unit,
          (20 - height) / 2 * unit,
          3 * unit,
          height * unit,
        ),
        Paint()..color = Color.lerp(rest, played, share)!,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.line != line ||
      old.position != position ||
      old.light != light ||
      old.played != played ||
      old.rest != rest;
}
