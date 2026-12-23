import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import '../format.dart';
import '../ui/ui.dart';

/// Somebody's comment on the waveform.
class WaveformComment {
  const WaveformComment({
    required this.fraction,
    required this.name,
    this.text = '',
    this.image,
    this.onTap,
  });

  /// Where on the track, 0..1.
  final double fraction;
  final String name;

  /// What was said, shown when the pointer rests on the avatar.
  final String text;
  final ImageProvider? image;

  /// Instead of seeking to [fraction] with the waveform's `onSeek`.
  final VoidCallback? onTap;
}

/// The shape of a track in three colours: played, loaded and the rest.
///
/// Empty [bars] draw a resting line; when the shape arrives, the bars grow out
/// of it from left to right. A click seeks at once, a drag on release. Without
/// [onSeek] it is a picture.
class WaveformView extends StatefulWidget {
  const WaveformView({
    super.key,
    required this.bars,
    this.progress = 0,
    this.buffered = 0,
    this.onSeek,
    this.height = 64,
    this.duration,
    this.mirrored = false,
    this.comments = const [],
    this.markers = const [],
  });

  /// Heights from 0 to 1.
  final List<double> bars;
  final double progress;

  /// How much is loaded, 0..1.
  final double buffered;
  final ValueChanged<double>? onSeek;
  final double height;

  /// Shows the time under the pointer and makes the waveform a stop for Tab,
  /// where the arrows move by 5 seconds.
  final Duration? duration;

  /// The large one of the track page: dense bars that stand on a line, with a
  /// short pale reflection under it. What is not played has one colour.
  final bool mirrored;

  /// People on the reflection. One that would cover the one before is left out.
  final List<WaveformComment> comments;

  /// Plain dots over the waveform, 0..1.
  final List<double> markers;

  @override
  State<WaveformView> createState() => WaveformViewState();
}

class WaveformViewState extends State<WaveformView>
    with SingleTickerProviderStateMixin {
  static const _growth = Duration(milliseconds: 300);

  final _node = FocusNode(debugLabel: 'WaveformView');
  late final AnimationController _grow;
  late List<double> _from = widget.bars;
  late List<double> _to = widget.bars;
  double? _drag;
  double? _hover;
  double _lastPointer = 0;

  @override
  void initState() {
    super.initState();
    _grow = AnimationController(vsync: this, duration: _growth, value: 1);
    WaveInput.watch();
  }

  @override
  void didUpdateWidget(WaveformView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The pointer area goes away without telling that the pointer left.
    if (widget.onSeek == null) _drag = _hover = null;
    if (listEquals(oldWidget.bars, widget.bars)) return;
    final now = heights;
    final next = widget.bars.isEmpty
        ? List.filled(now.length, 0.0)
        : widget.bars;
    _from = [
      for (var i = 0; i < next.length; i++)
        now.isEmpty ? 0 : now[i * now.length ~/ next.length],
    ];
    _to = next;
    if (WaveMotion.reduced(context)) {
      _grow.value = 1;
    } else {
      _grow.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _grow.dispose();
    _node.dispose();
    super.dispose();
  }

  /// The heights as drawn now. The left half of the time goes to the wave that
  /// starts the bars, the other half to each bar.
  @visibleForTesting
  List<double> get heights {
    if (_grow.isCompleted) return _to;
    final count = _to.length;
    return [
      for (var i = 0; i < count; i++)
        _from[i] +
            (_to[i] - _from[i]) *
                WaveMotion.easeOut.transform(
                  ((_grow.value - 0.5 * i / count) / 0.5).clamp(0.0, 1.0),
                ),
    ];
  }

  /// Where the line under the pointer is drawn.
  @visibleForTesting
  double? get pointer => _drag ?? _hover;

  double get _step {
    final total = widget.duration?.inMilliseconds ?? 0;
    return total <= 0 ? 0.05 : math.min(1, 5000 / total);
  }

  void _seek(double fraction) => widget.onSeek?.call(fraction.clamp(0.0, 1.0));

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final target = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft => widget.progress - _step,
      LogicalKeyboardKey.arrowRight => widget.progress + _step,
      LogicalKeyboardKey.home => 0.0,
      LogicalKeyboardKey.end => 1.0,
      _ => null,
    };
    if (target == null || WaveInput.modified) return KeyEventResult.ignored;
    if (event is! KeyUpEvent) _seek(target);
    return KeyEventResult.handled;
  }

  void _endDrag({required bool seek}) {
    final at = _drag;
    if (at == null) return;
    setState(() => _drag = null);
    if (seek) _seek(at);
  }

  String _say(double fraction) {
    final total = widget.duration;
    final at = fraction.clamp(0.0, 1.0);
    if (total == null) return '${(at * 100).round()}%';
    return '${Fmt.time(total * at)} of ${Fmt.time(total)}';
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: widget.height,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: widget.onSeek == null
                  ? ExcludeSemantics(child: _bars(context))
                  : _slider(context, width),
            ),
            if (widget.comments.isNotEmpty)
              ..._CommentMark.place(widget.comments, width, widget),
            if (widget.onSeek != null && widget.duration != null)
              _timeMark(context),
          ],
        );
      },
    ),
  );

  Widget _slider(BuildContext context, double width) {
    double at(double dx) => width <= 0 ? 0 : (dx / width).clamp(0.0, 1.0);
    void drag(double dx) => setState(() => _drag = _lastPointer = at(dx));
    return Semantics(
      container: true,
      slider: true,
      label: 'Position',
      value: _say(widget.progress),
      increasedValue: _say(widget.progress + _step),
      decreasedValue: _say(widget.progress - _step),
      onIncrease: () => _seek(widget.progress + _step),
      onDecrease: () => _seek(widget.progress - _step),
      child: Focus(
        focusNode: _node,
        canRequestFocus: widget.duration != null,
        includeSemantics: false,
        onKeyEvent: _key,
        onFocusChange: (_) => setState(() {}),
        child: WaveFocusRing(
          visible: _node.hasPrimaryFocus,
          radius: WaveShape.radiusThumb,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onHover: (event) => setState(
              () => _hover = _lastPointer = at(event.localPosition.dx),
            ),
            onExit: (_) => setState(() => _hover = null),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapUp: (d) => _seek(at(d.localPosition.dx)),
              onHorizontalDragStart: (d) => drag(d.localPosition.dx),
              onHorizontalDragUpdate: (d) => drag(d.localPosition.dx),
              onHorizontalDragEnd: (_) => _endDrag(seek: true),
              onHorizontalDragCancel: () => _endDrag(seek: false),
              child: _bars(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bars(BuildContext context) {
    final colors = context.colors;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _grow,
        builder: (context, _) => CustomPaint(
          size: Size.infinite,
          painter: _WaveformPainter(
            bars: heights,
            progress: (_drag ?? widget.progress).clamp(0.0, 1.0),
            buffered: widget.buffered,
            markers: widget.markers,
            mirrored: widget.mirrored,
            pointer: pointer,
            played: colors.accent,
            loaded: widget.mirrored ? colors.textMid : colors.wave,
            rest: widget.mirrored ? colors.textMid : colors.waveLow,
            mark: colors.textMid,
          ),
        ),
      ),
    );
  }

  Widget _timeMark(BuildContext context) {
    final colors = context.colors;
    final total = widget.duration ?? Duration.zero;
    return Positioned(
      left: 0,
      right: 0,
      top: -28,
      height: 24,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: AnimatedOpacity(
            key: const ValueKey('waveform-time'),
            opacity: _drag != null || _hover != null ? 1 : 0,
            duration: WaveMotion.fade(context, WaveMotion.hover),
            child: CustomSingleChildLayout(
              delegate: _OverPointer(_lastPointer),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface2,
                  borderRadius: BorderRadius.circular(WaveShape.radiusThumb),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  child: Text(
                    Fmt.time(total * _lastPointer),
                    style: context.type.numbers.copyWith(color: colors.textHi),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Centres the time over the pointer but keeps it over the waveform.
class _OverPointer extends SingleChildLayoutDelegate {
  const _OverPointer(this.fraction);

  final double fraction;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset(
    (size.width * fraction - childSize.width / 2).clamp(
      0.0,
      math.max(0, size.width - childSize.width),
    ),
    size.height - childSize.height,
  );

  @override
  bool shouldRelayout(_OverPointer old) => old.fraction != fraction;
}

class _CommentMark extends StatelessWidget {
  const _CommentMark({
    required this.comment,
    required this.time,
    required this.onTap,
  });

  static const _size = 24.0;
  static const _spacing = _size + 4;

  final WaveformComment comment;
  final String? time;
  final VoidCallback? onTap;

  static Iterable<Widget> place(
    List<WaveformComment> comments,
    double width,
    WaveformView view,
  ) sync* {
    final sorted = [...comments]
      ..sort((a, b) => a.fraction.compareTo(b.fraction));
    var last = double.negativeInfinity;
    for (final comment in sorted) {
      final left = (width * comment.fraction - _size / 2)
          .clamp(0.0, math.max(0.0, width - _size))
          .toDouble();
      if (left - last < _spacing) continue;
      last = left;
      final total = view.duration;
      final seek = view.onSeek;
      yield Positioned(
        left: left,
        bottom: 4,
        child: _CommentMark(
          comment: comment,
          time: total == null ? null : Fmt.time(total * comment.fraction),
          onTap:
              comment.onTap ??
              (seek == null ? null : () => seek(comment.fraction)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = [comment.name, ?time].join(', ');
    final text = comment.text.trim();
    return WaveTooltip(
      message: text.isEmpty ? label : '$label\n$text',
      child: WavePressable(
        onTap: onTap,
        label: 'Comment by $label',
        radius: _size / 2,
        // The list of comments under the waveform is the way for the keyboard.
        skipTraversal: true,
        builder: (context, _) => WaveAvatar(
          name: comment.name,
          image: comment.image,
          size: _size,
          ringColor: context.colors.bg,
        ),
      ),
    );
  }
}

class _WaveformPainter extends CustomPainter {
  _WaveformPainter({
    required this.bars,
    required this.progress,
    required this.buffered,
    required this.markers,
    required this.mirrored,
    required this.pointer,
    required this.played,
    required this.loaded,
    required this.rest,
    required this.mark,
  });

  final List<double> bars;
  final double progress;
  final double buffered;
  final List<double> markers;
  final bool mirrored;
  final double? pointer;
  final Color played;
  final Color loaded;
  final Color rest;
  final Color mark;

  static const _minHeight = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0) return;
    final fitting = math.max(1, (size.width / (mirrored ? 3.2 : 3.5)).floor());
    final count = bars.isEmpty ? fitting : math.min(fitting, bars.length);
    final pitch = size.width / count;
    for (var i = 0; i < count; i++) {
      final bar = bars.isEmpty ? 0.0 : bars[i * bars.length ~/ count];
      _bar(canvas, size, i * pitch, pitch * 0.7, bar.clamp(0.0, 1.0));
    }
    final paint = Paint()..color = mark;
    for (final fraction in markers) {
      canvas.drawCircle(Offset(size.width * fraction, 3), 2, paint);
    }
    final at = pointer;
    if (at != null) {
      canvas.drawLine(
        Offset(size.width * at, 0),
        Offset(size.width * at, size.height),
        Paint()
          ..color = mark
          ..strokeWidth = 1,
      );
    }
  }

  void _bar(Canvas canvas, Size size, double x, double width, double bar) {
    if (!mirrored) {
      final height = math.max(_minHeight, bar * size.height);
      final top = (size.height - height) / 2;
      _segments(canvas, size, Rect.fromLTWH(x, top, width, height), 1);
      return;
    }
    final base = size.height * 0.68;
    final height = math.max(_minHeight, bar * base);
    _segments(canvas, size, Rect.fromLTWH(x, base - height, width, height), 1);
    _segments(
      canvas,
      size,
      Rect.fromLTWH(x, size.height * 0.71, width, height * 0.42),
      0.5,
    );
  }

  /// The bar under the position is part played: the edge moves smoothly.
  void _segments(Canvas canvas, Size size, Rect bar, double alpha) {
    final playedTo = size.width * progress;
    final loadedTo = math.max(playedTo, size.width * buffered);
    var left = bar.left;
    for (final (end, color) in [
      (playedTo, played),
      (loadedTo, loaded),
      (double.infinity, rest),
    ]) {
      final right = math.min(bar.right, end);
      if (right <= left) continue;
      canvas.drawRect(
        Rect.fromLTRB(left, bar.top, right, bar.bottom),
        Paint()..color = color.withValues(alpha: color.a * alpha),
      );
      left = right;
    }
  }

  @override
  bool shouldRepaint(_WaveformPainter old) =>
      old.bars != bars ||
      old.progress != progress ||
      old.buffered != buffered ||
      old.mirrored != mirrored ||
      old.pointer != pointer ||
      !listEquals(old.markers, markers) ||
      old.played != played ||
      old.loaded != loaded ||
      old.rest != rest ||
      old.mark != mark;
}
