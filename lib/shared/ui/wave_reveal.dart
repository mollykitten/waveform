import 'package:flutter/material.dart';

import '../../app/theme/wave_motion.dart';

enum WaveRevealStyle {
  /// Grows from 0.9 and fades in: the play button on a hovered tile.
  pop,

  /// Folds its height away: a removed row.
  collapse,
}

/// Shows and hides [child], turning round midway if asked to.
class WaveReveal extends StatefulWidget {
  const WaveReveal({
    super.key,
    required this.visible,
    required this.child,
    this.style = WaveRevealStyle.pop,
    this.onHidden,
  });

  final bool visible;
  final Widget child;
  final WaveRevealStyle style;

  /// Called once it is gone, for a list that then drops the row.
  final VoidCallback? onHidden;

  @override
  State<WaveReveal> createState() => _WaveRevealState();
}

class _WaveRevealState extends State<WaveReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shown = AnimationController(
    vsync: this,
    value: widget.visible ? 1 : 0,
  );

  @override
  void initState() {
    super.initState();
    _shown.addStatusListener((status) {
      if (status == AnimationStatus.dismissed) widget.onHidden?.call();
    });
  }

  @override
  void didUpdateWidget(WaveReveal old) {
    super.didUpdateWidget(old);
    if (old.visible == widget.visible) return;
    final full = widget.style == WaveRevealStyle.pop
        ? WaveMotion.popover
        : WaveMotion.page;
    _shown.duration = WaveMotion.fade(context, full);
    // forward and reverse, not animateTo: only reverse ends as dismissed.
    widget.visible ? _shown.forward() : _shown.reverse();
  }

  @override
  void dispose() {
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = WaveMotion.reduced(context);
    return ExcludeFocus(
      excluding: !widget.visible,
      child: ExcludeSemantics(
        excluding: !widget.visible,
        child: IgnorePointer(
          ignoring: !widget.visible,
          child: AnimatedBuilder(
            animation: _shown,
            builder: (context, child) {
              final t = WaveMotion.easeOut.transform(_shown.value);
              final faded = Opacity(opacity: t, child: child);
              if (widget.style == WaveRevealStyle.pop) {
                return Transform.scale(
                  scale: still ? 1 : 0.9 + 0.1 * t,
                  child: faded,
                );
              }
              return ClipRect(
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: still ? (_shown.isDismissed ? 0 : 1) : t,
                  child: faded,
                ),
              );
            },
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
