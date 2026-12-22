import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/wave_shape.dart';

void main() {
  test('radii and spacing follow the spec', () {
    expect(WaveShape.radiusThumb, 3);
    expect(WaveShape.radiusCover, 5);
    expect(WaveShape.radiusControl, 6);
    expect(WaveShape.radiusPanel, 8);
    expect(WaveShape.pagePad, 24);
    expect(WaveShape.sectionGap, 28);
    expect(WaveShape.headerGap, 12);
    expect(WaveShape.tileGap, 16);
  });
}
