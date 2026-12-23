import 'package:flutter/material.dart';

import '../../../app/theme/wave_motion.dart';
import '../../../shared/ui/ui.dart';

/// Shows [child] and, when [id] changes, sends the old one off to the left
/// while the new one arrives from the right.
///
/// A change in mid-flight takes over from wherever things are. Reduced motion
/// leaves a short fade, and a key press changes the track at once.
class WaveTrackSlide extends StatefulWidget {
  const WaveTrackSlide({super.key, required this.id, required this.child});

  final Object id;
  final Widget child;

  @override
  State<WaveTrackSlide> createState() => _WaveTrackSlideState();
}

class _WaveTrackSlideState extends State<WaveTrackSlide>
    with TickerProviderStateMixin {
  static const _distance = 72.0;

  final _leaving = <_Passage>[];
  late _Passage _current = _Passage(this, widget.id, widget.child, shown: true);

  @override
  void didUpdateWidget(WaveTrackSlide old) {
    super.didUpdateWidget(old);
    if (old.id == widget.id) {
      _current.child = widget.child;
      return;
    }
    final last = _current;
    _current = _Passage(this, widget.id, widget.child);
    if (WaveInput.keyboard) {
      last.dispose();
      _current.jump();
      return;
    }
    final shift = WaveMotion.reduced(context) ? 0.0 : _distance;
    _leaving.add(last);
    last
        .leave(WaveMotion.fade(context, WaveMotion.page), -shift)
        .whenCompleteOrCancel(() {
          if (!mounted || !_leaving.remove(last)) return;
          setState(() {});
          last.dispose();
        });
    _current.enter(WaveMotion.fade(context, WaveMotion.panel), shift);
  }

  @override
  void dispose() {
    for (final passage in [..._leaving, _current]) {
      passage.dispose();
    }
    _leaving.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // The newcomer gives the size. What leaves keeps its own width.
        for (final passage in _leaving)
          Positioned.fill(
            key: ObjectKey(passage),
            child: OverflowBox(
              minWidth: 0,
              maxWidth: constraints.maxWidth,
              child: IgnorePointer(
                child: ExcludeSemantics(child: _moving(passage)),
              ),
            ),
          ),
        KeyedSubtree(key: ObjectKey(_current), child: _moving(_current)),
      ],
    ),
  );

  Widget _moving(_Passage passage) => AnimatedBuilder(
    animation: passage.progress,
    child: passage.child,
    builder: (context, child) => Opacity(
      opacity: passage.opacity,
      child: Transform.translate(offset: Offset(passage.x, 0), child: child),
    ),
  );
}

/// One track on its way in or out.
class _Passage {
  _Passage(TickerProvider vsync, this.id, this.child, {bool shown = false})
    : progress = AnimationController(vsync: vsync, value: shown ? 1 : 0);

  final Object id;
  Widget child;
  final AnimationController progress;
  double _fromX = 0;
  double _toX = 0;
  double _fromOpacity = 0;
  double _toOpacity = 1;

  double get _eased => WaveMotion.easeOut.transform(progress.value);
  double get x => _fromX + (_toX - _fromX) * _eased;
  double get opacity =>
      (_fromOpacity + (_toOpacity - _fromOpacity) * _eased).clamp(0, 1);

  void jump() => progress.value = 1;

  void enter(Duration duration, double from) {
    _fromX = from;
    progress
      ..duration = duration
      ..forward(from: 0);
  }

  TickerFuture leave(Duration duration, double by) {
    final (startX, startOpacity) = (x, opacity);
    _fromX = startX;
    _toX = startX + by;
    _fromOpacity = startOpacity;
    _toOpacity = 0;
    progress.duration = duration;
    return progress.forward(from: 0);
  }

  void dispose() => progress.dispose();
}
