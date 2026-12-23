import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_shape.dart';

/// A still placeholder of what is loading. It stays invisible for [delay], so
/// that a quick answer never flashes.
class WaveSkeleton extends StatefulWidget {
  const WaveSkeleton({
    super.key,
    this.width,
    this.height = 16,
    this.radius = WaveShape.radiusThumb,
    this.circle = false,
  });

  static const delay = Duration(milliseconds: 150);

  final double? width;
  final double height;
  final double radius;
  final bool circle;

  @override
  State<WaveSkeleton> createState() => _WaveSkeletonState();
}

class _WaveSkeletonState extends State<WaveSkeleton> {
  late final Timer _timer;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(WaveSkeleton.delay, () => setState(() => _shown = true));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AnimatedOpacity(
      opacity: _shown ? 1 : 0,
      duration: WaveMotion.fade(context, WaveMotion.popover),
      child: Container(
        width: widget.circle ? widget.height : widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: context.colors.surface,
          shape: widget.circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: widget.circle
              ? null
              : BorderRadius.circular(widget.radius),
        ),
      ),
    ),
  );
}
