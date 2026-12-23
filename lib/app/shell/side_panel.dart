import 'package:flutter/material.dart';

import '../../app/theme/wave_motion.dart';
import '../../shared/ui/ui.dart';

/// Runs the opening of a panel that slides in from the side. A change of mind
/// turns it round where it is; a key press opens and closes it at once.
class SidePanelMotion extends StatefulWidget {
  const SidePanelMotion({super.key, required this.open, required this.builder});

  final bool open;

  /// `shown` runs from 0 to 1 along the drawer curve.
  final Widget Function(BuildContext context, Animation<double> shown) builder;

  @override
  State<SidePanelMotion> createState() => _SidePanelMotionState();
}

class _SidePanelMotionState extends State<SidePanelMotion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: widget.open ? 1 : 0,
  );
  late final CurvedAnimation _shown = CurvedAnimation(
    parent: _controller,
    curve: WaveMotion.drawer,
    reverseCurve: WaveMotion.drawer.flipped,
  );

  @override
  void didUpdateWidget(SidePanelMotion old) {
    super.didUpdateWidget(old);
    if (old.open == widget.open) return;
    _controller.duration = WaveInput.keyboard
        ? Duration.zero
        : WaveMotion.move(context, WaveMotion.panel);
    // Not animateTo: closed must end as dismissed, which unmounts the panel.
    widget.open ? _controller.forward() : _controller.reverse();
  }

  @override
  void dispose() {
    _shown.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _shown,
    builder: (context, _) => widget.builder(context, _shown),
  );
}

/// [child] sliding over from the right edge of its place.
class SlideFromRight extends StatelessWidget {
  const SlideFromRight({super.key, required this.shown, required this.child});

  final Animation<double> shown;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: SlideTransition(
      position: shown.drive(Tween(begin: const Offset(1, 0), end: Offset.zero)),
      child: child,
    ),
  );
}
