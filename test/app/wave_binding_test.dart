import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/wave_binding.dart';

void main() {
  // The engine sends physical pixels, which the framework has divided by the
  // scale of the display before the event gets here.
  for (final scale in [1.0, 1.5, 2.0]) {
    test('one wheel notch is 53 pixels at a scale of $scale', () {
      final event = PointerScrollEvent(scrollDelta: Offset(0, 100 / scale));
      expect(calmWheel(event, scale).scrollDelta.dy, closeTo(53, 0.001));
    });
  }

  test('a touchpad is left alone', () {
    const event = PointerScrollEvent(
      kind: PointerDeviceKind.trackpad,
      scrollDelta: Offset(0, 12),
    );
    expect(calmWheel(event, 1), same(event));
  });
}
