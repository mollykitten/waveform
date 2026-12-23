import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../core/cover/cover_palette.dart';
import '../../core/cover/cover_seed.dart';
import '../../shared/ui/kit_screen.dart' show waveColorsOnCover;

/// The teal of the design's example cover, for places that show what a cover
/// does to the colours before anything plays.
const _seed = CoverSeed(185 * math.pi / 180, 0.08);

WaveColors sampleCoverColors(Brightness brightness) =>
    waveColorsOnCover(coverPalette(_seed, brightness));
