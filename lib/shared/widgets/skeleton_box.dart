import 'package:flutter/material.dart';

import '../ui/wave_skeleton.dart';

/// `WaveSkeleton` for the screens that are not redone yet.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height = 16,
    this.circular = false,
  });

  final double? width;
  final double height;
  final bool circular;

  @override
  Widget build(BuildContext context) =>
      WaveSkeleton(width: width, height: height, circle: circular);
}
