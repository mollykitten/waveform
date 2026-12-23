import 'package:flutter/material.dart';

/// Colour roles of the interface. Read them through [WaveColorsContext].
@immutable
class WaveColors extends ThemeExtension<WaveColors> {
  const WaveColors({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.line,
    required this.textHi,
    required this.textMid,
    required this.wave,
    required this.waveLow,
    required this.accent,
  });

  static const dark = WaveColors(
    bg: Color(0xFF1B1D1F),
    surface: Color(0xFF25282B),
    surface2: Color(0xFF30343A),
    line: Color(0xFF373B40),
    textHi: Color(0xFFF2F3F4),
    textMid: Color(0xFFA9AFB5),
    wave: Color(0xFF6D747B),
    waveLow: Color(0xFF4A5056),
    accent: Color(0xFFFF5500),
  );

  static const light = WaveColors(
    bg: Color(0xFFFFFFFF),
    surface: Color(0xFFF1F2F4),
    surface2: Color(0xFFE3E6E9),
    line: Color(0xFFDFE2E5),
    textHi: Color(0xFF17191B),
    textMid: Color(0xFF5B6269),
    wave: Color(0xFF818A93),
    waveLow: Color(0xFFCFD4D9),
    accent: Color(0xFFF04E00),
  );

  /// Page background.
  final Color bg;

  /// Fields, panels and the playing row.
  final Color surface;

  /// Hovered and selected items, menus.
  final Color surface2;

  /// Dividers between large areas.
  final Color line;
  final Color textHi;
  final Color textMid;

  /// Buffered part of a seekable waveform.
  final Color wave;

  /// The part that is not loaded yet, and waveforms that are only pictures.
  final Color waveLow;

  /// Playing now, the main action, the active tab and keyboard focus.
  final Color accent;

  // Removed once every screen is rebuilt.
  Color get lineDim => line;
  Color get textLow => textMid;
  Color get lime => textMid;

  List<Color> get _roles => [
    bg,
    surface,
    surface2,
    line,
    textHi,
    textMid,
    wave,
    waveLow,
    accent,
  ];

  @override
  WaveColors copyWith({
    Color? bg,
    Color? surface,
    Color? surface2,
    Color? line,
    Color? textHi,
    Color? textMid,
    Color? wave,
    Color? waveLow,
    Color? accent,
  }) => WaveColors(
    bg: bg ?? this.bg,
    surface: surface ?? this.surface,
    surface2: surface2 ?? this.surface2,
    line: line ?? this.line,
    textHi: textHi ?? this.textHi,
    textMid: textMid ?? this.textMid,
    wave: wave ?? this.wave,
    waveLow: waveLow ?? this.waveLow,
    accent: accent ?? this.accent,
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
      textHi: mix(textHi, other.textHi),
      textMid: mix(textMid, other.textMid),
      wave: mix(wave, other.wave),
      waveLow: mix(waveLow, other.waveLow),
      accent: mix(accent, other.accent),
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! WaveColors) return false;
    final mine = _roles;
    final theirs = other._roles;
    for (var i = 0; i < mine.length; i++) {
      if (mine[i] != theirs[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_roles);
}

extension WaveColorsContext on BuildContext {
  /// Colours of the nearest theme; dark outside of the app's own themes.
  WaveColors get colors =>
      Theme.of(this).extension<WaveColors>() ?? WaveColors.dark;
}
