import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/features/feed/feed_people.dart';

import '../home/home_support.dart';

void main() {
  test('counts posts and reposts together, most first', () {
    final most = postingMost([
      entry(songs[2]),
      entry(songs[1], by: 'Jun Arai'),
      entry(songs[9]),
      entry(songs[3], by: 'Jun Arai'),
    ]);

    expect(most.map((poster) => (poster.name, poster.posts)), [
      ('Jun Arai', 3),
      ('Ines Okafor', 1),
    ]);
  });

  test('a tie goes to whoever was active last', () {
    final feed = [
      entry(songs[3], by: 'b'),
      entry(songs[2], by: 'a'),
      entry(songs[1], by: 'c'),
    ];

    expect(postingMost(feed).map((poster) => poster.name), ['b', 'a', 'c']);
  });

  test('keeps five people and leaves out nameless entries', () {
    final feed = [
      entry(songs.first, by: ''),
      for (final name in ['a', 'b', 'c', 'd', 'e', 'f'])
        entry(songs.first, by: name),
    ];

    expect(postingMost(feed).map((poster) => poster.name).join(), 'abcde');
    expect(latestActivity(feed).map((post) => post.actor).join(), 'abcde');
    expect(postingMost(const []), isEmpty);
    expect(latestActivity(const []), isEmpty);
  });

  test('takes the handle from a post of their own, wherever it is', () {
    final feed = [entry(songs[1], by: 'Jun Arai'), entry(songs[9])];

    expect(postingMost(feed).single.handle, 'handle-jun-arai');
    expect(postingMost([feed.first]).single.handle, 'Jun Arai');
  });

  test('the activity names each person and track once', () {
    final feed = [
      entry(songs[1], by: 'a'),
      entry(songs[1], by: 'a', when: 'yesterday'),
      entry(songs[1], by: 'b'),
      entry(songs[2], by: 'a'),
    ];

    expect(latestActivity(feed), [feed[0], feed[2], feed[3]]);
  });
}
