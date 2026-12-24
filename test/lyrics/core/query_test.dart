import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/lyrics/lyrics_query.dart';

void main() {
  // title, uploader -> clean title, first artist, version marks
  const table = [
    ('Be Nice 2 Me', 'Bladee', 'Be Nice 2 Me', 'Bladee', <String>{}),
    (
      'Yung Lean ♦ Ginseng Strip 2002 ♦',
      'YUNG LEAN',
      'Ginseng Strip 2002',
      'YUNG LEAN',
      <String>{},
    ),
    ('Кино - Группа крови', 'fan', 'Группа крови', 'Кино', <String>{}),
    ('01. Кино - Группа крови', 'fan', 'Группа крови', 'Кино', <String>{}),
    (
      "Playboi Carti - Magnolia (Prod. Pi'erre Bourne)",
      'x',
      'Magnolia',
      'Playboi Carti',
      <String>{},
    ),
    ('magnolia prod. someone @nick', 'carti', 'magnolia', 'carti', <String>{}),
    (
      'Travis Scott - SICKO MODE (slowed + reverb)',
      'random',
      'SICKO MODE',
      'Travis Scott',
      {'slowed', 'reverb'},
    ),
    (
      'sicko mode slowed + reverb',
      'a',
      'sicko mode',
      'a',
      {'slowed', 'reverb'},
    ),
    ('Nightcore - Neon Rain', 'a', 'Neon Rain', 'a', {'nightcore'}),
    ('A - Song (B Remix)', 'u', 'Song', 'A', {'remix'}),
    ('A - Song - Live at Wembley', 'u', 'Song', 'A', {'live'}),
    ('Oasis - Live Forever', 'u', 'Live Forever', 'Oasis', <String>{}),
    ('Mix It Up', 'u', 'Mix It Up', 'u', <String>{}),
    (
      'Artist - Song [Official Video] #trap 🔥🔥',
      'u',
      'Song',
      'Artist',
      <String>{},
    ),
    ('Artist — Song (FREE DOWNLOAD)', 'u', 'Song', 'Artist', <String>{}),
    ('Song (Part II)', 'u', 'Song (Part II)', 'u', <String>{}),
    ('米津玄師 - 感電 【MV】', 'u', '感電', '米津玄師', <String>{}),
    ('밤편지', '아이유 - Topic', '밤편지', '아이유', <String>{}),
    ('Paris', r'$uicideboy$', 'Paris', r'$uicideboy$', <String>{}),
    ('Song', 'ArtistVEVO', 'Song', 'Artist', <String>{}),
    ('Song OUT NOW', 'The Band Official', 'Song', 'The Band', <String>{}),
  ];

  // Words that look like noise or the uploader but belong to the name.
  const kept = [
    ('Lana Del Rey - Video Games', 'u', 'Video Games', 'Lana Del Rey'),
    ('Audio Push - Song', 'u', 'Song', 'Audio Push'),
    ('A - Get Out Now', 'u', 'Get Out Now', 'A'),
    ('Future Nostalgia', 'Future', 'Future Nostalgia', 'Future'),
    ('A - F**k Love', 'u', 'F**k Love', 'A'),
  ];

  for (final (title, uploader, clean, artist) in kept) {
    test('keeps the words of "$title"', () {
      final query = parseTrackName(title, uploader);

      expect(query.title, clean);
      expect(query.artists.first, artist);
    });
  }

  for (final (title, uploader, clean, artist, versions) in table) {
    test('reads "$title" by $uploader', () {
      final query = parseTrackName(title, uploader);

      expect(query.title, clean);
      expect(query.artists.first, artist);
      expect(query.versions, versions);
      expect(query.skip, isFalse);
    });
  }

  test('offers every collaborator, the uploader and the guests', () {
    final query = parseTrackName('A & B x C - Song (feat. D, E) ft. F', 'up');

    expect(query.title, 'Song');
    expect(query.artists, ['A & B x C', 'A', 'B', 'C', 'up', 'D', 'E', 'F']);
  });

  test('does not split at a dash inside brackets', () {
    expect(parseTrackName('Song (one - two)', 'u').title, 'Song (one - two)');
  });

  test('keeps the original title when nothing else is left', () {
    expect(parseTrackName('(Official Video)', 'u').title, '(Official Video)');
  });

  test('skips tracks that have no words', () {
    for (final title in ['drake type beat', 'Song (Instrumental)', 'karaoke']) {
      expect(parseTrackName(title, 'u').skip, isTrue, reason: title);
    }
  });

  test('skips a mix only when it is long', () {
    const long = 20 * 60 * 1000;

    expect(parseTrackName('summer mix', 'u', durationMs: long).skip, isTrue);
    expect(parseTrackName('DJ Set', 'u', durationMs: long).skip, isTrue);
    expect(parseTrackName('summer mix', 'u', durationMs: 200000).skip, isFalse);
  });

  test('reads guests after a plus and several names in an uploader', () {
    final query = parseTrackName('Song_1(FREESTYLE) +Guest, Other', 'One,Two');
    expect(query.title, 'Song_1(FREESTYLE)');
    expect(query.artists, ['One,Two', 'One', 'Two', 'Guest', 'Other']);

    expect(parseTrackName('Song w/ Guest', 'One').artists, ['One', 'Guest']);
    expect(parseTrackName('One + Two', 'x').title, 'One + Two');
  });

  test('reads letters picked for their looks', () {
    for (final (written, plain) in [
      ('𝖘𝖔𝖓𝖌 𝟙𝟚', 'song 12'),
      ('ｓｏｎｇ', 'song'),
      ('ꜱᴏɴɢ', 'song'),
      ('ⓢⓞⓝⓖ', 'song'),
      ('ℋℯ𝓁𝓁ℴ', 'Hello'),
      ('ᴛёʍный ᴨᴩинц', 'тёмный принц'),
      ('s\u0300\u0301\u0302\u0303ong', 'song'),
      ('Déjà vu, ещё', 'Déjà vu, ещё'),
    ]) {
      expect(parseTrackName(written, 'x').title, plain, reason: written);
    }
  });

  test('splits at any dash with a space next to it', () {
    for (final name in ['A- Song', 'A -Song', 'A ― Song', 'A -- Song']) {
      final query = parseTrackName(name, 'x');
      expect(query.artistPart, 'A', reason: name);
      expect(query.title, 'Song', reason: name);
    }
    expect(parseTrackName('Uh-oh', 'x').title, 'Uh-oh');
  });

  test('drops contacts and a bare producer mark', () {
    expect(parseTrackName('Song p. Somebody', 'x').title, 'Song');
    expect(parseTrackName('Song inst: some.body', 'x').title, 'Song');
  });

  test('drops leftovers around a name', () {
    for (final name in [
      'Song **VIDEO IN DESCRIPTION**',
      'Song *video in desc*',
      'Song <3',
    ]) {
      expect(parseTrackName(name, 'x').title, 'Song', reason: name);
    }
    expect(withoutBrackets('Song (x n y)'), 'Song');
    expect(withoutBrackets('Song (Interlude)'), 'Song (Interlude)');
  });

  test('patterns name letters by ranges, which compile fast', () {
    for (final file in Directory('lib/core/lyrics').listSync()) {
      if (file is! File || file.path.endsWith('/letters.dart')) continue;
      expect(
        file.readAsStringSync(),
        isNot(contains(RegExp(r'\\[pP]\{'))),
        reason: file.path,
      );
    }
  });

  test('capitals and initials', () {
    expect(parseTrackName('A - Song VISUALIZER', 'x').title, 'Song');
    final query = parseTrackName('A P. B feat. C - Song p. D', 'x');
    expect(query.title, 'Song');
    expect(query.artists, containsAll(['A P. B', 'C']));
  });
}
