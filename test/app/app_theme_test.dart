import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/app/theme/wave_colors.dart';
import 'package:waveform_app/app/theme/wave_type.dart';

void main() {
  for (final (name, theme, c, brightness) in [
    ('dark', AppTheme.dark, WaveColors.dark, Brightness.dark),
    ('light', AppTheme.light, WaveColors.light, Brightness.light),
  ]) {
    test('$name takes every Material part from the roles', () {
      expect(theme.brightness, brightness);
      expect(theme.colorScheme.brightness, brightness);
      expect(theme.extension<WaveColors>(), c);
      expect(theme.scaffoldBackgroundColor, c.bg);
      expect(theme.colorScheme.surface, c.surface);
      expect(theme.colorScheme.onSurface, c.textHi);
      expect(theme.colorScheme.primary, c.accent);
      expect(theme.textSelectionTheme.cursorColor, c.accent);
      expect(theme.popupMenuTheme.color, c.surface2);
      expect(theme.dialogTheme.backgroundColor, c.bg);
      expect(theme.tooltipTheme.textStyle!.color, c.textHi);
      expect(
        (theme.tooltipTheme.decoration! as BoxDecoration).color,
        c.surface2,
      );
      final thumb = theme.scrollbarTheme.thumbColor!;
      expect(thumb.resolve({}), c.wave);
      expect(thumb.resolve({WidgetState.hovered}), c.textMid);
    });

    test('$name draws Geologica with system fallbacks', () {
      for (final style in [
        theme.textTheme.bodyMedium!,
        theme.textTheme.titleLarge!,
        theme.tooltipTheme.textStyle!,
        theme.dialogTheme.titleTextStyle!,
      ]) {
        expect(style.fontFamily, WaveType.fontFamily);
        expect(style.fontFamilyFallback, WaveType.fontFamilyFallback);
      }
      expect(theme.textTheme.bodyMedium!.color, c.textHi);
    });
  }

  test('mono is Geologica with tabular figures, never below 13', () {
    TextStyle mono(double size, [FontWeight weight = FontWeight.w400]) =>
        AppTheme.mono(
          color: WaveColors.dark.textMid,
          size: size,
          weight: weight,
        );

    expect(mono(9).fontSize, 13);
    expect(mono(32).fontSize, 32);
    expect(mono(13).fontFamily, WaveType.fontFamily);
    expect(mono(13).color, WaveColors.dark.textMid);
    expect(mono(13).fontFeatures, contains(const FontFeature.tabularFigures()));
    expect(mono(13, FontWeight.w700).fontVariations, [
      const FontVariation('wght', 700),
    ]);
  });
}
