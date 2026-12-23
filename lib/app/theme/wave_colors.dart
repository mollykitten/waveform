import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Палитра Waveform как часть темы: виджеты читают её через `context.colors`.
/// Acid orange используется скупо: только активные элементы.
/// Lime — второй акцент: метки и маркеры (комментарии на waveform, ◆ профиля).
@immutable
class WaveColors extends ThemeExtension<WaveColors> {
  const WaveColors({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.line,
    required this.lineDim,
    required this.waveLow,
    required this.textHi,
    required this.textMid,
    required this.textLow,
    required this.accent,
    required this.lime,
  });

  static const dark = WaveColors(
    bg: Color(0xFF0A0A0A),
    surface: Color(0xFF111111),
    surface2: Color(0xFF1A1A1A),
    line: Color(0xFF2A2A2A),
    lineDim: Color(0xFF1A1A1A),
    waveLow: Color(0xFF3A3A3A),
    textHi: Color(0xFFF5F5F5),
    textMid: Color(0xFF888888),
    textLow: Color(0xFF555555),
    accent: Color(0xFFFF5500),
    lime: Color(0xFFC6FF00),
  );

  // Поверхности
  final Color bg;
  final Color surface;
  final Color surface2;

  // Границы / приглушённая waveform
  final Color line;
  // Removed with the redesign palette.
  final Color lineDim;
  final Color waveLow;

  // Текст
  final Color textHi;
  final Color textMid;
  // Removed with the redesign palette.
  final Color textLow;

  // Акценты
  final Color accent;
  // Removed with the redesign palette.
  final Color lime;

  List<Color> get _values => [
    bg,
    surface,
    surface2,
    line,
    lineDim,
    waveLow,
    textHi,
    textMid,
    textLow,
    accent,
    lime,
  ];

  @override
  WaveColors copyWith({
    Color? bg,
    Color? surface,
    Color? surface2,
    Color? line,
    Color? lineDim,
    Color? waveLow,
    Color? textHi,
    Color? textMid,
    Color? textLow,
    Color? accent,
    Color? lime,
  }) => WaveColors(
    bg: bg ?? this.bg,
    surface: surface ?? this.surface,
    surface2: surface2 ?? this.surface2,
    line: line ?? this.line,
    lineDim: lineDim ?? this.lineDim,
    waveLow: waveLow ?? this.waveLow,
    textHi: textHi ?? this.textHi,
    textMid: textMid ?? this.textMid,
    textLow: textLow ?? this.textLow,
    accent: accent ?? this.accent,
    lime: lime ?? this.lime,
  );

  @override
  WaveColors lerp(WaveColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return WaveColors(
      bg: mix(bg, other.bg),
      surface: mix(surface, other.surface),
      surface2: mix(surface2, other.surface2),
      line: mix(line, other.line),
      lineDim: mix(lineDim, other.lineDim),
      waveLow: mix(waveLow, other.waveLow),
      textHi: mix(textHi, other.textHi),
      textMid: mix(textMid, other.textMid),
      textLow: mix(textLow, other.textLow),
      accent: mix(accent, other.accent),
      lime: mix(lime, other.lime),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WaveColors && listEquals(_values, other._values);

  @override
  int get hashCode => Object.hashAll(_values);
}

extension WaveColorsContext on BuildContext {
  /// Цвета ближайшей темы; вне темы Waveform — тёмные.
  WaveColors get colors =>
      Theme.of(this).extension<WaveColors>() ?? WaveColors.dark;
}
