import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/shell/page_frame.dart';
import '../../app/shell/up_next_section.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import '../../core/api/feeds.dart';
import '../../core/api/soundcloud_auth.dart';
import '../../shared/models/feed_post.dart';
import '../../shared/ui/ui.dart';
import '../../shared/widgets/logged_out_view.dart';
import '../home/home_recents.dart' show distinctTracks;
import '../home/widgets/loaded_section.dart';
import 'widgets/feed_post_card.dart';
import 'widgets/feed_rail.dart';

/// Which of the loaded posts the feed shows.
enum FeedTab {
  everything('Everything'),
  tracks('Tracks'),
  reposts('Reposts');

  const FeedTab(this.label);
  final String label;

  bool shows(FeedPost post) => switch (this) {
    everything => true,
    tracks => post.action == FeedAction.posted,
    reposts => post.action == FeedAction.reposted,
  };
}

/// Lasts until the app is closed.
class FeedTabController extends Notifier<FeedTab> {
  @override
  FeedTab build() => FeedTab.everything;
  void select(FeedTab tab) => state = tab;
}

final feedTabProvider = NotifierProvider<FeedTabController, FeedTab>(
  FeedTabController.new,
);

/// Posts and reposts of the people followed, newest first.
class FeedScreen extends ConsumerWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(
      authControllerProvider.select((auth) => auth.isAuthenticated),
    );
    if (!signedIn) {
      return const PageFrame(
        child: LoggedOutView(
          title: 'Hear from the people you follow',
          subtitle:
              'Sign in to see what they post and repost. '
              'You can also just listen.',
        ),
      );
    }
    return const PageFrame(
      rail: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [PostingMost(), FriendsAndArtists(), UpNextSection()],
      ),
      child: _Feed(),
    );
  }
}

class _Feed extends ConsumerWidget {
  const _Feed();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(feedTabProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            WaveShape.pagePad,
            10,
            WaveShape.pagePad,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Semantics(
                header: true,
                child: Text('Feed', style: context.type.title),
              ),
              WaveTabs(
                tabs: [for (final tab in FeedTab.values) tab.label],
                current: tab.index,
                onSelect: (index) => ref
                    .read(feedTabProvider.notifier)
                    .select(FeedTab.values[index]),
              ),
            ],
          ),
        ),
        Expanded(
          child: LoadedSection(
            value: ref.watch(feedProvider),
            failed: "Couldn't load your feed",
            onRetry: () => ref.invalidate(feedProvider),
            keep: (posts) => posts.isNotEmpty,
            skeleton: const _FeedSkeleton(),
            data: (posts) => WaveSwap(
              id: tab,
              child: _Posts(tab: tab, posts: posts),
            ),
          ),
        ),
      ],
    );
  }
}

const _listPadding = EdgeInsets.fromLTRB(
  WaveShape.pagePad,
  22,
  WaveShape.pagePad,
  40,
);

class _Posts extends ConsumerWidget {
  const _Posts({required this.tab, required this.posts});

  final FeedTab tab;
  final List<FeedPost> posts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (posts.isEmpty) {
      return EmptyState(
        icon: WaveIcons.feed,
        title: 'No posts yet from the people you follow.',
        actionLabel: 'Refresh',
        onAction: () => ref.invalidate(feedProvider),
      );
    }
    final visible = posts.where(tab.shows).toList();
    if (visible.isEmpty) {
      return EmptyState(
        icon: tab == FeedTab.reposts ? WaveIcons.repost : WaveIcons.music,
        title: tab == FeedTab.reposts
            ? 'No reposts among the latest posts.'
            : 'Only reposts among the latest posts.',
        actionLabel: 'Show everything',
        onAction: () =>
            ref.read(feedTabProvider.notifier).select(FeedTab.everything),
      );
    }
    final queue = distinctTracks(visible.map((post) => post.track));
    return ListView.separated(
      padding: _listPadding,
      itemCount: visible.length,
      separatorBuilder: (_, _) => const SizedBox(height: 22),
      itemBuilder: (_, i) => FeedPostCard(post: visible[i], queue: queue),
    );
  }
}

class _FeedSkeleton extends StatelessWidget {
  const _FeedSkeleton();

  @override
  Widget build(BuildContext context) => ListView.separated(
    padding: _listPadding,
    physics: const NeverScrollableScrollPhysics(),
    itemCount: 6,
    separatorBuilder: (_, _) => const SizedBox(height: 22),
    itemBuilder: (_, _) => const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Row(
          spacing: 9,
          children: [
            WaveSkeleton(height: 24, circle: true),
            WaveSkeleton(width: 190, height: 13),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 18,
          children: [
            WaveSkeleton(
              width: FeedPostCard.cover,
              height: FeedPostCard.cover,
              radius: WaveShape.radiusCover,
            ),
            Expanded(child: _BodySkeleton()),
          ],
        ),
      ],
    ),
  );
}

class _BodySkeleton extends StatelessWidget {
  const _BodySkeleton();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Row(
        spacing: 12,
        children: [
          WaveSkeleton(height: 42, circle: true),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              WaveSkeleton(width: 90, height: 12),
              WaveSkeleton(width: 210),
            ],
          ),
        ],
      ),
      const SizedBox(height: 8),
      const WaveSkeleton(height: 56),
      const SizedBox(height: 8),
      Row(
        spacing: 6,
        children: [
          for (var i = 0; i < 3; i++)
            const WaveSkeleton(
              width: 72,
              height: 34,
              radius: WaveShape.radiusControl,
            ),
        ],
      ),
    ],
  );
}
