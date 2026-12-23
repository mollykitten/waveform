import 'package:flutter/material.dart';

import '../../app/theme/wave_motion.dart';
import 'wave_pressable.dart';

/// Play and pause as one shape that flows from one into the other.
class WavePlayPauseIcon extends StatefulWidget {
  const WavePlayPauseIcon({
    super.key,
    required this.playing,
    required this.color,
    this.size = 20,
  });

  /// True shows the pause bars.
  final bool playing;
  final Color color;
  final double size;

  @override
  State<WavePlayPauseIcon> createState() => _WavePlayPauseIconState();
}

class _WavePlayPauseIconState extends State<WavePlayPauseIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _morph = AnimationController(
    vsync: this,
    value: widget.playing ? 1 : 0,
  );

  @override
  void initState() {
    super.initState();
    WaveInput.watch();
  }

  @override
  void didUpdateWidget(WavePlayPauseIcon old) {
    super.didUpdateWidget(old);
    if (old.playing == widget.playing) return;
    _morph.animateTo(
      widget.playing ? 1 : 0,
      duration: WaveInput.keyboard
          ? Duration.zero
          : WaveMotion.move(context, WaveMotion.swap),
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _morph.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(widget.size),
    painter: PlayPausePainter(_morph, widget.color),
  );
}

/// The triangle is two quads; each one straightens into a pause bar.
class PlayPausePainter extends CustomPainter {
  PlayPausePainter(this.progress, this.color) : super(repaint: progress);

  /// 0 is play, 1 is pause.
  final Animation<double> progress;
  final Color color;

  // Top left, top right, bottom right, bottom left on a 24 px grid.
  static const _play = [
    [Offset(7, 5), Offset(13.5, 8.75), Offset(13.5, 15.25), Offset(7, 19)],
    [Offset(13.5, 8.75), Offset(20, 12), Offset(20, 12), Offset(13.5, 15.25)],
  ];
  static const _pause = [
    [Offset(6.5, 5), Offset(9.5, 5), Offset(9.5, 19), Offset(6.5, 19)],
    [Offset(14.5, 5), Offset(17.5, 5), Offset(17.5, 19), Offset(14.5, 19)],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    canvas.scale(size.width / 24, size.height / 24);
    final path = Path();
    for (var half = 0; half < 2; half++) {
      path.addPolygon([
        for (var i = 0; i < 4; i++)
          Offset.lerp(_play[half][i], _pause[half][i], t)!,
      ], true);
    }
    canvas
      ..drawPath(path, Paint()..color = color)
      ..drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 1.8,
      );
  }

  @override
  bool shouldRepaint(PlayPausePainter old) => old.color != color;
}
