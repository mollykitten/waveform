/// The same name in two alphabets: `фортуна⋆812` is `FORTUNA 812`.
library;

const _latin = {
  'а': 'a', 'б': 'b', 'в': 'v', 'г': 'g', 'д': 'd', 'е': 'e', 'ё': 'e', //
  'ж': 'zh', 'з': 'z', 'и': 'i', 'й': 'y', 'к': 'k', 'л': 'l', 'м': 'm',
  'н': 'n', 'о': 'o', 'п': 'p', 'р': 'r', 'с': 's', 'т': 't', 'у': 'u',
  'ф': 'f', 'х': 'h', 'ц': 'ts', 'ч': 'ch', 'ш': 'sh', 'щ': 'sch',
  'ъ': '', 'ы': 'y', 'ь': '', 'э': 'e', 'ю': 'yu', 'я': 'ya', //
  'і': 'i', 'ї': 'yi', 'є': 'ye', 'ґ': 'g',
};

final _cyrillic = RegExp('[а-яёіїєґ]');

bool hasCyrillic(String text) => _cyrillic.hasMatch(text.toLowerCase());

/// [name] in Latin letters and lower case, or null without Cyrillic in it.
String? latinSpelling(String name) {
  if (!hasCyrillic(name)) return null;
  return name
      .toLowerCase()
      .split('')
      .map((letter) => _latin[letter] ?? letter)
      .join();
}

/// A form in which the usual ways to write one sound are the same.
String foldSpelling(String name) => (latinSpelling(name) ?? name.toLowerCase())
    .replaceAll('kh', 'h')
    .replaceAll('y', 'i');
