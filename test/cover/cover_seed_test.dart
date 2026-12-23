import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/cover/cover_seed.dart';

typedef _Rgb = (int, int, int);

const _grey = (128, 128, 128);
const _red = (200, 40, 40);

/// A 32×32 RGBA image: the first [rows] rows are [top], the rest [bottom].
Uint8List _image(_Rgb top, {int rows = 32, _Rgb bottom = _grey}) {
  final out = Uint8List(32 * 32 * 4);
  for (var i = 0; i < 32 * 32; i++) {
    final (r, g, b) = i < rows * 32 ? top : bottom;
    out.setAll(i * 4, [r, g, b, 255]);
  }
  return out;
}

void _expectSeed(CoverSeed seed, double degrees, double chroma) {
  final diff = (seed.hue * 180 / math.pi - degrees + 180) % 360 - 180;
  expect(diff.abs(), lessThan(0.5), reason: 'hue ${seed.hue * 180 / math.pi}');
  expect(seed.chroma, closeTo(chroma, 0.001));
}

void main() {
  test('reads hue and chroma of a solid cover', () {
    _expectSeed(coverSeed(_image(_red)), 26.77, 0.1956);
  });

  test('picks the dominant hue over a smaller one', () {
    final image = _image(_red, rows: 8, bottom: (40, 80, 200));
    _expectSeed(coverSeed(image), 265.41, 0.1921);
  });

  test('averages neighbouring hues', () {
    final image = _image((230, 30, 110), rows: 16, bottom: (230, 30, 90));
    _expectSeed(coverSeed(image), 8.78, 0.2279);
  });

  test('keeps a red cover red when its hues straddle zero', () {
    // (230,30,130) sits below 0°, (230,30,100) above it.
    final image = _image((230, 30, 130), rows: 16, bottom: (230, 30, 100));
    final degrees = coverSeed(image).hue * 180 / math.pi;
    expect(degrees < 20 || degrees > 340, isTrue, reason: 'hue $degrees');
  });

  test('a grey cover has no hue', () {
    expect(coverSeed(_image(_grey)), CoverSeed.grey);
  });

  test('ignores colour on less than 8% of the cover', () {
    expect(coverSeed(_image(_red, rows: 2)), CoverSeed.grey);
  });

  test('takes colour on more than 8% of the cover', () {
    final degrees = coverSeed(_image(_red, rows: 3)).hue * 180 / math.pi;
    expect(degrees, closeTo(26.77, 0.5));
  });

  test('stays finite on every near-black colour', () {
    for (var r = 0; r <= 24; r += 4) {
      for (var g = 0; g <= 24; g += 4) {
        for (var b = 0; b <= 24; b += 4) {
          final seed = coverSeed(_image((r, g, b)));
          expect(seed.hue.isFinite, isTrue, reason: '($r,$g,$b)');
          expect(seed.chroma.isFinite, isTrue, reason: '($r,$g,$b)');
        }
      }
    }
  });

  test('an empty list is grey', () {
    expect(coverSeed(Uint8List(0)), CoverSeed.grey);
  });
}
