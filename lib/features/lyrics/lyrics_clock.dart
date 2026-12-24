import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// The playing position, frame by frame. The engine reports it a few times a
/// second, too rarely to light up words; this runs on between the reports.
class LyricsClock extends ValueNotifier<Duration> {
  LyricsClock(TickerProvider vsync, {Duration position = Duration.zero})
    : _reported = position,
      super(position) {
    _ticker = vsync.createTicker(_tick);
  }

  /// A larger difference is a seek or a stall, not drift.
  static const _jump = Duration(milliseconds: 400);

  /// How long a smaller one takes to work off.
  static const _easing = Duration(milliseconds: 250);

  /// How far to go on alone: a source that buffers reports nothing.
  static const _alone = Duration(seconds: 1);

  late final Ticker _ticker;
  Duration _reported;
  Duration _last = Duration.zero;
  Duration _drift = Duration.zero;

  void report(Duration position, {required bool playing}) {
    _reported = position;
    final difference = position - value;
    if (!playing || difference.abs() > _jump) {
      _drift = Duration.zero;
      value = position;
    } else {
      _drift = difference;
    }
    if (playing == _ticker.isActive) return;
    if (playing) {
      _last = Duration.zero;
      _ticker.start();
    } else {
      _ticker.stop();
    }
  }

  void _tick(Duration elapsed) {
    final step = elapsed - _last;
    _last = elapsed;
    final share = (step.inMicroseconds / _easing.inMicroseconds).clamp(0, 1);
    final correction = _drift * share;
    _drift -= correction;
    final next = value + step + correction;
    final limit = _reported + _alone;
    // Never backwards: a word must not go dark again over a correction.
    if (next > value && next <= limit) value = next;
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
