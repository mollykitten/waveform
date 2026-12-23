import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/app/theme/wave_colors.dart';

const _green = Color(0xFF00FF00);
const _white = Color(0xFFFFFFFF);
const _other = WaveColors(
  bg: _white,
  surface: _white,
  surface2: _white,
  line: _white,
  lineDim: _white,
  waveLow: _white,
  textHi: _white,
  textMid: _white,
  textLow: _white,
  accent: _white,
  lime: _white,
);

Future<WaveColors> _read(WidgetTester tester, ThemeData? theme) async {
  late WaveColors colors;
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Builder(
        builder: (context) {
          colors = context.colors;
          return const SizedBox();
        },
      ),
    ),
  );
  return colors;
}

void main() {
  testWidgets('falls back to dark colours without the extension', (
    tester,
  ) async {
    expect(await _read(tester, null), WaveColors.dark);
  });

  testWidgets('reads the extension of the nearest theme', (tester) async {
    final theme = ThemeData(
      extensions: [WaveColors.dark.copyWith(accent: _green)],
    );
    expect((await _read(tester, theme)).accent, _green);
  });

  test('lerp reaches both ends', () {
    expect(WaveColors.dark.lerp(_other, 0), WaveColors.dark);
    expect(WaveColors.dark.lerp(_other, 1), _other);
  });

  test('app theme carries the dark colours', () {
    expect(AppTheme.dark.extension<WaveColors>(), WaveColors.dark);
  });
}
