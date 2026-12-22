import 'dart:math' as math;
import 'dart:typed_data';

import 'oklab.dart';

/// The only two things a cover lends to the palette: a hue and how strong it is.
class CoverSeed {
  const CoverSeed(this.hue, this.chroma);

  /// A cover without enough colour to take a hue from.
  static const grey = CoverSeed(0, 0);

  /// OKLab hue in radians, 0..2π.
  final double hue;

  /// OKLab chroma of the dominant hue.
  final double chroma;

  @override
  bool operator ==(Object other) =>
      other is CoverSeed && other.hue == hue && other.chroma == chroma;

  @override
  int get hashCode => Object.hash(hue, chroma);

  @override
  String toString() => 'CoverSeed($hue, $chroma)';
}

const _bins = 24;
const _turn = 2 * math.pi;
const _window = _turn / 16;
const _minChroma = 0.03;
const _minColourShare = 0.08;

typedef _Pixel = ({double hue, double chroma, double weight});

/// Finds the dominant hue of [rgba], four bytes per pixel.
CoverSeed coverSeed(Uint8List rgba) {
  final total = rgba.length ~/ 4;
  if (total == 0) return CoverSeed.grey;

  final coloured = <_Pixel>[];
  for (var i = 0; i < total * 4; i += 4) {
    final lab = oklabFromSrgb(rgba[i], rgba[i + 1], rgba[i + 2]);
    final chroma = math.sqrt(lab.a * lab.a + lab.b * lab.b);
    if (chroma <= _minChroma) continue;
    // Near black and near white still count as colour, but carry no hue vote.
    final votes = lab.l > 0.12 && lab.l < 0.97;
    coloured.add((
      hue: math.atan2(lab.b, lab.a) % _turn,
      chroma: chroma,
      weight: votes ? math.sqrt(chroma) : 0,
    ));
  }
  if (coloured.length / total < _minColourShare) return CoverSeed.grey;

  return _average(coloured, _strongestHue(coloured));
}

/// Centre of the heaviest hue bin, counting half of each neighbour.
double _strongestHue(List<_Pixel> pixels) {
  final histogram = List<double>.filled(_bins, 0);
  for (final pixel in pixels) {
    histogram[(pixel.hue / _turn * _bins).floor() % _bins] += pixel.weight;
  }
  var best = 0;
  var bestScore = -1.0;
  for (var i = 0; i < _bins; i++) {
    final neighbours = histogram[(i - 1) % _bins] + histogram[(i + 1) % _bins];
    final score = histogram[i] + 0.5 * neighbours;
    if (score > bestScore) {
      best = i;
      bestScore = score;
    }
  }
  return (best + 0.5) * _turn / _bins;
}

/// Weighted mean of the pixels within ±22.5° of [centre].
CoverSeed _average(List<_Pixel> pixels, double centre) {
  var weights = 0.0, chroma = 0.0, x = 0.0, y = 0.0;
  for (final pixel in pixels) {
    final away = (pixel.hue - centre + math.pi) % _turn - math.pi;
    if (away.abs() >= _window) continue;
    weights += pixel.weight;
    chroma += pixel.chroma * pixel.weight;
    x += math.cos(pixel.hue) * pixel.weight;
    y += math.sin(pixel.hue) * pixel.weight;
  }
  if (weights == 0) return CoverSeed.grey;
  return CoverSeed(math.atan2(y, x) % _turn, chroma / weights);
}
