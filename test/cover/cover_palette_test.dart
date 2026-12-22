import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/cover/cover_palette.dart';
import 'package:waveform_app/core/cover/cover_seed.dart';

const _dark = Brightness.dark;
const _light = Brightness.light;

CoverSeed _seed(double degrees, double chroma) =>
    CoverSeed(degrees * math.pi / 180, chroma);

List<Color> _roles(CoverPalette p) => [
  p.cover,
  p.coverSurface,
  p.coverLine,
  p.coverWave,
  p.coverMid,
  p.coverHi,
];

List<int> _channels(Color c) => [
  for (final v in [c.r, c.g, c.b]) (v * 255).round(),
];

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

/// Rows: cover, surface, line, wave, mid, hi.
void _expectPalette(CoverSeed seed, Brightness brightness, List<int> hex) {
  final actual = _roles(coverPalette(seed, brightness));
  for (var i = 0; i < hex.length; i++) {
    final expected = _channels(Color(0xff000000 | hex[i]));
    final got = _channels(actual[i]);
    for (var k = 0; k < 3; k++) {
      expect(
        got[k],
        closeTo(expected[k], 1),
        reason: 'role $i: $got instead of $expected',
      );
    }
  }
}

void main() {
  test('warm hue, dark', () {
    _expectPalette(_seed(30, 0.2), _dark, [
      0x542f29,
      0x623c36,
      0x6e4740,
      0xb37c73,
      0xf3c0b7,
      0xfdf2f0,
    ]);
  });

  test('warm hue, light', () {
    _expectPalette(_seed(30, 0.2), _light, [
      0xf8bdb3,
      0xeeafa4,
      0xe0a398,
      0x9b5f55,
      0x5e362f,
      0x351c18,
    ]);
  });

  test('green hue, dark', () {
    _expectPalette(_seed(145, 0.2), _dark, [
      0x274228,
      0x345035,
      0x3f5b40,
      0x719872,
      0xb6d9b6,
      0xf0f7f0,
    ]);
  });

  test('weak blue hue, light', () {
    _expectPalette(_seed(255, 0.03), _light, [
      0xbdd0e7,
      0xb0c3dc,
      0xa3b6cf,
      0x61738b,
      0x374354,
      0x1d252f,
    ]);
  });

  test('grey, dark', () {
    _expectPalette(CoverSeed.grey, _dark, [
      0x3a3a3a,
      0x484848,
      0x525252,
      0x8c8c8c,
      0xcecece,
      0xf5f5f5,
    ]);
  });

  test('grey, light', () {
    _expectPalette(CoverSeed.grey, _light, [
      0xcecece,
      0xc1c1c1,
      0xb4b4b4,
      0x717171,
      0x424242,
      0x242424,
    ]);
  });

  test('equal seeds give equal palettes', () {
    final a = coverPalette(_seed(30, 0.2), _dark);
    final b = coverPalette(_seed(30, 0.2), _dark);
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a, isNot(coverPalette(_seed(30, 0.2), _light)));
  });

  test('text and waveform stay readable on every hue', () {
    var text = 99.0, wave = 99.0;
    for (var degrees = 0; degrees < 360; degrees += 3) {
      for (final chroma in [0.0, 0.03, 0.2]) {
        for (final brightness in Brightness.values) {
          final p = coverPalette(_seed(degrees.toDouble(), chroma), brightness);
          for (final ink in [p.coverHi, p.coverMid]) {
            for (final ground in [p.cover, p.coverSurface, p.coverLine]) {
              text = math.min(text, _contrast(ink, ground));
            }
          }
          wave = math.min(wave, _contrast(p.coverWave, p.cover));
        }
      }
    }
    printOnFailure('worst text $text, worst wave $wave');
    expect(text, greaterThanOrEqualTo(4.5));
    expect(wave, greaterThanOrEqualTo(3.0));
  });
}
