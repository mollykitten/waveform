import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/features/library/likes_query.dart';
import 'package:waveform_app/features/library/widgets/page_parts.dart';
import 'package:waveform_app/shared/models/track.dart';

Track _t(String id, String title, String artist, [String genre = '']) => Track(
  id: id,
  title: title,
  artist: artist,
  durationMs: 1000,
  likes: 0,
  reposts: 0,
  plays: 0,
  waveform: const [],
  genre: genre,
);

final _likes = [
  _t('1', 'Ледоход', 'Соня Верт', 'Ambient'),
  _t('2', 'kite', 'Jun Arai', 'techno'),
  _t('3', 'Halogen', 'Ines Okafor', 'Techno '),
  _t('4', 'Kite', 'Ann'),
];

List<String> _ids(LikesFilter filter) => [
  for (final track in likesView(_likes, filter)) track.id,
];

void main() {
  test('without a filter the list itself comes back', () {
    expect(likesView(_likes, noLikesFilter), same(_likes));
  });

  test('looks in titles and artists, whatever the case', () {
    const base = noLikesFilter;
    expect(_ids((query: 'ЛЕДО', genre: null, order: base.order)), ['1']);
    expect(_ids((query: ' okafor ', genre: null, order: base.order)), ['3']);
    expect(_ids((query: 'kite', genre: 'Techno', order: base.order)), ['2']);
  });

  test('orders, with equal names in the order of the likes', () {
    List<String> by(LikesOrder order) =>
        _ids((query: '', genre: null, order: order));
    expect(by(LikesOrder.recent), ['1', '2', '3', '4']);
    expect(by(LikesOrder.first), ['4', '3', '2', '1']);
    expect(by(LikesOrder.title), ['3', '2', '4', '1']);
    expect(by(LikesOrder.artist), ['4', '3', '2', '1']);
  });

  test('genres: common first, one per spelling, none without a name', () {
    expect(genresOf(_likes), ['techno', 'Ambient']);
  });

  test('the date of a like counts calendar days', () {
    final now = DateTime(2026, 12, 23, 0, 30);
    String on(DateTime at) => likedOn(at, now);
    expect(on(DateTime(2026, 12, 23, 0, 10)), 'today');
    expect(on(DateTime(2026, 12, 22, 23, 50)), 'yesterday');
    expect(on(DateTime(2026, 12, 20, 12)), '3 days ago');
    expect(on(DateTime(2026, 12, 16)), '16 Dec');
    expect(on(DateTime(2024, 3, 1)), '1 Mar 2024');
    // A server clock ahead of ours.
    expect(on(DateTime(2026, 12, 23, 1)), 'today');
  });

  test('lengths in words', () {
    expect(lengthInWords(const Duration(minutes: 112)), '1 hour 52 minutes');
    expect(lengthInWords(const Duration(hours: 2)), '2 hours');
    expect(lengthInWords(const Duration(minutes: 1)), '1 minute');
    expect(lengthInWords(const Duration(seconds: 10)), '0 minutes');
    expect(lengthInWords(const Duration(hours: 31, minutes: 20)), '31 hours');
  });
}
