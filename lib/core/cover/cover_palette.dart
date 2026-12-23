import 'dart:math' as math;
import 'dart:ui';

import 'cover_seed.dart';
import 'oklab.dart';

/// Colours of a surface tinted by the playing cover.
class CoverPalette {
  const CoverPalette({
    required this.cover,
    required this.coverSurface,
    required this.coverLine,
    required this.coverHi,
    required this.coverMid,
    required this.coverWave,
  });

  /// Background.
  final Color cover;

  /// Raised surface on [cover].
  final Color coverSurface;

  /// Dividers and the selected item.
  final Color coverLine;

  /// Primary text.
  final Color coverHi;

  /// Secondary text.
  final Color coverMid;

  /// Played part of a waveform.
  final Color coverWave;

  List<Color> get _values => [
    cover,
    coverSurface,
    coverLine,
    coverHi,
    coverMid,
    coverWave,
  ];

  @override
  bool operator ==(Object other) =>
      other is CoverPalette &&
      other.cover == cover &&
      other.coverSurface == coverSurface &&
      other.coverLine == coverLine &&
      other.coverHi == coverHi &&
      other.coverMid == coverMid &&
      other.coverWave == coverWave;

  @override
  int get hashCode => Object.hashAll(_values);

  @override
  String toString() => 'CoverPalette($_values)';
}

/// OKLab lightness and chroma of one role.
typedef _Role = (double, double);

typedef _Table = ({
  _Role cover,
  _Role surface,
  _Role line,
  _Role wave,
  _Role mid,
  _Role hi,
});

// Lightness is fixed, so contrast holds whatever the cover looks like.
const _Table _dark = (
  cover: (0.35, 0.055),
  surface: (0.40, 0.055),
  line: (0.44, 0.055),
  wave: (0.64, 0.070),
  mid: (0.85, 0.060),
  hi: (0.97, 0.012),
);

const _Table _light = (
  cover: (0.85, 0.070),
  surface: (0.81, 0.075),
  line: (0.77, 0.075),
  wave: (0.55, 0.080),
  mid: (0.38, 0.060),
  hi: (0.26, 0.040),
);

/// Covers weaker than this get proportionally weaker roles.
const _fullChroma = 0.055;

/// The palette of [seed] for a theme of the given [brightness].
CoverPalette coverPalette(CoverSeed seed, Brightness brightness) {
  final table = brightness == Brightness.dark ? _dark : _light;
  final strength = math.min(1.0, seed.chroma / _fullChroma);
  Color paint(_Role role) => _color(role.$1, role.$2 * strength, seed.hue);
  return CoverPalette(
    cover: paint(table.cover),
    coverSurface: paint(table.surface),
    coverLine: paint(table.line),
    coverHi: paint(table.hi),
    coverMid: paint(table.mid),
    coverWave: paint(table.wave),
  );
}

/// OKLCH to sRGB; outside the gamut chroma gives way, lightness does not.
Color _color(double l, double chroma, double hue) {
  var c = chroma;
  while (true) {
    final rgb = linearSrgbFromOklab(l, c * math.cos(hue), c * math.sin(hue));
    if (c <= 0 || rgb.every((v) => v >= -1e-4 && v <= 1.0001)) {
      final [r, g, b] = [
        for (final v in rgb) (encodeSrgb(v.clamp(0.0, 1.0)) * 255).round(),
      ];
      return Color.fromARGB(255, r, g, b);
    }
    c -= 0.004;
  }
}
