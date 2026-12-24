import 'package:flutter/foundation.dart';

/// The words of a track.
@immutable
class Lyrics {
  const Lyrics({
    required this.lines,
    this.synced = false,
    this.offLength = false,
    this.page,
  });

  /// The track is known and has no words.
  const Lyrics.instrumental()
    : lines = const [],
      synced = false,
      offLength = false,
      page = null;

  final List<LyricLine> lines;

  /// Every line has a [LyricLine.start], in ascending order.
  final bool synced;

  /// Timed for a recording of another length, so all of it may be early or
  /// late.
  final bool offLength;

  /// The Genius page the words were read from; null when they are LRCLIB's.
  final Uri? page;

  bool get instrumental => lines.isEmpty;

  /// The same words coming [by] later.
  Lyrics shifted(Duration by) => by == Duration.zero
      ? this
      : Lyrics(
          lines: [for (final line in lines) line.shifted(by)],
          synced: synced,
          offLength: offLength,
          page: page,
        );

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

  LyricLine shifted(Duration by) => LyricLine(
    text,
    start: start == null ? null : start! + by,
    end: end == null ? null : end! + by,
    words: [
      for (final word in words)
        LyricWord(
          from: word.from,
          to: word.to,
          start: word.start + by,
          end: word.end + by,
        ),
    ],
  );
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
