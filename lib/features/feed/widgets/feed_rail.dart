import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/shell/rail_section.dart';
import '../../../app/shell/shell_layout.dart';
import '../../../app/theme/wave_colors.dart';
import '../../../app/theme/wave_icons.dart';
import '../../../app/theme/wave_type.dart';
import '../../../core/api/feeds.dart';
import '../../../shared/models/feed_post.dart';
import '../../../shared/ui/ui.dart';
import '../../../shared/widgets/track_context_menu.dart';
import '../feed_people.dart';

void _openArtist(BuildContext context, String handle) =>
    context.push('/artist/${Uri.encodeComponent(handle)}');

/// Nothing to show yet: a first load, or one for another account. A refresh
/// leaves the old posts on screen.
bool _waiting(AsyncValue<List<FeedPost>> posts) =>
    posts.isLoading && (posts.isReloading || !posts.hasValue || posts.hasError);

/// Who posts most in the loaded feed, for the right column.
class PostingMost extends ConsumerWidget {
  const PostingMost({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final posts = ref.watch(feedProvider);
    if (_waiting(posts)) {
      return RailSection(
        title: 'Posting most',
        children: [
          for (var i = 0; i < 5; i++)
            const _RowSkeleton(height: 52, avatar: 40),
        ],
      );
    }
    return RailSection(
      title: 'Posting most',
      children: [
        for (final poster in postingMost(posts.asData?.value ?? const []))
          HoverRow(
            key: ValueKey(poster.handle),
            height: 52,
            semanticLabel: '${poster.name}, ${_posts(poster.posts)}',
            onTap: () => _openArtist(context, poster.handle),
            child: Row(
              spacing: 12,
              children: [
                WaveAvatar(name: poster.name, size: 40),
                Expanded(
                  child: Text(
                    poster.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.bodyStrong,
                  ),
                ),
                Text(_posts(poster.posts), style: context.type.numbers),
              ],
            ),
          ),
      ],
    );
  }

  String _posts(int count) => count == 1 ? '1 post' : '$count posts';
}

/// The latest posts and reposts in a line each, for the right column.
class FriendsAndArtists extends ConsumerWidget {
  const FriendsAndArtists({super.key, this.linksToFeed = false});

  /// Adds the way to the feed and says when it failed to load. The feed itself
  /// does both on its own page.
  final bool linksToFeed;

  static const _title = 'Friends and artists';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final posts = ref.watch(feedProvider);
    if (_waiting(posts)) {
      return RailSection(
        title: _title,
        children: [
          for (var i = 0; i < 4; i++)
            const _RowSkeleton(height: 52, avatar: 30),
        ],
      );
    }
    if (posts.hasError) {
      return RailSection(
        title: _title,
        children: [
          if (linksToFeed)
            EmptyState(
              icon: WaveIcons.warning,
              title: "Couldn't load your feed",
              actionLabel: 'Try again',
              onAction: () => ref.invalidate(feedProvider),
            ),
        ],
      );
    }
    return RailSection(
      title: _title,
      actionLabel: linksToFeed ? 'Feed' : null,
      onAction: linksToFeed ? () => context.go('/feed') : null,
      children: [
        for (final post in latestActivity(posts.asData?.value ?? const []))
          _Activity(post: post),
      ],
    );
  }
}

/// "Marta reposted Soft Machines, 2 hours ago". The row opens the track, the
/// picture the person.
class _Activity extends ConsumerWidget {
  const _Activity({required this.post});

  final FeedPost post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = context.type.small;
    return HoverRow(
      height: null,
      padding: const EdgeInsets.all(ShellLayout.rowInset),
      onTap: () => context.push('/track/${post.track.id}'),
      onSecondaryTap: (position) => showTrackContextMenu(
        context: context,
        ref: ref,
        track: post.track,
        queue: null,
        globalPosition: position,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 11,
        children: [
          WavePressable(
            onTap: () => _openArtist(context, post.actorHandle),
            label: 'Open ${post.actor}',
            radius: 15,
            builder: (_, _) => WaveAvatar(name: post.actor, size: 30),
          ),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: post.actor,
                    style: context.type.bodyStrong.copyWith(
                      fontSize: style.fontSize,
                      height: style.height,
                      color: context.colors.textHi,
                    ),
                  ),
                  TextSpan(
                    text:
                        ' ${post.action.name} ${post.track.title}'
                        '${post.timeAgo.isEmpty ? '' : ', ${post.timeAgo}'}',
                  ),
                ],
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}

class _RowSkeleton extends StatelessWidget {
  const _RowSkeleton({required this.height, required this.avatar});

  final double height;
  final double avatar;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: ShellLayout.rowInset),
      child: Row(
        spacing: 12,
        children: [
          WaveSkeleton(height: avatar, circle: true),
          const WaveSkeleton(width: 150, height: 13),
        ],
      ),
    ),
  );
}
