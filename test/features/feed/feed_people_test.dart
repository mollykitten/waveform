import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/features/feed/feed_people.dart';
import 'package:waveform_app/shared/models/feed_post.dart';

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

  test('knows the page of someone who only reposted', () {
    final most = postingMost([entry(songs[1], by: 'Jun Arai')]);

    expect(most.single.handle, 'handle-jun-arai');
  });

  test('two people of one name are not counted as one', () {
    FeedPost by(String handle) => FeedPost(
      id: handle,
      actor: 'Alex',
      actorPermalink: handle,
      action: FeedAction.reposted,
      timeAgo: '',
      track: songs[1],
      tag: '',
    );
    final feed = [by('alex-1'), by('alex-2'), by('alex-1')];

    expect(postingMost(feed).map((poster) => (poster.handle, poster.posts)), [
      ('alex-1', 2),
      ('alex-2', 1),
    ]);
    expect(latestActivity(feed), [feed[0], feed[1]]);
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
