import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../app/theme/wave_colors.dart';
import '../../../core/lyrics/lyrics.dart';

/// A line that lights up as it is sung: word by word when the words are timed,
/// whole otherwise.
class SungText extends StatefulWidget {
  const SungText({
    super.key,
    required this.line,
    required this.style,
    required this.position,
    required this.light,
    this.hovered = false,
  });

  final LyricLine line;
  final TextStyle style;
  final ValueListenable<Duration> position;

  /// How much of the light is on: 1 for the current line, 0 for the others.
  final Animation<double> light;
  final bool hovered;

  /// How far the unlit words stand out from the page. Low enough for the sung
  /// ones to be found at a glance, and still above 3:1 for type this large.
  static const rest = 0.7;

  @override
  State<SungText> createState() => _SungTextState();
}

class _SungTextState extends State<SungText> {
  final _painter = TextPainter();

  @override
  void dispose() {
    _painter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // The same text twice, so everything that shapes it has to match.
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    final direction = _directionOf(widget.line.text);
    final scaler = MediaQuery.textScalerOf(context);
    final locale = Localizations.maybeLocaleOf(context);
    _painter
      ..text = TextSpan(
        text: widget.line.text,
        style: style.copyWith(color: colors.textHi),
      )
      ..textDirection = direction
      ..textScaler = scaler
      ..locale = locale;
    return SizedBox(
      width: double.infinity,
      child: CustomPaint(
        foregroundPainter: _LightPainter(
          text: _painter,
          words: widget.line.words,
          position: widget.position,
          light: widget.light,
          color: colors.textHi,
          style: style,
          scaler: scaler,
          line: widget.line.text,
        ),
        child: Text(
          widget.line.text,
          locale: locale,
          textDirection: direction,
          textScaler: scaler,
          style: style.copyWith(
            color: widget.hovered
                ? colors.textMid
                : Color.lerp(colors.bg, colors.textMid, SungText.rest),
          ),
        ),
      ),
    );
  }

  static final _rightToLeft = RegExp(r'[\u0590-\u08FF\uFB1D-\uFEFC]');

  static TextDirection _directionOf(String text) =>
      _rightToLeft.hasMatch(text) ? TextDirection.rtl : TextDirection.ltr;
}

class _LightPainter extends CustomPainter {
  _LightPainter({
    required this.text,
    required this.words,
    required this.position,
    required this.light,
    required this.color,
    required this.style,
    required this.scaler,
    required this.line,
  }) : super(
         repaint: words.isEmpty ? light : Listenable.merge([light, position]),
       );

  final TextPainter text;
  final List<LyricWord> words;
  final ValueListenable<Duration> position;
  final Animation<double> light;
  final Color color;
  final TextStyle style;
  final TextScaler scaler;
  final String line;

  /// Width of the soft edge of the light, as a share of the font size.
  static const _feather = 0.5;

  @override
  void paint(Canvas canvas, Size size) {
    final light = this.light.value;
    if (light <= 0) return;
    text.layout(minWidth: size.width, maxWidth: size.width);
    final whole = Offset.zero & size;
    if (light < 1) {
      canvas.saveLayer(
        whole.inflate(size.height),
        Paint()..color = color.withValues(alpha: light),
      );
    }
    words.isEmpty ? text.paint(canvas, Offset.zero) : _paintWords(canvas);
    if (light < 1) canvas.restore();
  }

  void _paintWords(Canvas canvas) {
    final now = position.value;
    final sung = Path();
    var any = false;
    for (final word in words) {
      if (now < word.start) break;
      if (now >= word.end) {
        for (final box in _boxes(word)) {
          sung.addRect(box.toRect());
          any = true;
        }
      } else {
        _paintPartly(canvas, word, now);
      }
    }
    if (!any) return;
    canvas
      ..save()
      ..clipPath(sung, doAntiAlias: false);
    text.paint(canvas, Offset.zero);
    canvas.restore();
  }

  List<TextBox> _boxes(LyricWord word) => text.getBoxesForSelection(
    TextSelection(baseOffset: word.from, extentOffset: word.to),
  );

  void _paintPartly(Canvas canvas, LyricWord word, Duration now) {
    final length = (word.end - word.start).inMicroseconds;
    final done = (now - word.start).inMicroseconds / length;
    final feather = (style.fontSize ?? 14) * _feather;
    for (final box in _boxes(word)) {
      final rect = box.toRect();
      final reach = (rect.width + feather) * done;
      final reverse = box.direction == TextDirection.rtl;
      final edge = reverse ? rect.right - reach : rect.left + reach;
      final soft = reverse
          ? Rect.fromLTRB(edge, rect.top, edge + feather, rect.bottom)
          : Rect.fromLTRB(edge - feather, rect.top, edge, rect.bottom);
      canvas
        ..saveLayer(rect, Paint())
        ..clipRect(rect, doAntiAlias: false);
      text.paint(canvas, Offset.zero);
      canvas
        ..drawRect(
          rect,
          Paint()
            ..blendMode = BlendMode.dstIn
            ..shader = LinearGradient(
              begin: reverse ? Alignment.centerRight : Alignment.centerLeft,
              end: reverse ? Alignment.centerLeft : Alignment.centerRight,
              colors: [color, color.withValues(alpha: 0)],
            ).createShader(soft),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_LightPainter old) =>
      old.line != line ||
      old.words != words ||
      old.color != color ||
      old.style != style ||
      old.scaler != scaler ||
      old.position != position ||
      old.light != light;
}
