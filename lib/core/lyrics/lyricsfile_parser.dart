import 'package:yaml/yaml.dart';

import 'lyric_breaks.dart';
import 'lyrics.dart';

/// Parses LRCLIB's YAML format. Null when it is broken or has no timed words.
Lyrics? parseLyricsfile(String source) {
  final Object? document;
  try {
    document = loadYaml(source);
  } on Exception {
    return null;
  }
  if (document is! Map) return null;
  final entries = document['lines'];
  if (entries is! List) return null;

  final rows = [
    for (final entry in entries)
      if (entry is Map && _time(entry['start_ms']) != null) entry,
  ];
  // List.sort is not stable, so equal starts are ordered by index.
  final order = List.generate(rows.length, (i) => i)
    ..sort((a, b) {
      final byTime = _time(
        rows[a]['start_ms'],
      )!.compareTo(_time(rows[b]['start_ms'])!);
      return byTime != 0 ? byTime : a - b;
    });
  final lines = withBreaks([
    for (var i = 0; i < order.length; i++)
      _line(
        rows[order[i]],
        next: i + 1 < order.length
            ? _time(rows[order[i + 1]]['start_ms'])
            : null,
      ),
  ]);
  return lines.isEmpty ? null : Lyrics(lines: lines, synced: true);
}

Duration? _time(Object? millis) =>
    millis is num && millis >= 0 && millis.isFinite
    ? Duration(milliseconds: millis.toInt())
    : null;

LyricLine _line(Map<Object?, Object?> row, {Duration? next}) {
  final text = '${row['text'] ?? ''}'.trim();
  final start = _time(row['start_ms'])!;
  var end = _time(row['end_ms']);
  if (end != null && end < start) end = null;
  return LyricLine(
    text,
    start: start,
    end: end,
    words: text.isEmpty ? const [] : _words(row['words'], text, end ?? next),
  );
}

/// Empty unless every word is timed, in order, and together they spell [text].
List<LyricWord> _words(Object? source, String text, Duration? lineEnd) {
  if (source is! List || lineEnd == null) return const [];
  final parts = <(String, Duration)>[];
  for (final word in source) {
    if (word is! Map) return const [];
    final piece = word['text'];
    final start = _time(word['start_ms']);
    if (piece is! String || start == null) return const [];
    if (parts.isNotEmpty && start < parts.last.$2) return const [];
    parts.add((piece, start));
  }
  final joined = parts.map((part) => part.$1).join();
  if (joined.trim() != text) return const [];

  final words = <LyricWord>[];
  var offset = joined.trimLeft().length - joined.length;
  for (var i = 0; i < parts.length; i++) {
    final (piece, start) = parts[i];
    final from = offset + piece.length - piece.trimLeft().length;
    final length = piece.trim().length;
    offset += piece.length;
    if (length == 0) continue;
    final end = i + 1 < parts.length ? parts[i + 1].$2 : lineEnd;
    words.add(
      LyricWord(
        from: from,
        to: from + length,
        start: start,
        end: end < start ? start : end,
      ),
    );
  }
  return words;
}
