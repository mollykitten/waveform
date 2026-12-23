import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/wave_motion.dart';

void main() {
  Future<BuildContext> pump(WidgetTester tester, {required bool off}) async {
    late BuildContext found;
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(disableAnimations: off),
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

  testWidgets('full motion keeps durations', (tester) async {
    final context = await pump(tester, off: false);
    expect(WaveMotion.reduced(context), isFalse);
    expect(WaveMotion.move(context, WaveMotion.panel), WaveMotion.panel);
    expect(WaveMotion.fade(context, WaveMotion.color), WaveMotion.color);
  });

  testWidgets('reduced motion drops movement and shortens fades', (
    tester,
  ) async {
    final context = await pump(tester, off: true);
    expect(WaveMotion.reduced(context), isTrue);
    expect(WaveMotion.move(context, WaveMotion.panel), Duration.zero);
    expect(
      WaveMotion.fade(context, WaveMotion.color),
      const Duration(milliseconds: 120),
    );
  });
}
