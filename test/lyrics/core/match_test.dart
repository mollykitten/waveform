import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/lyrics/lyrics_match.dart';
import 'package:waveform_app/core/lyrics/lyrics_query.dart';

const lrc = '[00:01.00]made up line';
const file = '''
lines:
  - text: made up
    start_ms: 1000
    end_ms: 2000
    words:
      - {text: 'made ', start_ms: 1000}
      - {text: 'up', start_ms: 1500}
''';

LrclibHit hit(
  String title,
  String artist, {
  int seconds = 200,
  String? plain = 'made up line',
  String? synced,
  String? lyricsfile,
  bool instrumental = false,
}) => LrclibHit(
  title: title,
  artist: artist,
  durationMs: seconds * 1000,
  plain: plain,
  synced: synced,
  lyricsfile: lyricsfile,
  instrumental: instrumental,
);

LyricsMatch? match(
  String title,
  String uploader,
  LrclibHit candidate, {
  int seconds = 200,
}) => bestMatch(parseTrackName(title, uploader), [candidate], seconds * 1000);

void main() {
  test('accepts messy hit names', () {
    const cases = [
      (
        'Ginseng Strip 2002',
        'Yung Lean',
        'Yung Lean ♦ Ginseng Strip 2002 ♦',
        'Yung Lean',
      ),
      ('Группа крови', 'Кино', '01. Кино - Группа крови', 'Группа КИНО'),
      ('Magnolia', 'Playboi Carti', 'Playboi Carti - Magnolia (Audio)', 'x'),
      ('Ещё', 'Сплин', 'Еще', 'сплин'),
      ('Deja Vu', 'Beyonce', 'Déjà Vu', 'Beyoncé'),
      ('Paris', r'$uicideboy$', 'Paris', 'Suicideboys'),
    ];

    for (final (title, uploader, hitTitle, hitArtist) in cases) {
      final artist = hitArtist == 'x' ? uploader : hitArtist;
      expect(
        match(title, uploader, hit(hitTitle, artist)),
        isNotNull,
        reason: hitTitle,
      );
    }
  });

  test('rejects another song', () {
    expect(match('Paris', 'A', hit('Paris, Texas', 'A')), isNull);
    expect(match('Paris, Texas', 'A', hit('Paris', 'A')), isNull);
    expect(match('Paris', 'A', hit('Paris', 'B')), isNull);
    expect(match('Song', 'A', hit('Other - Song', 'A')), isNull);
  });

  test('trusts a stranger only for a long title of the same length', () {
    final other = hit('one two three', 'B', seconds: 202);

    expect(match('one two three', 'A', other), isNotNull);
    expect(match('one two three', 'A', other, seconds: 199), isNull);
    expect(match('one two', 'A', hit('one two', 'B')), isNull);
  });

  test('a stranger must have the same words in the same order', () {
    final other = hit('three two one', 'B');
    expect(match('one two three', 'A', other), isNull);
  });

  test('part of a name is the artist only with the same length', () {
    final longer = hit('Home', 'Sky Ferreira');
    expect(match('Home', 'Sky', longer), isNotNull);
    expect(match('Home', 'Sky', longer, seconds: 240), isNull);

    final guests = hit('Song', 'Bladee feat. Ecco2k');
    expect(match('Song', 'Bladee', guests, seconds: 240), isNotNull);
  });

  test('a broken hit does not hide a good one', () {
    final query = parseTrackName('Song', 'A');
    final hits = [
      hit('Song', 'A', synced: '[offset:99999999999999999999]\n$lrc'),
      hit(
        'Song',
        'A',
        lyricsfile: 'lines:\n  - {text: made up, start_ms: .inf}',
      ),
      hit('Song', 'A', lyricsfile: file),
    ];
    expect(bestMatch(query, hits, 200000)!.rank, LyricsRank.words);
  });

  test('times only the same version of the same length', () {
    final original = hit('Song', 'A', synced: lrc);

    expect(match('Song', 'A', original)!.rank, LyricsRank.lines);
    expect(match('Song', 'A', original, seconds: 211)!.rank, LyricsRank.plain);
    expect(match('Song (slowed)', 'A', original)!.rank, LyricsRank.plain);
    expect(match('Song', 'A', original, seconds: 0)!.rank, LyricsRank.plain);
  });

  test('builds plain words from timed ones', () {
    final found = match(
      'Song (slowed)',
      'A',
      hit('Song', 'A', plain: null, synced: lrc),
    )!;

    expect(found.lyrics.synced, isFalse);
    expect(found.lyrics.lines.single.text, 'made up line');
  });

  test('prefers words, then lines, then the closer length', () {
    final query = parseTrackName('Song', 'A');
    final plain = hit('Song', 'A');
    final lines = hit('Song', 'A', synced: lrc);
    final far = hit('Song', 'A', lyricsfile: file, seconds: 202);
    final near = hit('Song', 'A', lyricsfile: file, seconds: 201);

    expect(bestMatch(query, [plain, lines], 200000)!.rank, LyricsRank.lines);
    final best = bestMatch(query, [lines, far, near], 200000)!;
    expect(best.rank, LyricsRank.words);
    expect(best.deltaMs, 1000);
  });

  test('says instrumental only for the same artist and length', () {
    final quiet = hit('one two three', 'A', plain: null, instrumental: true);

    expect(match('one two three', 'A', quiet)!.lyrics.instrumental, isTrue);
    expect(match('one two three', 'A', quiet, seconds: 210), isNull);
    expect(match('one two three', 'B', quiet), isNull);
  });

  test('ignores a hit with no words', () {
    expect(match('Song', 'A', hit('Song', 'A', plain: null)), isNull);
  });

  test('brackets may be missing on one side when the length fits', () {
    final freestyle = hit('Song_1 (Freestyle)', 'A');
    expect(match('Song_1', 'A', freestyle), isNotNull);
    expect(match('Song_1', 'A', freestyle, seconds: 240), isNull);
    expect(match('Song_1 (Demo)', 'A', freestyle), isNull);
    expect(match('Song_1', 'A', hit('Song_10', 'A')), isNull);
  });

  test('times another length for the user to move, below an exact one', () {
    final other = hit('Song', 'A', synced: lrc, seconds: 204);
    final near = match('Song', 'A', other)!;
    expect(near.rank, LyricsRank.near);
    expect(near.lyrics.synced && near.lyrics.offLength, isTrue);
    expect(match('Song (slowed)', 'A', other)!.rank, LyricsRank.plain);

    final exact = hit('Song', 'A', synced: lrc);
    final best = bestMatch(parseTrackName('Song', 'A'), [other, exact], 200000);
    expect(best!.lyrics.offLength, isFalse);
  });
}
