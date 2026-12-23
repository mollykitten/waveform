import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/shell/page_frame.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_shape.dart';
import '../../core/api/feeds.dart';
import '../../core/api/soundcloud_api.dart';
import '../../shared/models/collection.dart';
import '../../shared/models/track.dart';
import '../../shared/ui/ui.dart';
import '../../shared/widgets/collection_card.dart';
import '../../shared/widgets/track_row.dart';
import 'widgets/artist_header.dart';
import 'widgets/artist_rail.dart';
import 'widgets/reposts_tab.dart';

enum _Tab {
  all('All'),
  tracks('Tracks'),
  albums('Albums'),
  playlists('Playlists'),
  reposts('Reposts');

  const _Tab(this.label);

  final String label;
}

/// An artist: who they are, their tracks and releases.
class ArtistScreen extends ConsumerStatefulWidget {
  const ArtistScreen({super.key, required this.handle});

  final String handle;

  @override
  ConsumerState<ArtistScreen> createState() => _ArtistScreenState();
}

class _ArtistScreenState extends ConsumerState<ArtistScreen> {
  _Tab _tab = _Tab.all;

  /// Asked to try again, and no answer yet.
  bool _trying = false;

  void _open(_Tab tab) => setState(() => _tab = tab);

  @override
  void didUpdateWidget(ArtistScreen old) {
    super.didUpdateWidget(old);
    if (old.handle != widget.handle) {
      _tab = _Tab.all;
      _trying = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = artistProfileProvider(widget.handle);
    ref.listen(provider, (prev, next) {
      if (!_trying) return;
      if (next.hasValue || !identical(next.error, prev?.error)) {
        setState(() => _trying = false);
      }
    });
    final profile = ref.watch(provider);
    // Riverpod goes on trying by itself for half a minute, "loading" all along.
    if (profile.hasError && !profile.hasValue && !_trying) {
      return PageFrame(
        child: EmptyState(
          icon: WaveIcons.offline,
          title: "Couldn't load this artist",
          actionLabel: 'Try again',
          onAction: () {
            setState(() => _trying = true);
            ref.invalidate(provider);
          },
        ),
      );
    }
    final value = profile.value;
    return PageFrame(
      maxWidth: 1100,
      rail: value == null
          ? const SizedBox.shrink()
          : ArtistRail(profile: value, onReposts: () => _open(_Tab.reposts)),
      child: SingleChildScrollView(
        key: ValueKey(widget.handle),
        padding: const EdgeInsets.fromLTRB(
          WaveShape.pagePad,
          10,
          WaveShape.pagePad,
          40,
        ),
        child: WaveSwap(
          id: value != null,
          child: value == null ? const _PageSkeleton() : _page(context, value),
        ),
      ),
    );
  }

  Widget _page(BuildContext context, ArtistProfile profile) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 22,
    children: [
      ArtistHeader(profile: profile, tracks: _best(profile)),
      WaveTabs(
        tabs: [for (final tab in _Tab.values) tab.label],
        current: _tab.index,
        onSelect: (i) => _open(_Tab.values[i]),
      ),
      WaveSwap(id: _tab, child: _content(profile)),
    ],
  );

  /// The popular tracks, or the newest when SoundCloud does not tell them.
  List<Track> _best(ArtistProfile profile) =>
      profile.popular.isEmpty ? profile.tracks : profile.popular;

  Widget _content(ArtistProfile profile) => switch (_tab) {
    _Tab.all => _all(profile),
    _Tab.tracks =>
      profile.tracks.isEmpty
          ? const EmptyState(icon: WaveIcons.music, title: 'No tracks yet')
          : _Rows(tracks: profile.tracks),
    _Tab.albums =>
      profile.albums.isEmpty
          ? const EmptyState(icon: WaveIcons.album, title: 'No albums yet')
          : _Covers(items: profile.albums),
    _Tab.playlists =>
      profile.playlists.isEmpty
          ? const EmptyState(
              icon: WaveIcons.playlist,
              title: 'No playlists yet',
            )
          : _Covers(items: profile.playlists),
    _Tab.reposts => RepostsTab(
      key: ValueKey(profile.artist.id),
      userId: profile.artist.id,
    ),
  };

  Widget _all(ArtistProfile profile) {
    final best = _best(profile);
    if (best.isEmpty && profile.albums.isEmpty) {
      return const EmptyState(icon: WaveIcons.music, title: 'No tracks yet');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: WaveShape.sectionGap,
      children: [
        if (best.isNotEmpty)
          _Section(
            title: profile.popular.isEmpty ? 'Tracks' : 'Popular',
            onSeeAll: () => _open(_Tab.tracks),
            child: _Rows(tracks: best, limit: 5),
          ),
        if (profile.albums.isNotEmpty)
          _Section(
            title: 'Releases',
            onSeeAll: () => _open(_Tab.albums),
            child: _Covers(items: profile.albums.take(10).toList()),
          ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.onSeeAll,
    required this.child,
  });

  final String title;
  final VoidCallback onSeeAll;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionHeader(title: title, actionLabel: 'See all', onAction: onSeeAll),
      const SizedBox(height: WaveShape.headerGap),
      child,
    ],
  );
}

class _Rows extends StatelessWidget {
  const _Rows({required this.tracks, this.limit});

  final List<Track> tracks;

  /// How many are shown; all of them are played.
  final int? limit;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, track) in tracks.take(limit ?? tracks.length).indexed)
        TrackRow(
          key: ValueKey(track.id),
          track: track,
          queue: tracks,
          index: i + 1,
          showPlays: true,
        ),
    ],
  );
}

class _Covers extends StatelessWidget {
  const _Covers({required this.items});

  final List<Collection> items;

  @override
  Widget build(BuildContext context) => CoverGrid(
    children: [for (final item in items) CollectionCard(item: item)],
  );
}

class _PageSkeleton extends StatelessWidget {
  const _PageSkeleton();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 22,
    children: [
      Row(
        spacing: 26,
        children: [
          WaveSkeleton(height: 176, circle: true),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                WaveSkeleton(width: 240, height: 40),
                WaveSkeleton(width: 280),
                WaveSkeleton(width: 220, height: 36, radius: 18),
              ],
            ),
          ),
        ],
      ),
      WaveSkeleton(height: 32),
      RowsSkeleton(),
    ],
  );
}
