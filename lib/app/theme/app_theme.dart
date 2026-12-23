import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'wave_colors.dart';
import 'wave_shape.dart';
import 'wave_type.dart';

/// Темы Waveform: [dark] и [light] собираются одной функцией из ролей
/// [WaveColors]. Размеры и [mono] ниже нужны экранам, которые ещё не переделаны.
abstract final class AppTheme {
  /// Радиус скруглений — брутальные углы.
  static const double radius = 3;
  static const BorderRadius borderRadius = BorderRadius.all(
    Radius.circular(radius),
  );

  /// Толщина границ.
  static const double borderWidth = 0.5;

  // Высоты постоянной «хромы» оболочки (контент скроллится под ними сквозь блюр).
  // topBarHeight = 28 (traffic-lights clearance на macOS fullSize content view)
  // + 48 (контент). Меньше — кнопки и светофор накладываются.
  static const double topBarHeight = 76;
  static const double playerHeight = 72;

  // Ритмика отступов (кратно 4) — единая по всем экранам.
  static const double pagePad = 28; // горизонтальные поля контента
  static const double sectionGap = 40; // между секциями-каруселями
  static const double headerGap = 16; // от заголовка секции до контента
  static const double cardGap = 14; // между карточками в карусели

  /// Длительность hover/press-переходов (UX-гайд: 150–300ms).
  static const Duration motion = Duration(milliseconds: 180);

  static Border border(Color color) =>
      Border.all(color: color, width: borderWidth);

  static BorderSide borderSide(Color color) =>
      BorderSide(color: color, width: borderWidth);

  /// Табличные цифры заданного размера, но не мельче 13. Осталось от
  /// моноширинного шрифта; новый код берёт `context.type.numbers`.
  static TextStyle mono({
    required Color color,
    double size = 13,
    FontWeight weight = FontWeight.w400,
    double? letterSpacing,
    double? height,
  }) => WaveType.of(high: color, mid: color).numbers.copyWith(
    fontSize: math.max(size, 13),
    fontWeight: weight,
    // Обычный текст набран 450, остальные начертания — своим значением.
    fontVariations: [
      FontVariation(
        'wght',
        weight == FontWeight.w400 ? 450 : weight.value.toDouble(),
      ),
    ],
    letterSpacing: letterSpacing,
    height: height,
  );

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
      dividerTheme: DividerThemeData(
        color: c.line,
        thickness: borderWidth,
        space: borderWidth,
      ),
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
