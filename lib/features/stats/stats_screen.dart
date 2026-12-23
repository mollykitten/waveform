import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/shell/page_frame.dart';
import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import '../../core/api/soundcloud_auth.dart';
import '../../core/api/stats.dart';
import '../../shared/ui/ui.dart';
import '../library/widgets/page_parts.dart';
import 'listening_heatmap_view.dart';
import 'wave_source_summary.dart';

/// `/stats`: what the last plays of the account add up to.
class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(
      authControllerProvider.select((auth) => auth.isAuthenticated),
    );
    return PageFrame(
      child: signedIn
          ? _loaded(context, ref)
          : const SignedOut(
              icon: WaveIcons.stats,
              title: 'Sign in to see what you listen to',
            ),
    );
  }

  Widget _loaded(BuildContext context, WidgetRef ref) {
    final loading = ref.watch(statsProvider);
    // After a change of account the old value is somebody else's.
    final stale = loading.isReloading || loading.hasError;
    final stats = stale ? null : loading.value;
    if (stats == null) {
      return loading.hasError
          ? LoadFailed(
              title: "Couldn't load your listening",
              loading: loading.isLoading,
              onRetry: () => ref.invalidate(statsProvider),
            )
          : const _Page(subtitle: null, children: [_Skeleton()]);
    }
    if (stats.isEmpty) {
      return EmptyState(
        icon: WaveIcons.stats,
        title: 'Nothing played yet',
        subtitle: 'Play some tracks and see here what they add up to.',
        actionLabel: 'Go explore',
        onAction: () => context.go('/'),
      );
    }
    return _Page(
      subtitle: stats.capped
          ? 'Your last ${stats.totalPlays} plays, the most this page looks at'
          : 'Your last ${countOf(stats.totalPlays, 'play')} on SoundCloud',
      children: [
        if (stats.partial)
          StatusLine(
            text: 'Some plays could not be loaded, so the numbers are low.',
            onRetry: () => ref.invalidate(statsProvider),
          ),
        _Totals(stats: stats),
        _Section(
          title: 'When you listen',
          child: ListeningHeatmapView(
            heatmap: stats.heatmap,
            sampled: stats.totalPlays,
          ),
        ),
        _Columns(
          left: _Section(
            title: 'Top artists',
            child: _TopArtists(artists: stats.topArtists),
          ),
          right: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 26,
            children: [
              if (stats.topGenres.isNotEmpty)
                _Section(
                  title: 'Genres',
                  child: _Genres(genres: stats.topGenres),
                ),
              const WaveSourceSummary(),
            ],
          ),
        ),
      ],
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({required this.subtitle, required this.children});

  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(
      WaveShape.pagePad,
      pageTop,
      WaveShape.pagePad,
      pageBottom,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 26,
      children: [
        PageHeading(title: 'Your listening', subtitle: subtitle),
        ...children,
      ],
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: WaveShape.headerGap,
    children: [
      SectionHeader(title: title),
      child,
    ],
  );
}

/// Two columns, or one under the other where there is no room.
class _Columns extends StatelessWidget {
  const _Columns({required this.left, required this.right});

  static const double _gap = 40;
  static const double _minWidth = 340;

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) =>
        constraints.maxWidth < _minWidth * 2 + _gap
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 26,
            children: [left, right],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: _gap,
            children: [
              Expanded(child: left),
              Expanded(child: right),
            ],
          ),
  );
}

class _Totals extends StatelessWidget {
  const _Totals({required this.stats});

  final ListeningStats stats;

  /// Lengths of the tracks: how much of each was heard is not known.
  String _hours(Duration length) {
    final hours = length.inMinutes / 60;
    return hours >= 10 ? '${hours.round()} h' : '${hours.toStringAsFixed(1)} h';
  }

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 20,
    children: [
      for (final (number, label) in [
        ('${stats.totalPlays}', 'plays'),
        (_hours(stats.totalTrackLength), 'length of these tracks'),
        ('${stats.uniqueTracks}', 'different tracks'),
        ('${stats.uniqueArtists}', 'artists'),
      ])
        Expanded(
          child: MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(number, style: context.type.display),
                ),
                Text(label, style: context.type.small),
              ],
            ),
          ),
        ),
    ],
  );
}

class _TopArtists extends StatelessWidget {
  const _TopArtists({required this.artists});

  final List<({String name, int count})> artists;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (:name, :count) in artists)
        MergeSemantics(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              spacing: 12,
              children: [
                WaveAvatar(name: name, size: 36),
                SizedBox(
                  width: 112,
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.bodyStrong,
                  ),
                ),
                Expanded(child: _Bar(share: count / artists.first.count)),
                SizedBox(
                  width: 64,
                  child: Text(
                    countOf(count, 'play'),
                    textAlign: TextAlign.end,
                    style: context.type.numbers,
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

class _Bar extends StatelessWidget {
  const _Bar({required this.share});

  final double share;

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    alignment: Alignment.centerLeft,
    widthFactor: share.clamp(0, 1),
    child: Container(
      height: 8,
      decoration: BoxDecoration(
        color: context.colors.wave,
        borderRadius: BorderRadius.circular(2),
      ),
    ),
  );
}

class _Genres extends StatelessWidget {
  const _Genres({required this.genres});

  final List<({String genre, int count})> genres;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (:genre, :count) in genres)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: context.colors.surface,
            borderRadius: BorderRadius.circular(WaveShape.radiusCover),
          ),
          child: Text.rich(
            TextSpan(
              text: genre,
              style: context.type.bodyStrong,
              children: [
                TextSpan(text: '  $count', style: context.type.numbers),
              ],
            ),
          ),
        ),
    ],
  );
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 26,
    children: [
      Row(
        spacing: 20,
        children: [
          for (var i = 0; i < 4; i++)
            const Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: WaveSkeleton(width: 110, height: 56),
              ),
            ),
        ],
      ),
      const WaveSkeleton(height: 280, radius: WaveShape.radiusCover),
      const WaveSkeleton(height: 240, radius: WaveShape.radiusCover),
    ],
  );
}
