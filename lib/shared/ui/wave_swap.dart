import 'package:flutter/material.dart';

import '../../app/theme/wave_motion.dart';

/// Cross-fades to [child] whenever [id] changes: tab content, the title in the
/// player, a skeleton dissolving into what it stood for.
class WaveSwap extends StatelessWidget {
  const WaveSwap({
    super.key,
    required this.id,
    required this.child,
    this.duration = WaveMotion.swap,
    this.alignment = AlignmentDirectional.topStart,
    this.fit = StackFit.loose,
  });

  final Object? id;
  final Widget child;
  final Duration duration;

  /// How the old and the new content sit on each other.
  final AlignmentGeometry alignment;

  /// `passthrough` for content that takes its size from the parent.
  final StackFit fit;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: WaveMotion.fade(context, duration),
    switchInCurve: WaveMotion.easeOut,
    layoutBuilder: (current, previous) => Stack(
      alignment: alignment,
      fit: fit,
      children: [...previous, ?current],
    ),
    // What is leaving no longer takes clicks.
    transitionBuilder: (child, animation) => FadeTransition(
      opacity: animation,
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, child) => IgnorePointer(
          ignoring: animation.status == AnimationStatus.reverse,
          child: child,
        ),
        child: child,
      ),
    ),
    child: KeyedSubtree(key: ValueKey(id), child: child),
  );
}
