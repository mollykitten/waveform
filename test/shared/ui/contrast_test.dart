import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/wave_colors.dart';
import 'package:waveform_app/core/cover/cover_palette.dart';
import 'package:waveform_app/core/cover/cover_seed.dart';
import 'package:waveform_app/shared/ui/ink.dart';
import 'package:waveform_app/shared/ui/kit_screen.dart';

void main() {
  final palettes = <String, WaveColors>{
    'dark': WaveColors.dark,
    'light': WaveColors.light,
    for (final brightness in Brightness.values)
      for (var hue = 0; hue < 360; hue += 30)
        'cover $hue ${brightness.name}': waveColorsOnCover(
          coverPalette(CoverSeed(hue * math.pi / 180, 0.12), brightness),
        ),
  };

  for (final MapEntry(key: name, value: c) in palettes.entries) {
    test('kit text and marks read on the $name palette', () {
      // Text of the kit and the fills it sits on.
      for (final fill in [c.bg, c.surface, c.surface2]) {
        expect(contrastRatio(c.textHi, fill), greaterThanOrEqualTo(4.5));
      }
      expect(contrastRatio(c.textMid, c.bg), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(c.textMid, c.surface), greaterThanOrEqualTo(4.5));
      // The focus frame, the tab underline and the filled controls.
      expect(contrastRatio(c.accent, c.bg), greaterThanOrEqualTo(3));
      // Icons and labels on solid fills.
      expect(
        contrastRatio(onFill(c.textHi, c.bg), c.textHi),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrastRatio(onFill(c.accent, c.bg), c.accent),
        greaterThanOrEqualTo(3),
      );
    });
  }
}
