import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_type.dart';
import '../../core/api/soundcloud_api.dart';
import '../../shared/format.dart';
import '../../shared/models/artist.dart';
import '../../shared/models/collection.dart';
import '../../shared/ui/ui.dart';
import '../../shared/view_mode.dart';
import '../../shared/widgets/collection_card.dart';
import '../../shared/widgets/cover_art.dart';
import '../../shared/widgets/track_row.dart';
import '../library/widgets/collection_line.dart';
import '../library/widgets/cover_tiles.dart';
import '../library/widgets/growing_slivers.dart';
import '../library/widgets/page_parts.dart';
import 'best_match.dart';
import 'best_match_card.dart';

enum SearchTab {
  all('All'),
  tracks('Tracks'),
  people('People'),
  playlists('Playlists'),
  albums('Albums');

  const SearchTab(this.label);
  final String label;

  int countIn(SearchResults results) => switch (this) {
    all =>
      results.tracks.length +
          results.artists.length +
          results.playlists.length +
          results.albums.length,
    tracks => results.tracks.length,
    people => results.artists.length,
    playlists => results.playlists.length,
    albums => results.albums.length,
  };
}

/// The best match and the first few results of every kind.
class SearchOverview extends StatelessWidget {
  const SearchOverview({
    super.key,
    required this.results,
    required this.query,
    required this.onSeeAll,
  });

  /// Five covers in a row beside the rail, whatever they are of.
  static const _minTile = 120.0;

  static const _tracks = 5;

  final SearchResults results;
  final String query;
  final ValueChanged<SearchTab> onSeeAll;

  Widget _section(SearchTab tab, Widget child, {double gap = 8}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: gap,
    children: [
      SectionHeader(
        title: tab.label,
        actionLabel: 'See all',
        onAction: () => onSeeAll(tab),
      ),
      child,
    ],
  );

  Widget _covers(SearchTab tab, List<Collection> items) => _section(
    tab,
    CoverLine(
      count: items.length,
      minTile: _minTile,
      builder: (_, i) => CollectionCard(item: items[i]),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final (:tracks, :artists, :playlists, :albums) = results;
    final match = bestMatchOf(results, query);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 22,
      children: [
        if (match != null)
          BestMatchCard(key: ValueKey(query), match: match, tracks: tracks),
        if (tracks.isNotEmpty)
          _section(
            SearchTab.tracks,
            gap: 6,
            Column(
              children: [
                for (final track in tracks.take(_tracks))
                  TrackRow(track: track, queue: tracks, showPlays: true),
              ],
            ),
          ),
        if (artists.isNotEmpty)
          _section(
            SearchTab.people,
            CoverLine(
              count: artists.length,
              minTile: _minTile,
              builder: (_, i) => CollectionCard(item: _asTile(artists[i])),
            ),
          ),
        if (playlists.isNotEmpty) _covers(SearchTab.playlists, playlists),
        if (albums.isNotEmpty) _covers(SearchTab.albums, albums),
      ],
    );
  }
}

Collection _asTile(Artist artist) => Collection(
  id: artist.id,
  title: artist.name,
  subtitle: '',
  kind: CollectionKind.station,
  target: CollectionTarget.artist,
  handle: artist.handle,
  coverUrl: artist.avatarUrl,
);

/// All results of one kind, as a sliver.
class SearchList extends ConsumerWidget {
  const SearchList({super.key, required this.results, required this.tab});

  final SearchResults results;
  final SearchTab tab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:tracks, :artists, :playlists, :albums) = results;
    return switch (tab) {
      SearchTab.people => SliverRows(
        itemExtent: _PersonRow.height,
        count: artists.length,
        builder: (_, i) => _PersonRow(artist: artists[i]),
      ),
      SearchTab.playlists => _collections(ref, playlists),
      SearchTab.albums => _collections(ref, albums),
      SearchTab.tracks || SearchTab.all => SliverRows(
        itemExtent: trackRowExtent(context),
        count: tracks.length,
        builder: (_, i) =>
            TrackRow(track: tracks[i], queue: tracks, showPlays: true),
      ),
    };
  }

  Widget _collections(WidgetRef ref, List<Collection> items) =>
      ref.watch(viewModeProvider) == ViewMode.tiles
      ? SliverCoverTiles(
          count: items.length,
          builder: (_, i) => CollectionCard(item: items[i]),
        )
      : SliverRows(
          itemExtent: CollectionLine.height,
          count: items.length,
          builder: (_, i) => CollectionLine(item: items[i]),
        );
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.artist});

  static const double height = CollectionLine.height;

  final Artist artist;

  @override
  Widget build(BuildContext context) => HoverRow(
    height: height,
    bleed: 8,
    padding: EdgeInsets.zero,
    onTap: () => context.push('/artist/${Uri.encodeComponent(artist.handle)}'),
    child: Row(
      spacing: 12,
      children: [
        CoverArt(
          seed: artist.coverSeed,
          imageUrl: artist.avatarUrl,
          size: 44,
          circular: true,
        ),
        Expanded(
          child: Row(
            spacing: 6,
            children: [
              Flexible(
                child: Text(
                  artist.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.bodyStrong,
                ),
              ),
              if (artist.verified) const VerifiedMark(),
            ],
          ),
        ),
        Text(
          '${Fmt.count(artist.followers)} followers',
          style: context.type.numbers,
        ),
      ],
    ),
  );
}

/// Nothing at all, or nothing of the kind of [tab].
class NothingFoundFor extends StatelessWidget {
  const NothingFoundFor({
    super.key,
    required this.query,
    required this.tab,
    required this.onSearch,
    required this.onShowAll,
  });

  final String query;
  final SearchTab tab;
  final VoidCallback onSearch;

  /// Null when the other tabs are empty as well.
  final VoidCallback? onShowAll;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: WaveIcons.search,
    title: onShowAll == null
        ? 'Nothing found for “$query”'
        : 'No ${tab.label.toLowerCase()} found for “$query”',
    subtitle: onShowAll == null ? 'Try fewer or other words.' : null,
    actionLabel: onShowAll == null ? 'Change the search' : 'Show all results',
    onAction: onShowAll ?? onSearch,
  );
}
