import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';

/// The 2 px keyboard focus frame, painted outside [child] without moving it.
class WaveFocusRing extends StatelessWidget {
  const WaveFocusRing({
    super.key,
    required this.visible,
    required this.radius,
    required this.child,
  });

  final bool visible;

  /// Corner radius of [child].
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: visible
        ? FocusRingPainter(context.colors.accent, radius)
        : null,
    child: child,
  );
}

class FocusRingPainter extends CustomPainter {
  const FocusRingPainter(this.color, this.radius);

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).inflate(3);
    final corner = Radius.circular(
      radius.clamp(0, size.shortestSide / 2).toDouble() + 3,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, corner),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(FocusRingPainter old) =>
      old.color != color || old.radius != radius;
}
