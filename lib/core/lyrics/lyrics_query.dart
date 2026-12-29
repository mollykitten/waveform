import 'letters.dart';
import 'plain_letters.dart';

/// What to ask a lyrics service about a track with a messy name.
class LyricsQuery {
  const LyricsQuery({
    required this.title,
    required this.artists,
    this.artistPart,
    this.versions = const {},
    this.skip = false,
  });

  /// The song's name without noise and version marks.
  final String title;

  /// Who may have made it, the likeliest first.
  final List<String> artists;

  /// The text left of the dash in the track name, if it was split there.
  final String? artistPart;

  /// Marks such as `remix` or `slowed`: timings of the original do not fit.
  final Set<String> versions;

  /// The track has no words to look for.
  final bool skip;
}

const _start = '(?<![$letters$digits])';
const _end = '(?![$letters$digits])';

RegExp _word(String pattern) => _anyCase('$_start(?:$pattern)$_end');

/// A pattern in lower case that takes capitals too. `caseSensitive: false`
/// does the same, but with ranges as wide as [letters] it compiles slowly.
RegExp _anyCase(String pattern) => RegExp(
  pattern.splitMapJoin(
    // Escapes and classes stay as they are.
    RegExp(r'\\.|\[[^\]]*\]'),
    onNonMatch: (text) => text.replaceAllMapped(RegExp('[a-zа-я]'), (letter) {
      final small = letter.group(0)!;
      return '[$small${small.toUpperCase()}]';
    }),
  ),
  unicode: true,
);

/// Marks that mean another version wherever they stand in a name.
final _clearVersions = <String, RegExp>{
  'slowed': _word('slowed'),
  'reverb': _word('reverb(?:ed)?'),
  'nightcore': _word('nightcore'),
  'sped up': _word('(?:sped|speed)[ -]?up'),
  'remix': _word('remix(?:ed)?|rmx'),
  'bootleg': _word('bootleg'),
  'mashup': _word('mash[ -]?up'),
};

/// Ordinary words too, so they count only in brackets or a dash segment.
final _vagueVersions = <String, RegExp>{
  'live': _word('live'),
  'cover': _word('cover'),
  'edit': _word('edit'),
  'flip': _word('flip'),
};

final _noise = _word(
  'official|video|audio|lyrics?|visuali[sSzZ]er|free (?:download|dl)|out now|'
  'premiere|mv|hd|4k|remaster(?:ed)?|explicit|clip|snippet|release',
);

/// The same outside brackets, where a lone word may belong to the name.
final _looseNoise = _word(
  '(?:official (?:music |lyric )?|music |lyric )(?:video|audio)|'
  '(?:official )?visuali[sSzZ]er|video in desc(?:ription)?|free (?:download|dl)[ !]*\$',
);

/// Capitals only: `Get Out Now` is a name.
final _releaseShout = RegExp(r' OUT NOW[ !]*$');

/// A symbol that sets the uploader's name apart from the song's.
const _divider = '\\s*[$symbols|•·~]';

final _neverSung = _word('type beat|instrumental|karaoke');
final _longSet = _word('dj set|mix');
const _longMs = 15 * 60 * 1000;

final _decoration = RegExp(
  '[$symbols\\u{FE00}-\\u{FE0F}\\u{200B}-\\u{200F}]|'
  '(?<![$letters])[~^*_=|]{2,}|[~^*_=|]{2,}(?![$letters])|<3+',
  unicode: true,
);
final _mention = RegExp('$_start@[$letters${digits}_.]+', unicode: true);
final _contact = _anyCase(
  '$_start(?:inst|insta|ig|tg) *: *[$letters${digits}_.]*',
);
final _hashtag = RegExp(
  '#(?=[${digits}_]*[$letters])[$letters${digits}_]+',
  unicode: true,
);
final _bracket = RegExp(r'\(([^()\[\]{}]*)\)|\[([^()\[\]{}]*)\]|\{([^{}]*)\}');
final _producer = _anyCase(
  '$_start(?:prod(?:\\.|$_end)(?: *by$_end)?|produced by$_end).*',
);

/// `Song p. Somebody`. Before a dash it is an initial: `A P. B - Song`.
final _bareProducer = _anyCase('(?<= )p\\. ?(?=\\S).*');
final _producerMark = _anyCase('^ *(?:prod$_end|produced by|p\\.)');
final _featured = _anyCase(
  // `Song +Guest` too, but not `One + Two`.
  '$_start(?:(?:(?:feat|ft)(?:\\.|$_end)|w/) *|(?<=[ )])\\+(?=[$letters]))(.+)',
);
final _trailingVersion = _anyCase(
  r'(?:(?:^|[ +&,]+)(?:(?:and|n) )?'
  '(?:slowed|reverb(?:ed)?|nightcore|(?:sped|speed)[ -]?up|remix|bootleg|'
  'mashup)$_end)+\$',
);
final _versionSegment = RegExp(
  r'^(?:live(?: (?:at|from|in|version).*)?|(?:\S+ )?(?:edit|flip|cover|'
  r'version))$',
  caseSensitive: false,
);

/// A space on one side is enough: `Artist- Song`, `Artist -Song`.
final _dash = RegExp(r' [-–—−‒―]+ ?| ?[-–—−‒―]+ ');
final _number = RegExp(r'^\s*\d{1,3}\s*[.)]\s+');
final _collab = RegExp(
  r' +(?:x|&|\+|w/|feat\.?|ft\.?|vs\.?) +| *, *',
  caseSensitive: false,
);
final _uploaderNoise = _anyCase(
  ' *- *topic\$|vevo\$|(?<![$letters])official(?![$letters])',
);
final _spaces = RegExp(r'\s+');
final _edges = RegExp(r'^[\s\-–—|:/,+&.*]+|[\s\-–—|:/,+&*]+$');

/// Reads a SoundCloud title and uploader into a [LyricsQuery].
LyricsQuery parseTrackName(
  String title,
  String uploader, {
  int durationMs = 0,
}) {
  title = plainLetters(title);
  uploader = plainLetters(uploader);
  final skip =
      _neverSung.hasMatch(title) ||
      (durationMs > _longMs && _longSet.hasMatch(title));
  final versions = <String>{
    for (final MapEntry(:key, :value) in _clearVersions.entries)
      if (value.hasMatch(title)) key,
  };
  final featured = <String>[];
  final plain = title
      .replaceAll(_decoration, ' ')
      .replaceAll(_mention, ' ')
      .replaceAll(_contact, ' ')
      .replaceAll(_hashtag, ' ')
      .replaceAll('（', '(')
      .replaceAll('）', ')')
      .replaceAll('【', '[')
      .replaceAll('】', ']')
      .replaceAll(_spaces, ' ')
      .replaceFirst(_number, '');
  final unbracketed = _readBrackets(plain, versions, featured);

  final segments = _readSegments(unbracketed, versions, featured);
  final owner = _cleanUploader(uploader);
  String? left;
  var name = segments.join(' - ');
  if (segments.length > 1) {
    left = segments.first;
    name = segments.skip(1).join(' - ');
  } else {
    name = _withoutPrefix(name, owner, title);
  }
  return LyricsQuery(
    title: name.isEmpty ? title.trim() : name,
    artists: _unique([
      if (left != null) ...[left, ...left.split(_collab)],
      owner,
      ...owner.split(_collab),
      ...featured,
    ]),
    artistPart: left,
    versions: versions,
    skip: skip,
  );
}

/// The people in a credit such as `A, B & C`.
List<String> splitArtists(String credit) => _unique(credit.split(_collab));

/// Removes bracketed noise, collecting what it says about the track.
String _readBrackets(
  String source,
  Set<String> versions,
  List<String> featured,
) {
  var text = source;
  // Brackets we keep are hidden so the outer ones can be read.
  final kept = <String>[];
  for (var match = _bracket.firstMatch(text); match != null;) {
    final inner = match.group(1) ?? match.group(2) ?? match.group(3) ?? '';
    final vague = [
      for (final MapEntry(:key, :value) in _vagueVersions.entries)
        if (value.hasMatch(inner)) key,
    ];
    versions.addAll(vague);
    final guests = _featured.firstMatch(inner);
    if (guests != null) featured.addAll(guests.group(1)!.split(_collab));
    final drop =
        guests != null ||
        vague.isNotEmpty ||
        _noise.hasMatch(inner) ||
        _producerMark.hasMatch(inner) ||
        _clearVersions.values.any((version) => version.hasMatch(inner));
    var replacement = ' ';
    if (!drop && inner.trim().isNotEmpty) {
      replacement = '\u{E000}${kept.length}\u{E001}';
      kept.add(match.group(0)!);
    }
    text = text.replaceRange(match.start, match.end, replacement);
    match = _bracket.firstMatch(text);
  }
  for (var i = kept.length - 1; i >= 0; i--) {
    text = text.replaceFirst('\u{E000}$i\u{E001}', kept[i]);
  }
  return text;
}

/// Brackets that tell one song from another of nearly the same name.
final _partOfName = _word(
  'interlude|skit|intro|outro|reprise|part|pt|demo|acoustic|version|'
  'romanized|translation|перевод',
);

/// [title] without the brackets that were kept, often only a producer's name:
/// `Song (Freestyle)` is `Song`.
String withoutBrackets(String title) {
  final bare = _tidy(
    title.replaceAllMapped(
      _bracket,
      (match) => _partOfName.hasMatch(match.group(0)!) ? match.group(0)! : ' ',
    ),
  );
  return bare.isEmpty ? title : bare;
}

/// Splits at dashes outside brackets and drops segments that only describe.
List<String> _readSegments(
  String source,
  Set<String> versions,
  List<String> featured,
) {
  final raw = <String>[];
  var from = 0;
  for (final dash in _dash.allMatches(source)) {
    if (!_balanced(source.substring(from, dash.start))) continue;
    raw.add(source.substring(from, dash.start));
    from = dash.end;
  }
  raw.add(source.substring(from));

  final segments = <String>[];
  for (var (i, segment) in raw.indexed) {
    segment = segment.replaceFirst(_producer, ' ');
    if (i > 0 || raw.length == 1) {
      segment = segment.replaceFirst(_bareProducer, ' ');
    }
    final guests = _featured.firstMatch(segment);
    if (guests != null) {
      final names = guests.group(1)!.split('(').first;
      featured.addAll(names.split(_collab));
      segment = segment.replaceRange(
        guests.start,
        guests.start + guests.group(0)!.indexOf(names) + names.length,
        ' ',
      );
    }
    segment = _tidy(
      segment.replaceAll(_looseNoise, ' ').replaceFirst(_releaseShout, ''),
    );
    if (raw.length > 1 && _versionSegment.hasMatch(segment)) {
      versions.addAll([
        for (final MapEntry(:key, :value) in _vagueVersions.entries)
          if (value.hasMatch(segment)) key,
      ]);
      continue;
    }
    segment = _tidy(segment.replaceFirst(_trailingVersion, ''));
    if (segment.isNotEmpty) segments.add(segment);
  }
  return segments;
}

bool _balanced(String text) {
  var depth = 0;
  for (final rune in text.runes) {
    if (rune == 0x28 || rune == 0x5B) depth++;
    if (rune == 0x29 || rune == 0x5D) depth--;
  }
  return depth <= 0;
}

String _tidy(String text) =>
    text.replaceAll(_spaces, ' ').replaceAll(_edges, '');

String _cleanUploader(String uploader) {
  final name = _tidy(
    uploader.replaceAll(_decoration, ' ').trim().replaceAll(_uploaderNoise, ''),
  );
  // `Someone #crew` is `Someone`, but a tag alone is all the name there is.
  final untagged = _tidy(name.replaceAll(_hashtag, ' '));
  return untagged.isEmpty ? name : untagged;
}

/// `Yung Lean ♦ Ginseng Strip` uploaded by Yung Lean is `Ginseng Strip`.
/// Without the symbol the words are the song's: `Future Nostalgia`.
String _withoutPrefix(String name, String owner, String title) {
  if (owner.isEmpty || name.length <= owner.length) return name;
  final divided = RegExp(
    '${RegExp.escape(owner.toLowerCase())}$_divider',
    unicode: true,
  ).hasMatch(title.toLowerCase());
  final prefixed =
      name.toLowerCase().startsWith(owner.toLowerCase()) &&
      name[owner.length] == ' ';
  return divided && prefixed ? _tidy(name.substring(owner.length)) : name;
}

List<String> _unique(Iterable<String> names) {
  final seen = <String>{};
  return [
    for (final name in names.map(_tidy))
      if (name.isNotEmpty && seen.add(name.toLowerCase())) name,
  ];
}
