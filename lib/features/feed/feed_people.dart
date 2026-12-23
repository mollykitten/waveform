import '../../shared/models/feed_post.dart';

/// Someone in the loaded feed and how many of its entries are theirs.
typedef Poster = ({String name, String handle, int posts});

/// Who fills the loaded [posts] most, reposts included. A tie goes to whoever
/// was active last, as the feed is newest first.
List<Poster> postingMost(List<FeedPost> posts, {int limit = 5}) {
  final counts = <String, int>{};
  final names = <String, String>{};
  for (final post in posts) {
    if (post.actor.isEmpty) continue;
    counts.update(post.actorHandle, (count) => count + 1, ifAbsent: () => 1);
    names.putIfAbsent(post.actorHandle, () => post.actor);
  }
  final order = counts.keys.toList();
  final ranked = [...order]
    ..sort((a, b) {
      final byCount = counts[b]!.compareTo(counts[a]!);
      return byCount != 0
          ? byCount
          : order.indexOf(a).compareTo(order.indexOf(b));
    });
  return [
    for (final handle in ranked.take(limit))
      (name: names[handle]!, handle: handle, posts: counts[handle]!),
  ];
}

/// The newest entries, each person and track once.
List<FeedPost> latestActivity(List<FeedPost> posts, {int limit = 5}) {
  final seen = <(String, String)>{};
  return [
    for (final post in posts)
      if (post.actor.isNotEmpty && seen.add((post.actorHandle, post.track.id)))
        post,
  ].take(limit).toList();
}
