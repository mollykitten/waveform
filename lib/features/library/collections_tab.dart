import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_shape.dart';
import '../../core/api/feeds.dart';
import '../../core/api/soundcloud_api.dart';
import '../../shared/models/collection.dart';
import '../../shared/ui/ui.dart';
import '../../shared/view_mode.dart';
import '../../shared/widgets/collection_card.dart';
import '../../shared/widgets/track_row.dart';
import 'library_tab.dart';
import 'likes_query.dart';
import 'widgets/collection_line.dart';
import 'widgets/cover_tiles.dart';
import 'widgets/filter_bar.dart';
import 'widgets/growing_slivers.dart';
import 'widgets/page_parts.dart';
import 'widgets/row_skeleton.dart';

/// The heading of any tab but the likes.
class CollectionsHeading extends ConsumerWidget {
  const CollectionsHeading({super.key, required this.tab});

  final LibraryTab tab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = _fresh(ref.watch(libraryProvider));
    final followed = _fresh(ref.watch(railProvider))?.me?.followingsCount ?? 0;
    return PageHeading(
      title: tab.label,
      subtitle: switch (tab) {
        // The library holds the newest ones only, the account knows them all.
        LibraryTab.following =>
          followed > 0 ? countOf(followed, 'artist') : null,
        LibraryTab.history => 'What you played last',
        _ => library == null ? null : _count(library),
      },
    );
  }

  /// While another account loads, or fails to, [AsyncValue.value] still holds
  /// what the last one had.
  T? _fresh<T>(AsyncValue<T> answer) =>
      answer.isReloading || answer.hasError ? null : answer.value;

  String? _count(LibraryData library) {
    if (tab == LibraryTab.albums) {
      return library.albums.isEmpty
          ? null
          : countOf(library.albums.length, 'album');
    }
    final own = library.playlists.length;
    final all = own + library.likedPlaylists.length;
    if (all == 0) return null;
    return own == all
        ? countOf(all, 'playlist')
        : '${countOf(all, 'playlist')}, $own made by you';
  }
}

/// Playlists, albums, artists or the history, as slivers of the library page.
class CollectionsTab extends ConsumerStatefulWidget {
  const CollectionsTab({super.key, required this.tab});

  final LibraryTab tab;

  @override
  ConsumerState<CollectionsTab> createState() => _CollectionsTabState();
}

class _CollectionsTabState extends ConsumerState<CollectionsTab> {
  final _query = TextEditingController();

  LibraryTab get _tab => widget.tab;
  bool get _isHistory => _tab == LibraryTab.history;

  @override
  void didUpdateWidget(CollectionsTab old) {
    super.didUpdateWidget(old);
    // A filter for playlists means nothing among artists.
    if (old.tab != widget.tab) _query.clear();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _clear() => setState(_query.clear);

  bool _matches(Collection item) {
    final query = _query.text.trim().toLowerCase();
    return item.title.toLowerCase().contains(query) ||
        item.subtitle.toLowerCase().contains(query);
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(libraryProvider);
    // After a change of account the old value is somebody else's.
    final stale = library.isReloading || library.hasError;
    final data = stale ? null : library.value;
    final waiting = data == null && !library.hasError;
    return SliverSwap(
      id: (_tab, data != null, waiting),
      sliver: data != null
          ? _content(data)
          : waiting
          ? _skeleton()
          : SliverToBoxAdapter(
              child: LoadFailed(
                title: "Couldn't load your library",
                state: library,
                onRetry: () => ref.invalidate(libraryProvider),
              ),
            ),
    );
  }

  Widget _skeleton() {
    if (_isHistory) {
      return const SliverToBoxAdapter(child: RowSkeletons(count: 8));
    }
    final round = _tab == LibraryTab.following;
    return ref.watch(viewModeProvider) == ViewMode.tiles
        ? SliverCoverTiles(
            count: 12,
            builder: (_, _) => TileSkeleton(round: round),
          )
        : SliverToBoxAdapter(
            child: RowSkeletons(
              count: 8,
              lead: false,
              cover: 44,
              round: round,
              height: CollectionLine.height,
            ),
          );
  }

  Widget _content(LibraryData library) {
    if (_isHistory) return _history(library);
    final sections = switch (_tab) {
      LibraryTab.playlists => [
        (title: 'Made by you', items: _withCounts(library.playlists)),
        (title: 'Liked playlists', items: library.likedPlaylists),
      ],
      LibraryTab.albums => [(title: null, items: library.albums)],
      _ => [(title: null, items: _named(library.following))],
    };
    if (sections.every((section) => section.items.isEmpty)) return _nothing();
    final shown = [
      for (final (:title, :items) in sections)
        (title: title, items: items.where(_matches).toList()),
    ].where((section) => section.items.isNotEmpty).toList();
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(child: _bar(const [ViewButton()])),
        if (shown.isEmpty) _notFound(),
        for (final (index, section) in shown.indexed) ...[
          if (section.title case final title?)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(
                  top: index == 0 ? 0 : WaveShape.sectionGap,
                  bottom: WaveShape.headerGap,
                ),
                child: SectionHeader(title: title),
              ),
            ),
          _items(section.items),
        ],
      ],
    );
  }

  Widget _items(List<Collection> items) =>
      ref.watch(viewModeProvider) == ViewMode.tiles
      ? SliverCoverTiles(
          count: items.length,
          builder: (_, i) =>
              CollectionCard(key: ValueKey(items[i].id), item: items[i]),
        )
      : SliverRows(
          itemExtent: CollectionLine.height,
          count: items.length,
          builder: (_, i) =>
              CollectionLine(key: ValueKey(items[i].id), item: items[i]),
        );

  Widget _history(LibraryData library) {
    if (library.history.isEmpty) return _nothing();
    final tracks = [
      for (final track in library.history)
        if (trackMatches(track, _query.text)) track,
    ];
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(child: _bar(const [])),
        if (tracks.isEmpty)
          _notFound()
        else
          SliverRows(
            itemExtent: trackRowExtent(context),
            count: tracks.length,
            builder: (_, i) =>
                TrackRow(track: tracks[i], queue: tracks, showPlays: true),
          ),
      ],
    );
  }

  Widget _bar(List<Widget> trailing) => FilterBar(
    controller: _query,
    hint: 'Filter ${_tab.label.toLowerCase()}',
    onChanged: (_) => setState(() {}),
    trailing: trailing,
  );

  Widget _notFound() => SliverToBoxAdapter(
    child: NothingFound(query: _query.text.trim(), onClear: _clear),
  );

  Widget _nothing() {
    final (icon, title, subtitle) = switch (_tab) {
      LibraryTab.playlists => (
        WaveIcons.playlist,
        'No playlists yet',
        'Playlists you make or like on SoundCloud appear here.',
      ),
      LibraryTab.albums => (
        WaveIcons.album,
        'No albums yet',
        'Albums you like are kept here.',
      ),
      LibraryTab.following => (
        WaveIcons.users,
        'You follow no one yet',
        'Follow artists to find them here.',
      ),
      _ => (
        WaveIcons.history,
        'No history yet',
        'Tracks you play appear here.',
      ),
    };
    return SliverToBoxAdapter(
      child: EmptyState(
        icon: icon,
        title: title,
        subtitle: subtitle,
        actionLabel: 'Go explore',
        onAction: () => context.go('/'),
      ),
    );
  }
}

/// Your own name under each of your playlists says nothing: the number of
/// tracks does.
List<Collection> _withCounts(List<Collection> own) => [
  for (final item in own)
    item.trackCount > 0
        ? _under(item, countOf(item.trackCount, 'track'))
        : item,
];

/// The library writes "following" under every artist.
List<Collection> _named(List<Collection> artists) => [
  for (final item in artists)
    item.subtitle == 'following' ? _under(item, '') : item,
];

/// [item] with another line under its title. Its track count is left out: a
/// list row would say it twice.
Collection _under(Collection item, String subtitle) => Collection(
  id: item.id,
  title: item.title,
  subtitle: subtitle,
  kind: item.kind,
  mixLabel: item.mixLabel,
  wordmark: item.wordmark,
  coverUrl: item.coverUrl,
  target: item.target,
  handle: item.handle,
  circular: item.isCircular,
);
