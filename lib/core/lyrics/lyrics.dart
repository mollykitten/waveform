import 'package:flutter/foundation.dart';

/// The words of a track.
@immutable
class Lyrics {
  const Lyrics({required this.lines, this.synced = false});

  /// The track is known and has no words.
  const Lyrics.instrumental() : lines = const [], synced = false;

  final List<LyricLine> lines;

  /// Every line has a [LyricLine.start], in ascending order.
  final bool synced;

  bool get instrumental => lines.isEmpty;

  /// The line being sung at [position], or -1 before the first one.
  int lineAt(Duration position) {
    if (!synced) return -1;
    var low = 0;
    var high = lines.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (lines[middle].start! <= position) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low - 1;
  }
}

/// One line. In synced lyrics an empty [text] is a break without singing; in
/// plain ones it separates verses.
@immutable
class LyricLine {
  const LyricLine(this.text, {this.start, this.end, this.words = const []});

  final String text;
  final Duration? start;

  /// When the singing stops, no later than the start of the next line. Null
  /// when it is not known.
  final Duration? end;

  /// Timing inside the line, in order; empty when only the line is timed.
  final List<LyricWord> words;

  bool get isBreak => text.isEmpty;
}

/// A piece of a line, as the range [from] to [to] of its text.
@immutable
class LyricWord {
  const LyricWord({
    required this.from,
    required this.to,
    required this.start,
    required this.end,
  });

  final int from;
  final int to;
  final Duration start;
  final Duration end;
}
