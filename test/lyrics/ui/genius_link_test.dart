import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/features/lyrics/genius_link.dart';

import '../../shared/widgets/support.dart' show sample;

void main() {
  test('searches for the song, not for its SoundCloud name', () {
    final url = geniusSearchUrl(
      sample('1', title: 'Someone & Co - A Song (prod. X)', artist: 'reposts'),
    );
    expect(url.host, 'genius.com');
    expect(url.queryParameters, {'q': 'Someone A Song'});
  });
}
