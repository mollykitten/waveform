import 'lrclib_client.dart';
import 'lyrics.dart';

/// Invented words spread over the whole track, for `MOCK` builds.
class MockLyrics implements LyricsSource {
  const MockLyrics();

  static const _verse = [
    'paper lanterns over the pier',
    'somebody left the radio on',
    'i count the windows going dark',
    'one for you and two for the rain',
    'the elevator hums in blue',
    'we never learned the last train home',
    'your jacket keeps the smell of smoke',
    'slow down the city is asleep',
  ];
  static const _chorus = [
    'hold the light a little longer',
    'nothing here is in a hurry',
    'draw a circle on the water',
    'watch it open watch it go',
    'hold the light a little longer',
    'till the morning finds us both',
    'till the morning lets us know',
  ];
  static const _fallback = Duration(minutes: 3);

  @override
  Future<Lyrics?> find(LyricsKey key) async {
    final length = key.durationMs > 0
        ? Duration(milliseconds: key.durationMs)
        : _fallback;
    // One slot per line, two for the pause and one for the ending.
    final slot = length ~/ (_verse.length + _chorus.length + 3);
    final lines = <LyricLine>[
      for (var i = 0; i < _verse.length; i++) _line(_verse[i], slot * i, slot),
    ];
    final resume = slot * (_verse.length + 2);
    lines.add(LyricLine('', start: lines.last.end, end: resume));
    for (var i = 0; i < _chorus.length; i++) {
      lines.add(_line(_chorus[i], resume + slot * i, slot));
    }
    return Lyrics(lines: lines, synced: true);
  }

  static LyricLine _line(String text, Duration start, Duration slot) {
    final end = start + slot * 0.85;
    final pieces = text.split(' ');
    final step = (end - start) ~/ pieces.length;
    var from = 0;
    final words = <LyricWord>[];
    for (var i = 0; i < pieces.length; i++) {
      words.add(
        LyricWord(
          from: from,
          to: from + pieces[i].length,
          start: start + step * i,
          end: i + 1 < pieces.length ? start + step * (i + 1) : end,
        ),
      );
      from += pieces[i].length + 1;
    }
    return LyricLine(text, start: start, end: end, words: words);
  }
}
