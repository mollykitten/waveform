import 'package:flutter/foundation.dart';

import 'letters.dart';
import 'lrc_parser.dart';
import 'lyrics.dart';
import 'lyrics_query.dart';
import 'lyricsfile_parser.dart';
import 'spelling.dart';

/// One answer of the LRCLIB search.
class LrclibHit {
  const LrclibHit({
    required this.title,
    required this.artist,
    this.durationMs = 0,
    this.instrumental = false,
    this.plain,
    this.synced,
    this.lyricsfile,
  });

  factory LrclibHit.fromJson(Map<Object?, Object?> json) {
    String? text(String key) => switch (json[key]) {
      final String value when value.trim().isNotEmpty => value,
      _ => null,
    };
    final seconds = json['duration'];
    return LrclibHit(
      title: text('trackName') ?? '',
      artist: text('artistName') ?? '',
      durationMs: seconds is num ? (seconds * 1000).round() : 0,
      instrumental: json['instrumental'] == true,
      plain: text('plainLyrics'),
      synced: text('syncedLyrics'),
      lyricsfile: text('lyricsfile'),
    );
  }

  final String title;
  final String artist;
  final int durationMs;
  final bool instrumental;
  final String? plain;
  final String? synced;
  final String? lyricsfile;
}

/// How much a match gives, worst first.
enum LyricsRank {
  instrumental,
  plain,

  /// Timed for a recording of another length.
  near,
  lines,
  words,
}

/// An accepted hit.
class LyricsMatch {
  const LyricsMatch(this.lyrics, this.rank, this.deltaMs);

  final Lyrics lyrics;
  final LyricsRank rank;

  /// How far the hit's length is from the track's.
  final int deltaMs;

  bool get timed => rank.index >= LyricsRank.lines.index;

  bool beats(LyricsMatch? other) =>
      other == null ||
      rank.index > other.rank.index ||
      (rank == other.rank && deltaMs < other.deltaMs);
}

/// The most a length may differ for timings to fit.
const _timingSlackMs = 3000;

/// The same for timings that the user may have to move.
const _nearSlackMs = 10000;

/// The same for a hit credited to somebody else.
const _strangerSlackMs = 2000;

/// The same for a name that fits only without its brackets.
const _bareSlackMs = 10000;
const _unknownDelta = 1 << 30;

/// The best of [hits] for a track of [durationMs], or null.
LyricsMatch? bestMatch(
  LyricsQuery query,
  Iterable<LrclibHit> hits,
  int durationMs,
) {
  LyricsMatch? best;
  for (final hit in hits) {
    final match = _match(query, hit, durationMs);
    if (match != null && match.beats(best)) best = match;
  }
  return best;
}

LyricsMatch? _match(LyricsQuery query, LrclibHit hit, int durationMs) {
  final delta = durationMs > 0 && hit.durationMs > 0
      ? (durationMs - hit.durationMs).abs()
      : _unknownDelta;
  final hitArtist = searchTokens(hit.artist);
  final credited = [
    for (final name in query.artists)
      if (_sameArtist(name, hit.artist)) name,
  ];
  final name = parseTrackName(hit.title, hit.artist);
  if (credited.isEmpty) {
    // The words of a name alone could be another song's in another order.
    final title = searchTokens(query.title);
    if (title.length < 3 ||
        delta > _strangerSlackMs ||
        !listEquals([...title], [...searchTokens(name.title)])) {
      return null;
    }
  } else if (delta > _timingSlackMs && !_namesArtist(credited, hit.artist)) {
    // `Sky` is a part of `Sky Ferreira`, but not the same person.
    return null;
  }
  final people = {
    ...hitArtist,
    for (final artist in credited) ...searchTokens(artist),
  };
  if (!_sameTitle(query, name, people) &&
      (delta > _bareSlackMs || !_sameBareTitle(query, name, people))) {
    return null;
  }

  final sameVersion =
      query.versions.length == name.versions.length &&
      query.versions.containsAll(name.versions);
  final timed = _timed(hit);
  if (timed != null && sameVersion && delta <= _nearSlackMs) {
    if (delta > _timingSlackMs) {
      return LyricsMatch(
        Lyrics(lines: timed.lines, synced: true, offLength: true),
        LyricsRank.near,
        delta,
      );
    }
    final words = timed.lines.any((line) => line.words.isNotEmpty);
    return LyricsMatch(
      timed,
      words ? LyricsRank.words : LyricsRank.lines,
      delta,
    );
  }
  final plain = _plain(hit, timed);
  if (plain.lines.isNotEmpty) {
    return LyricsMatch(plain, LyricsRank.plain, delta);
  }
  if (hit.instrumental && delta <= _timingSlackMs && credited.isNotEmpty) {
    return LyricsMatch(
      const Lyrics.instrumental(),
      LyricsRank.instrumental,
      delta,
    );
  }
  return null;
}

Lyrics? _timed(LrclibHit hit) {
  final file = hit.lyricsfile;
  final lrc = hit.synced;
  return (file == null ? null : parseLyricsfile(file)) ??
      (lrc == null ? null : parseLrc(lrc));
}

Lyrics _plain(LrclibHit hit, Lyrics? timed) {
  final own = parsePlain(hit.plain ?? '');
  if (own.lines.isNotEmpty || timed == null) return own;
  return parsePlain(timed.lines.map((line) => line.text).join('\n'));
}

/// Whether a hit without a length is the very song of [query]: the artist's
/// whole name, the same title and the same version. When [loose], one of the
/// titles may have brackets that the other lacks.
bool isSameSong(
  LyricsQuery query,
  String title,
  String artist, {
  bool loose = false,
}) {
  final name = parseTrackName(title, artist);
  return _namesArtist(query.artists, artist) &&
      (loose ? _sameBareTitle : _sameTitle)(
        query,
        name,
        searchTokens(artist),
      ) &&
      query.versions.containsAll(name.versions);
}

/// Whether one of [names] is a whole name in [credit], such as `A feat. B`.
bool _namesArtist(List<String> names, String credit) {
  final credits = [
    credit,
    // Read as the left side of a track name, which splits it into people.
    ...parseTrackName('$credit - x', '').artists,
  ];
  return names.any(
    (name) => credits.any((whole) {
      final (a, b) = _nameTokens(name, whole);
      return _equal(a, b);
    }),
  );
}

/// Whether one name is the other or a part of it.
bool _sameArtist(String name, String credit) {
  final (a, b) = _nameTokens(name, credit);
  return a.isNotEmpty && b.isNotEmpty && (a.containsAll(b) || b.containsAll(a));
}

/// The words of two names, in one alphabet when only one is in Cyrillic.
(Set<String>, Set<String>) _nameTokens(String a, String b) =>
    hasCyrillic(a) == hasCyrillic(b)
    ? (searchTokens(a), searchTokens(b))
    : (searchTokens(foldSpelling(a)), searchTokens(foldSpelling(b)));

bool _sameTitle(LyricsQuery query, LyricsQuery hit, Set<String> artists) {
  final wanted = searchTokens(query.title);
  var found = searchTokens(hit.title);
  final left = hit.artistPart;
  // A dash whose left side names nobody is part of the title.
  if (left != null && searchTokens(left).intersection(artists).isEmpty) {
    found = {...searchTokens(left), ...found};
  }
  if (wanted.isEmpty || found.isEmpty) return false;
  if (_equal(wanted, found)) return true;
  // A self-titled song keeps its name.
  Set<String> bare(Set<String> tokens) {
    final rest = tokens.difference(artists);
    return rest.isEmpty ? tokens : rest;
  }

  return _equal(bare(wanted), bare(found));
}

/// `Song` and `Song (Freestyle)`, but not `Song (A)` and `Song (B)`.
bool _sameBareTitle(LyricsQuery query, LyricsQuery hit, Set<String> artists) {
  LyricsQuery bare(LyricsQuery name) => LyricsQuery(
    title: withoutBrackets(name.title),
    artists: name.artists,
    artistPart: name.artistPart,
  );
  return _sameTitle(bare(query), hit, artists) ||
      _sameTitle(query, bare(hit), artists);
}

bool _equal(Set<String> a, Set<String> b) =>
    a.length == b.length && a.containsAll(b);

const _accents = {
  'a': 'àáâãäåāăą',
  'c': 'çćč',
  'd': 'ďđ',
  'e': 'èéêëēĕėęěё',
  'g': 'ğ',
  'i': 'ìíîïīĭįı',
  'l': 'ĺļľł',
  'n': 'ñńņň',
  'o': 'òóôõöøōŏő',
  'r': 'ŕř',
  's': r'śşšș$',
  't': 'ţťț',
  'u': 'ùúûüũūŭůűų',
  'y': 'ýÿ',
  'z': 'źżž',
};

final _folded = <String, String>{
  for (final MapEntry(:key, :value) in _accents.entries)
    for (final letter in value.split('')) letter: letter == 'ё' ? 'е' : key,
};
final _combining = RegExp(r'[\u0300-\u036F]');
final _apostrophes = RegExp('[\'’‘`´ʼ]');
final _token = RegExp('[$letters$accents$digits]+', unicode: true);

/// The words of [text] as they are compared.
Set<String> searchTokens(String text) {
  final flat = text
      .toLowerCase()
      // Decomposed forms of the two Cyrillic letters that have marks.
      .replaceAll('и\u0306', 'й')
      .replaceAll('е\u0308', 'е')
      .replaceAll(_combining, '')
      .replaceAll(_apostrophes, '')
      .split('')
      .map((letter) => _folded[letter] ?? letter)
      .join();
  return {for (final match in _token.allMatches(flat)) match.group(0)!};
}
