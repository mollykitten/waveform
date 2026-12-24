import 'lyric_breaks.dart';
import 'lyrics.dart';

final _timeTag = RegExp(r'^\s*\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]');
final _offsetTag = RegExp(r'^\s*\[offset:\s*([+-]?\d+)\s*\]');
final _wordTag = RegExp(r'<\d{1,3}:\d{1,2}(?:[.:]\d{1,3})?>');
final _spaces = RegExp(r'\s+');

final _contributors = RegExp(r'^\d+\s*contributors?', caseSensitive: false);
final _alsoLike = RegExp(r'^you might also like$', caseSensitive: false);
final _embed = RegExp(r'(?:^|\d+)Embed$');

/// Parses LRC text. Null when it has no timed words.
Lyrics? parseLrc(String source) {
  var offset = 0;
  final timed = <(int, int, String)>[];
  for (final row in source.split('\n')) {
    final shift = _offsetTag.firstMatch(row);
    if (shift != null) offset = int.tryParse(shift.group(1)!) ?? 0;
    var rest = row;
    final times = <int>[];
    for (var tag = _timeTag.firstMatch(rest); tag != null;) {
      times.add(_millis(tag));
      rest = rest.substring(tag.end);
      tag = _timeTag.firstMatch(rest);
    }
    final text = rest.replaceAll(_wordTag, ' ').replaceAll(_spaces, ' ').trim();
    for (final time in times) {
      timed.add((time, timed.length, text));
    }
  }
  // The index keeps equal times in file order: List.sort is not stable.
  timed.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
  // A positive offset shows the words earlier.
  Duration at(int time) =>
      Duration(milliseconds: time > offset ? time - offset : 0);
  final lines = withBreaks([
    for (final (time, _, text) in timed) LyricLine(text, start: at(time)),
  ]);
  return lines.isEmpty ? null : Lyrics(lines: lines, synced: true);
}

int _millis(RegExpMatch tag) {
  final fraction = (tag.group(3) ?? '').padRight(3, '0');
  return int.parse(tag.group(1)!) * 60000 +
      int.parse(tag.group(2)!) * 1000 +
      int.parse(fraction);
}

/// Parses text without timings, dropping what lyrics pages leave around it.
/// The result has no lines when nothing is left.
Lyrics parsePlain(String source) {
  final rows = <String>[];
  for (final raw in source.split('\n')) {
    var row = raw.trim();
    if (_contributors.hasMatch(row) || _alsoLike.hasMatch(row)) continue;
    // The page header, only ever above the first line.
    if (rows.isEmpty && row.endsWith(' Lyrics')) continue;
    final stripped = row.replaceFirst(_embed, '').trim();
    if (stripped.isEmpty && row.isNotEmpty) continue;
    row = stripped;
    if (row.isEmpty && (rows.isEmpty || rows.last.isEmpty)) continue;
    rows.add(row);
  }
  if (rows.isNotEmpty && rows.last.isEmpty) rows.removeLast();
  return Lyrics(lines: [for (final row in rows) LyricLine(row)]);
}
