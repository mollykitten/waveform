import 'lyrics.dart';

/// The shortest silence shown as a break of its own.
const minBreak = Duration(seconds: 5);

/// Turns timed lines of either source into the final list.
///
/// [raw] is in ascending order of start, every line has one, and an empty text
/// marks where the singing stops. Words are clipped to their line.
List<LyricLine> withBreaks(List<LyricLine> raw) {
  final lines = <LyricLine>[];
  Duration? silentFrom = Duration.zero;
  for (var i = 0; i < raw.length; i++) {
    final line = raw[i];
    if (line.text.isEmpty) continue;
    final start = line.start!;
    if (silentFrom != null && start - silentFrom >= minBreak) {
      lines.add(LyricLine('', start: silentFrom, end: start));
    }
    final end = _endOf(raw, i);
    lines.add(_clipped(line, end));
    silentFrom = end;
  }
  return lines;
}

/// The earliest of the line's own end, a following pause and the next line.
Duration? _endOf(List<LyricLine> raw, int index) {
  var end = raw[index].end;
  if (index + 1 >= raw.length) return end;
  final next = raw[index + 1];
  final limit = next.start!;
  final isPause = next.text.isEmpty;
  if (end == null) return isPause ? limit : null;
  return end > limit ? limit : end;
}

LyricLine _clipped(LyricLine line, Duration? end) {
  Duration clip(Duration time) => end != null && time > end ? end : time;
  return LyricLine(
    line.text,
    start: line.start,
    end: end,
    words: [
      for (final word in line.words)
        LyricWord(
          from: word.from,
          to: word.to,
          start: clip(word.start),
          end: clip(word.end),
        ),
    ],
  );
}
