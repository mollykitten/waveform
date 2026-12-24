import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/lyrics/lrc_parser.dart';
import 'package:waveform_app/core/lyrics/lyricsfile_parser.dart';

Duration ms(int value) => Duration(milliseconds: value);

void main() {
  group('parseLrc', () {
    test('reads repeated tags, every precision and sorts', () {
      final lyrics = parseLrc(
        '[ar: nobody]\n'
        '[00:03.5] second\n'
        '[00:01] first\n'
        '[00:04.250][00:06.00]again\n',
      )!;

      expect(lyrics.synced, isTrue);
      expect(lyrics.lines.map((l) => l.text), [
        'first',
        'second',
        'again',
        'again',
      ]);
      expect(lyrics.lines.map((l) => l.start), [
        ms(1000),
        ms(3500),
        ms(4250),
        ms(6000),
      ]);
      expect(lyrics.lines.every((l) => l.end == null), isTrue);
    });

    test('shows words earlier for a positive offset', () {
      final lyrics = parseLrc('[offset:+500]\n[00:02.00]word')!;

      expect(lyrics.lines.single.start, ms(1500));
    });

    test('cuts word tags out of the text', () {
      final lyrics = parseLrc('[00:01.00]<00:01.00>one <00:01.50>two')!;

      expect(lyrics.lines.single.text, 'one two');
    });

    test('shows long pauses and the intro, and drops short ones', () {
      final lyrics = parseLrc(
        '[00:08.00]one\n'
        '[00:10.00]\n'
        '[00:12.00]two\n'
        '[00:14.00]\n'
        '[00:30.00]three\n',
      )!;

      expect(lyrics.lines.map((l) => l.text), ['', 'one', 'two', '', 'three']);
      expect(lyrics.lines.first.start, Duration.zero);
      expect(lyrics.lines.first.end, ms(8000));
      expect(lyrics.lines[1].end, ms(10000));
      expect(lyrics.lines[3].start, ms(14000));
      expect(lyrics.lines[3].end, ms(30000));
    });

    test('invents no pause after a line with no known end', () {
      final lyrics = parseLrc('[00:01.00]one\n[00:40.00]two')!;

      expect(lyrics.lines, hasLength(2));
    });

    test('is null without timed words', () {
      expect(parseLrc('just text'), isNull);
      expect(parseLrc('[00:01.00]\n[00:09.00]'), isNull);
    });
  });

  group('parsePlain', () {
    test('drops page leftovers and extra blank lines', () {
      final lyrics = parsePlain(
        '12 ContributorsInvented Lyrics\n'
        'Invented Song Lyrics\n\n\n'
        'first made up line\n'
        'You might also like\n\n\n'
        'second made up line34Embed\n\n',
      );

      expect(lyrics.synced, isFalse);
      expect(lyrics.lines.map((l) => l.text), [
        'first made up line',
        '',
        'second made up line',
      ]);
    });

    test('has no lines when nothing is left', () {
      expect(parsePlain('  \nEmbed\n').lines, isEmpty);
    });
  });

  group('parseLyricsfile', () {
    test('turns words into ranges of the line', () {
      final lyrics = parseLyricsfile('''
version: '1.0'
lines:
  - text: green paper boat
    start_ms: 1000
    end_ms: 9000
    words:
      - {text: 'green ', start_ms: 1000}
      - {text: 'paper ', start_ms: 1500}
      - {text: 'boat', start_ms: 2000}
  - text: next one
    start_ms: 3000
    end_ms: 4000
''')!;

      final line = lyrics.lines.first;
      expect(line.end, ms(3000));
      expect(line.words.map((w) => line.text.substring(w.from, w.to)), [
        'green',
        'paper',
        'boat',
      ]);
      expect(line.words[0].end, ms(1500));
      expect(line.words.last.end, ms(3000));
      expect(lyrics.lines.last.words, isEmpty);
    });

    test('drops words that do not spell the line', () {
      final lyrics = parseLyricsfile('''
lines:
  - text: green boat
    start_ms: 0
    end_ms: 900
    words:
      - {text: 'red ', start_ms: 0}
      - {text: 'boat', start_ms: 400}
''')!;

      expect(lyrics.lines.single.words, isEmpty);
    });

    test('shows a long gap between lines', () {
      final lyrics = parseLyricsfile('''
lines:
  - {text: one, start_ms: 1000, end_ms: 2000}
  - {text: two, start_ms: 20000}
''')!;

      expect(lyrics.lines.map((l) => l.text), ['one', '', 'two']);
      expect(lyrics.lines[1].start, ms(2000));
    });

    test('is null when broken or empty', () {
      expect(parseLyricsfile('lines: [ {'), isNull);
      expect(parseLyricsfile('just a string'), isNull);
      expect(parseLyricsfile('lines: 4'), isNull);
      expect(parseLyricsfile('lines: [{text: no time}]'), isNull);
    });
  });
}
