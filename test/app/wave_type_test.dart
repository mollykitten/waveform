import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/wave_type.dart';

import '../support/package_fonts.dart';

const _high = Color(0xFF000000);
const _mid = Color(0xFF666666);

double _width(String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

Future<List<int>> _pixels(WidgetTester tester, TextStyle style) async {
  const key = Key('capture');
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: RepaintBoundary(
          key: key,
          child: SizedBox(
            width: 240,
            height: 40,
            child: Text('Waveform Ледоход', style: style),
          ),
        ),
      ),
    ),
  );
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return data!.buffer.asUint8List().toList();
  });
  return bytes!;
}

void main() {
  setUpAll(loadGeologica);

  final type = WaveType.of(high: _high, mid: _mid);

  test('sizes, line heights and weights follow the spec', () {
    void check(TextStyle s, double size, double height, double weight) {
      expect(s.fontFamily, 'Geologica');
      expect(s.fontSize, size);
      expect(s.height, height);
      expect(s.fontVariations, [FontVariation('wght', weight)]);
    }

    check(type.display, 46, 1.1, 650);
    check(type.title, 30, 1.15, 650);
    check(type.section, 18, 1.3, 650);
    check(type.body, 14, 1.45, 450);
    check(type.bodyStrong, 14, 1.45, 600);
    check(type.small, 13, 1.4, 450);
    check(type.numbers, 13, 1.4, 450);
    expect(type.display.letterSpacing, closeTo(-1.15, 0.001));
    expect(type.title.letterSpacing, closeTo(-0.6, 0.001));
  });

  test('small text is muted and the rest is high contrast', () {
    for (final s in [
      type.display,
      type.title,
      type.section,
      type.body,
      type.bodyStrong,
    ]) {
      expect(s.color, _high);
    }
    expect(type.small.color, _mid);
    expect(type.numbers.color, _mid);
  });

  test('numbers are tabular', () {
    expect(
      _width('1111', type.numbers),
      moreOrLessEquals(_width('8888', type.numbers), epsilon: 0.01),
    );
    // Control: without the feature the same font is proportional, so the
    // assertion above is not passing on a fixed-width fallback.
    expect(
      _width('1111', type.small),
      lessThan(_width('8888', type.small) - 1),
    );
  });

  testWidgets('the variable weight axis is applied', (tester) async {
    expect(
      _width('Waveform', type.bodyStrong),
      greaterThan(_width('Waveform', type.body)),
    );
  });

  testWidgets('font weight adds no synthetic bold on top of the axis', (
    tester,
  ) async {
    for (final style in [type.bodyStrong, type.title]) {
      final axisOnly = TextStyle(
        fontFamily: style.fontFamily,
        fontSize: style.fontSize,
        height: style.height,
        letterSpacing: style.letterSpacing,
        color: style.color,
        fontVariations: style.fontVariations,
      );
      final rendered = await _pixels(tester, style);
      expect(rendered, await _pixels(tester, axisOnly));
      // Control: the capture does see a change of weight.
      final lighter = style.copyWith(
        fontWeight: FontWeight.w400,
        fontVariations: const [FontVariation('wght', 450)],
      );
      expect(rendered, isNot(await _pixels(tester, lighter)));
    }
  });
}
