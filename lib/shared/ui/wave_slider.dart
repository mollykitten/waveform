import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_motion.dart';
import 'wave_focus_ring.dart';
import 'wave_pressable.dart';

/// A horizontal slider. Follows the pointer one to one; arrows, Home, End and
/// the scroll wheel move it too.
class WaveSlider extends StatefulWidget {
  const WaveSlider({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.onChangeEnd,
    this.min = 0,
    this.max = 1,
    this.step,
    this.format,
  });

  final double value;

  /// Null disables the slider.
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;

  /// Screen reader name.
  final String label;
  final double min;
  final double max;

  /// One press of an arrow key; a twentieth of the range by default.
  final double? step;

  /// How a screen reader says the value; percent by default.
  final String Function(double value)? format;

  @override
  State<WaveSlider> createState() => _WaveSliderState();
}

class _WaveSliderState extends State<WaveSlider> {
  static const _thumb = 14.0;

  final _node = FocusNode(debugLabel: 'WaveSlider');
  bool _hovered = false;
  bool _dragging = false;
  double _last = 0;

  bool get _enabled => widget.onChanged != null;
  double get _range => widget.max - widget.min;
  double get _step => widget.step ?? _range / 20;

  @override
  void initState() {
    super.initState();
    WaveInput.watch();
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  double _clamp(double v) => v.clamp(widget.min, widget.max).toDouble();

  void _set(double v) {
    _last = _clamp(v);
    widget.onChanged?.call(_last);
  }

  /// A change made in one go: a key press, a wheel notch, a reader action.
  void _commit(double v) {
    if (!_enabled) return;
    _set(v);
    widget.onChangeEnd?.call(_last);
  }

  void _seek(double dx, double width) =>
      _set(widget.min + (dx - _thumb / 2) / (width - _thumb) * _range);

  void _end() {
    if (!_dragging) return;
    setState(() => _dragging = false);
    widget.onChangeEnd?.call(_last);
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    final target = switch (key) {
      LogicalKeyboardKey.arrowLeft ||
      LogicalKeyboardKey.arrowDown => widget.value - _step,
      LogicalKeyboardKey.arrowRight ||
      LogicalKeyboardKey.arrowUp => widget.value + _step,
      LogicalKeyboardKey.home => widget.min,
      LogicalKeyboardKey.end => widget.max,
      _ => null,
    };
    if (target == null || !_enabled || WaveInput.modified) {
      return KeyEventResult.ignored;
    }
    if (event is! KeyUpEvent) {
      WaveInput.keyboard = true;
      _commit(target);
    }
    return KeyEventResult.handled;
  }

  void _wheel(PointerSignalEvent event) {
    if (!_enabled || event is! PointerScrollEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      final delta = event.scrollDelta.dy != 0
          ? -event.scrollDelta.dy
          : event.scrollDelta.dx;
      _commit(widget.value + delta.sign * _step);
    });
  }

  String _say(double v) =>
      widget.format?.call(v) ?? '${((v - widget.min) / _range * 100).round()}%';

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final forced = WaveForceStates.of(context);
    final focused = _node.hasPrimaryFocus || (forced?.focused ?? false);
    final active =
        _dragging ||
        _hovered ||
        focused ||
        (forced?.hovered ?? false) ||
        (forced?.pressed ?? false);
    final value = _clamp(widget.value);
    final fraction = (value - widget.min) / _range;
    return Semantics(
      container: true,
      slider: true,
      enabled: _enabled,
      label: widget.label,
      value: _say(value),
      increasedValue: _say(_clamp(value + _step)),
      decreasedValue: _say(_clamp(value - _step)),
      onIncrease: _enabled ? () => _commit(value + _step) : null,
      onDecrease: _enabled ? () => _commit(value - _step) : null,
      child: Focus(
        focusNode: _node,
        canRequestFocus: _enabled,
        includeSemantics: false,
        onKeyEvent: _key,
        onFocusChange: (_) => setState(() {}),
        child: WaveFocusRing(
          visible: focused && _enabled,
          radius: 10,
          child: Opacity(
            opacity: _enabled ? 1 : 0.4,
            child: MouseRegion(
              cursor: _enabled ? SystemMouseCursors.click : MouseCursor.defer,
              onEnter: (_) => setState(() => _hovered = true),
              onExit: (_) => setState(() => _hovered = false),
              child: Listener(
                onPointerSignal: _wheel,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.hasBoundedWidth
                        ? constraints.maxWidth
                        : 160.0;
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      excludeFromSemantics: true,
                      onHorizontalDragDown: !_enabled
                          ? null
                          : (d) {
                              WaveInput.keyboard = false;
                              setState(() => _dragging = true);
                              _seek(d.localPosition.dx, width);
                            },
                      onHorizontalDragUpdate: !_enabled
                          ? null
                          : (d) => _seek(d.localPosition.dx, width),
                      onHorizontalDragEnd: !_enabled ? null : (_) => _end(),
                      onHorizontalDragCancel: !_enabled ? null : _end,
                      child: SizedBox(
                        width: width,
                        height: 28,
                        child: Stack(
                          alignment: Alignment.centerLeft,
                          children: [
                            _Track(width: width, color: colors.waveLow),
                            _Track(
                              width: _thumb / 2 + fraction * (width - _thumb),
                              color: colors.accent,
                            ),
                            Positioned(
                              left: fraction * (width - _thumb),
                              child: AnimatedScale(
                                scale: active ? 1.15 : 1,
                                duration: WaveMotion.move(
                                  context,
                                  WaveMotion.hover,
                                ),
                                curve: WaveMotion.easeOut,
                                child: Container(
                                  width: _thumb,
                                  height: _thumb,
                                  decoration: BoxDecoration(
                                    color: colors.accent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Track extends StatelessWidget {
  const _Track({required this.width, required this.color});

  final double width;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: 6,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(3),
    ),
  );
}
