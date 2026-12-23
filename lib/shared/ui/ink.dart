import 'dart:math' as math;

import 'package:flutter/material.dart';

/// WCAG contrast ratio of two opaque colours.
double contrastRatio(Color a, Color b) {
  final first = a.computeLuminance();
  final second = b.computeLuminance();
  return (math.max(first, second) + 0.05) / (math.min(first, second) + 0.05);
}

/// Icon colour on a solid [fill]: white where it reads, otherwise [bg].
///
/// On a cover palette the accent turns almost white, so white alone would
/// vanish there.
Color onFill(Color fill, Color bg) =>
    contrastRatio(Colors.white, fill) >= 3 ? Colors.white : bg;

/// Shadow of the layers that float above the page. Nothing else has one.
const List<BoxShadow> kFloatingShadow = [
  BoxShadow(color: Color(0x40000000), blurRadius: 24, offset: Offset(0, 10)),
];
