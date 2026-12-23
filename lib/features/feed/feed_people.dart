import '../../shared/models/feed_post.dart';

/// Someone in the loaded feed and how many of its entries are theirs.
typedef Poster = ({String name, String handle, int posts});

/// Who fills the loaded [posts] most, reposts included. A tie goes to whoever
/// was active last, as the feed is newest first.
List<Poster> postingMost(List<FeedPost> posts, {int limit = 5}) {
  final counts = <String, int>{};
  final handles = <String, String>{};
  for (final post in posts) {
    if (post.actor.isEmpty) continue;
    counts.update(post.actor, (count) => count + 1, ifAbsent: () => 1);
    final handle = actorHandle(post);
    // A repost only knows the name, a post of their own the real handle.
    if (handle != post.actor) handles[post.actor] = handle;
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
    for (final name in ranked.take(limit))
      (name: name, handle: handles[name] ?? name, posts: counts[name]!),
  ];
}

/// The newest entries, each person and track once.
List<FeedPost> latestActivity(List<FeedPost> posts, {int limit = 5}) {
  final seen = <(String, String)>{};
  return [
    for (final post in posts)
      if (post.actor.isNotEmpty && seen.add((post.actor, post.track.id))) post,
  ].take(limit).toList();
}

/// Where the page of the person behind [post] is. The feed gives no handle for
/// them, so it is known only when they posted a track of their own.
String actorHandle(FeedPost post) =>
    post.action == FeedAction.posted && post.actor == post.track.artist
    ? post.track.artistHandle
    : post.actor;
