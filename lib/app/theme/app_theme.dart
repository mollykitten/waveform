import 'package:flutter/material.dart';

import 'wave_colors.dart';
import 'wave_shape.dart';
import 'wave_type.dart';

/// Темы Waveform: [dark] и [light] собираются одной функцией из ролей
/// [WaveColors].
abstract final class AppTheme {
  static final ThemeData dark = of(WaveColors.dark, Brightness.dark);
  static final ThemeData light = of(WaveColors.light, Brightness.light);

  /// The Material theme in the roles of [c]. Also used by `CoverTone`, so that
  /// menus, scrollbars and selection follow the cover too.
  static ThemeData of(WaveColors c, Brightness brightness) {
    final type = WaveType.of(high: c.textHi, mid: c.textMid);
    const panel = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(WaveShape.radiusPanel)),
    );
    final scheme = ColorScheme(
      brightness: brightness,
      primary: c.accent,
      onPrimary: c.bg,
      secondary: c.textMid,
      onSecondary: c.bg,
      error: c.accent,
      onError: c.bg,
      surface: c.surface,
      onSurface: c.textHi,
      onSurfaceVariant: c.textMid,
      surfaceContainerLowest: c.bg,
      surfaceContainerLow: c.surface,
      surfaceContainer: c.surface2,
      surfaceContainerHigh: c.surface2,
      surfaceContainerHighest: c.surface2,
      outline: c.wave,
      outlineVariant: c.line,
      inverseSurface: c.textHi,
      onInverseSurface: c.bg,
      surfaceTint: Colors.transparent,
    );
    // The family goes in without a `wght` value: the engine then takes it from
    // `fontWeight`, which older screens still set on their own.
    final base = ThemeData(
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: WaveType.fontFamily,
      fontFamilyFallback: WaveType.fontFamilyFallback,
      extensions: [c],
    );
    return base.copyWith(
      scaffoldBackgroundColor: c.bg,
      canvasColor: c.bg,
      textTheme: base.textTheme.apply(
        bodyColor: c.textHi,
        displayColor: c.textHi,
      ),
      dividerTheme: DividerThemeData(color: c.line, thickness: 0.5, space: 0.5),
      iconTheme: IconThemeData(color: c.textMid, size: 18),
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      // Menus sit on surface2 themselves, so hovering tints instead.
      hoverColor: c.textHi.withValues(alpha: 0.09),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: c.accent,
        selectionColor: c.accent.withValues(alpha: 0.3),
        selectionHandleColor: c.accent,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: const WidgetStatePropertyAll(6),
        radius: const Radius.circular(3),
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.hovered) ||
                  states.contains(WidgetState.dragged)
              ? c.textMid
              : c.wave,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: c.surface2,
          borderRadius: const BorderRadius.all(
            Radius.circular(WaveShape.radiusControl),
          ),
        ),
        textStyle: type.small.copyWith(color: c.textHi),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: c.surface2,
        surfaceTintColor: Colors.transparent,
        shape: panel,
        textStyle: type.body,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? type.body.copyWith(color: c.textMid)
              : type.body,
        ),
        iconColor: c.textMid,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        shape: panel.copyWith(side: BorderSide(color: c.line)),
        titleTextStyle: type.section,
        contentTextStyle: type.body,
      ),
    );
  }
}
