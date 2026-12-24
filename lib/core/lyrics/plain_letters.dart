import 'letters.dart';

/// Turns letters picked for their looks into ordinary ones: `𝖘𝖔𝖓𝖌`, `ｓｏｎｇ`,
/// `ꜱᴏɴɢ`, `ᴨеᴄня`. No service finds a song by those.
String plainLetters(String text) {
  final plain = StringBuffer();
  for (final rune in text.runes) {
    plain.write(_plain(rune));
  }
  return plain
      .toString()
      .replaceAll(_piledMarks, '')
      .replaceAllMapped(_word, (match) => _lookalikes(match.group(0)!));
}

/// First letter or digit of an alphabet, how many characters it has and the
/// one it starts with.
final _alphabets = [
  // The mathematical alphabets, thirteen of upper and lower case in a row.
  for (var at = 0x1D400; at < 0x1D6A4; at += 52) ...[
    (at, 26, 0x41),
    (at + 26, 26, 0x61),
  ],
  for (var at = 0x1D7CE; at < 0x1D800; at += 10) (at, 10, 0x30),
  // Full width.
  (0xFF01, 94, 0x21),
  // In circles and squares.
  (0x24B6, 26, 0x41),
  (0x24D0, 26, 0x61),
  (0x1F130, 26, 0x41),
  (0x1F150, 26, 0x41),
  (0x1F170, 26, 0x41),
];

/// Letters the mathematical alphabets borrow from elsewhere.
const _borrowed = {
  'ℬ': 'B', 'ℭ': 'C', 'ℂ': 'C', 'ℰ': 'E', 'ℱ': 'F', 'ℋ': 'H', 'ℌ': 'H', //
  'ℍ': 'H', 'ℐ': 'I', 'ℑ': 'I', 'ℒ': 'L', 'ℳ': 'M', 'ℕ': 'N', 'ℙ': 'P',
  'ℚ': 'Q', 'ℛ': 'R', 'ℜ': 'R', 'ℝ': 'R', 'ℤ': 'Z', 'ℨ': 'Z', 'ℎ': 'h',
  'ℯ': 'e', 'ℊ': 'g', 'ℓ': 'l', 'ℴ': 'o',
};

String _plain(int rune) {
  for (final (first, count, plain) in _alphabets) {
    if (rune >= first && rune < first + count) {
      return String.fromCharCode(plain + rune - first);
    }
  }
  final letter = String.fromCharCode(rune);
  return _borrowed[letter] ?? letter;
}

const _smallLatin = {
  'ᴀ': 'a', 'ʙ': 'b', 'ᴄ': 'c', 'ᴅ': 'd', 'ᴇ': 'e', 'ꜰ': 'f', 'ɢ': 'g', //
  'ʜ': 'h', 'ɪ': 'i', 'ᴊ': 'j', 'ᴋ': 'k', 'ʟ': 'l', 'ᴍ': 'm', 'ɴ': 'n',
  'ᴏ': 'o', 'ᴘ': 'p', 'ǫ': 'q', 'ʀ': 'r', 'ꜱ': 's', 'ᴛ': 't', 'ᴜ': 'u',
  'ᴠ': 'v', 'ᴡ': 'w', 'ʏ': 'y', 'ᴢ': 'z',
};

/// The same shapes in a Cyrillic word.
const _smallCyrillic = {
  'ᴀ': 'а', 'ʙ': 'в', 'ᴦ': 'г', 'ᴇ': 'е', 'ᴋ': 'к', 'ᴧ': 'л', 'ʍ': 'м', //
  'ᴍ': 'м', 'ʜ': 'н', 'ᴏ': 'о', 'ᴨ': 'п', 'ᴩ': 'р', 'ᴘ': 'р', 'ᴄ': 'с',
  'ᴛ': 'т', 'ʏ': 'у', 'ᴣ': 'з', 'ʟ': 'л',
};

final _word = RegExp('[$letters$accents]+', unicode: true);

/// Cyrillic, or a shape that only a Cyrillic word would use.
final _cyrillic = RegExp('[\u0400-\u04FFᴦᴧʍᴨᴩ]');

/// More than two marks on a letter are a decoration.
final _piledMarks = RegExp('[$accents]{3,}', unicode: true);

String _lookalikes(String word) {
  final letters = _cyrillic.hasMatch(word) ? _smallCyrillic : _smallLatin;
  return word.split('').map((letter) => letters[letter] ?? letter).join();
}
