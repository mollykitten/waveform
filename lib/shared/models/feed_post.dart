import 'track.dart';

enum FeedAction { posted, reposted }

/// Запись в ленте подписок: кто-то выложил или репостнул трек.
class FeedPost {
  const FeedPost({
    required this.id,
    required this.actor,
    this.actorPermalink,
    required this.action,
    required this.timeAgo,
    required this.track,
    required this.tag,
    this.comments = 0,
  });

  final String id;
  final String actor;

  /// The slug of their page; the name is not one.
  final String? actorPermalink;
  final FeedAction action;
  final String timeAgo;
  final Track track;
  final String tag;
  final int comments;

  String get actionLabel =>
      action == FeedAction.reposted ? 'reposted a track' : 'posted a track';

  /// For the way to `/artist/:handle`.
  String get actorHandle => switch (actorPermalink) {
    final permalink? when permalink.isNotEmpty => permalink,
    _ => actor,
  };

  String get actorSeed => 'actor-$id';
}
