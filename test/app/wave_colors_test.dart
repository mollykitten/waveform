import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/wave_colors.dart';
import 'package:waveform_app/app/theme/wave_type.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05;
  final y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  for (final (name, c) in [
    ('dark', WaveColors.dark),
    ('light', WaveColors.light),
  ]) {
    test('$name roles are readable', () {
      for (final ground in [c.bg, c.surface, c.surface2]) {
        expect(_contrast(c.textHi, ground), greaterThanOrEqualTo(4.5));
        expect(_contrast(c.textMid, ground), greaterThanOrEqualTo(4.5));
      }
      expect(_contrast(c.wave, c.bg), greaterThanOrEqualTo(3));
      expect(_contrast(c.wave, c.surface), greaterThanOrEqualTo(3));
      expect(_contrast(c.accent, c.bg), greaterThanOrEqualTo(3));
    });
  }

  test('lerp reaches both ends', () {
    expect(WaveColors.dark.lerp(WaveColors.light, 0), WaveColors.dark);
    expect(WaveColors.dark.lerp(WaveColors.light, 1), WaveColors.light);
  });

  Future<BuildContext> pump(WidgetTester tester, ThemeData theme) async {
    late BuildContext found;
    await tester.pumpWidget(
      Theme(
        data: theme,
        child: Builder(
          builder: (context) {
            found = context;
            return const SizedBox();
          },
        ),
      ),
    );
    return found;
  }

  testWidgets('falls back to dark without the extension', (tester) async {
    final context = await pump(tester, ThemeData());
    expect(context.colors, WaveColors.dark);
  });

  testWidgets('colours and type follow the nearest theme', (tester) async {
    final context = await pump(
      tester,
      ThemeData(extensions: const [WaveColors.light]),
    );
    expect(context.colors, WaveColors.light);
    expect(context.type.body.color, WaveColors.light.textHi);
    expect(context.type.small.color, WaveColors.light.textMid);
  });
}
