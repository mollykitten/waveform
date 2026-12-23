/// Conversions between sRGB and OKLab (https://bottosson.github.io/posts/oklab/).
library;

import 'dart:math' as math;

/// Linear sRGB to cone responses.
const _toLms = [
  [0.4122214708, 0.5363325363, 0.0514459929],
  [0.2119034982, 0.6806995451, 0.1073969566],
  [0.0883024619, 0.2817188376, 0.6299787005],
];

/// Cube-rooted cone responses to OKLab.
const _toLab = [
  [0.2104542553, 0.7936177850, -0.0040720468],
  [1.9779984951, -2.4285922050, 0.4505937099],
  [0.0259040371, 0.7827717662, -0.8086757660],
];

final _fromLms = _inverse(_toLms);
final _fromLab = _inverse(_toLab);

/// OKLab coordinates of an 8-bit sRGB colour.
({double l, double a, double b}) oklabFromSrgb(int r, int g, int b) {
  final lms = _apply(_toLms, [_linear[r], _linear[g], _linear[b]]);
  final lab = _apply(_toLab, [for (final v in lms) _cubeRoot(v)]);
  return (l: lab[0], a: lab[1], b: lab[2]);
}

/// Linear sRGB of an OKLab colour; channels leave 0..1 outside the gamut.
List<double> linearSrgbFromOklab(double l, double a, double b) {
  final lms = _apply(_fromLab, [l, a, b]);
  return _apply(_fromLms, [for (final v in lms) v * v * v]);
}

/// sRGB transfer curve, linear to encoded.
double encodeSrgb(double v) => v <= 0.0031308
    ? v * 12.92
    : 1.055 * math.pow(v, 1 / 2.4).toDouble() - 0.055;

/// sRGB transfer curve, encoded to linear.
double decodeSrgb(double v) =>
    v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();

final _linear = [for (var i = 0; i < 256; i++) decodeSrgb(i / 255)];

double _cubeRoot(double v) => math.pow(v, 1 / 3).toDouble();

List<double> _apply(List<List<double>> m, List<double> v) => [
  for (final row in m) row[0] * v[0] + row[1] * v[1] + row[2] * v[2],
];

List<List<double>> _inverse(List<List<double>> m) {
  double cofactor(int r, int c) =>
      m[(r + 1) % 3][(c + 1) % 3] * m[(r + 2) % 3][(c + 2) % 3] -
      m[(r + 1) % 3][(c + 2) % 3] * m[(r + 2) % 3][(c + 1) % 3];
  final det =
      m[0][0] * cofactor(0, 0) +
      m[0][1] * cofactor(0, 1) +
      m[0][2] * cofactor(0, 2);
  return [
    for (var r = 0; r < 3; r++)
      [for (var c = 0; c < 3; c++) cofactor(c, r) / det],
  ];
}
