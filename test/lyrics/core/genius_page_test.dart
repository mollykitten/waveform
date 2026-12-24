import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/lyrics/genius_page.dart';

final _page = Uri.parse('https://genius.com/right');

void main() {
  test('reads the words and leaves out the rest of the page', () {
    const source = '''
<html><body><h1>A Song Lyrics</h1>
<div data-lyrics-container="true"><div data-exclude-from-selection="true">
<button>7 Contributors</button>A Song Lyrics</div>[Verse]<br/>made <a
href="/1"><span>up
line</span></a> &amp; more<br/><i>(echo)</i><br/><br/>second verse</div>
<div>an advert</div>
<div data-lyrics-container="true">last line</div>
</body></html>''';
    final lyrics = parseGeniusPage(source, _page)!;
    expect(lyrics.lines.map((line) => line.text), [
      '[Verse]',
      'made up line & more',
      '(echo)',
      '',
      'second verse',
      'last line',
    ]);
    expect(lyrics.synced, isFalse);
    expect(lyrics.page, _page);
  });

  test('gives nothing for a page without words', () {
    expect(parseGeniusPage('<html><p>Just a moment</p></html>', _page), isNull);
  });
}
