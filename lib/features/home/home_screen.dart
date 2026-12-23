import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/shell/page_frame.dart';
import '../../app/shell/up_next_section.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_shape.dart';
import '../../core/api/feeds.dart';
import '../../core/api/soundcloud_api.dart';
import '../../core/api/soundcloud_auth.dart';
import '../../shared/models/collection.dart';
import '../../shared/models/track.dart';
import '../../shared/ui/ui.dart';
import '../../shared/widgets/collection_card.dart';
import '../../shared/widgets/logged_out_view.dart';
import '../../shared/widgets/track_context_menu.dart';
import '../feed/widgets/feed_rail.dart';
import '../library/history_providers.dart';
import '../omnibox/omnibox_providers.dart';
import '../player/player_controller.dart';
import 'home_recents.dart';
import 'widgets/grid_section.dart';
import 'widgets/loaded_section.dart';
import 'widgets/quick_link.dart';
import 'widgets/wave_tile.dart';

/// Where to go on from: My wave, what was played last, news from the people
/// followed and the shelves of SoundCloud. Signed out it is an invitation.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(
      authControllerProvider.select((auth) => auth.isAuthenticated),
    );
    if (!signedIn) return const PageFrame(child: LoggedOutView());
    return const PageFrame(
      rail: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [UpNextSection(), FriendsAndArtists(linksToFeed: true)],
      ),
      child: _Home(),
    );
  }
}

const _gap = SizedBox(height: WaveShape.sectionGap);

int _recentRows(int columns) => columns == 1 ? 6 : 4;

class _Home extends ConsumerWidget {
  const _Home();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(libraryProvider);
    final home = ref.watch(homeProvider);
    final (fresh, failed) = ref.watch(
      historyProvider.select((h) => (h.tracks, h.error != null)),
    );
    // With SoundCloud's part missing, what the library read still counts.
    final history = failed
        ? distinctTracks([...fresh, ...?library.asData?.value.history])
        : fresh;
    LibraryData recent(LibraryData data) => withHistory(data, history);
    void retryLibrary() {
      ref.invalidate(libraryProvider);
      ref.read(historyProvider.notifier).refresh();
    }

    void retryHome() => ref.invalidate(homeProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        WaveShape.pagePad,
        10,
        WaveShape.pagePad,
        40 - WaveShape.sectionGap,
      ),
      children: [
        _Top(library: library, history: history),
        _gap,
        LoadedSection(
          value: home,
          failed: "Couldn't load what SoundCloud suggests",
          onRetry: retryHome,
          skeleton: const _Padded(CoversSkeleton()),
          data: (data) => _News(tracks: distinctTracks(data.stream)),
        ),
        LoadedSection(
          value: library,
          failed: "Couldn't load your library",
          onRetry: retryLibrary,
          skeleton: const Column(
            children: [
              _Padded(TracksSkeleton(rows: _recentRows)),
              _Padded(CoversSkeleton(minWidth: 112, round: true)),
            ],
          ),
          data: (data) => _FromLibrary(data: recent(data)),
        ),
        if (_nothing(
          library.asData == null ? null : recent(library.asData!.value),
          home.asData?.value,
        ))
          EmptyState(
            icon: WaveIcons.music,
            title: 'What you play and who you follow show up here',
            actionLabel: 'Find music',
            onAction: ref.read(omniboxOpenProvider.notifier).open,
          ),
        // The failure of these is already said above.
        if (home.asData?.value case final data?)
          for (final shelf in data.shelves)
            if (shelf.items.isNotEmpty)
              _Padded(ShelfSection(title: shelf.title, items: shelf.items)),
      ],
    );
  }
}

/// Whether a new account has nothing but My wave yet.
bool _nothing(LibraryData? library, HomeData? home) =>
    library != null &&
    home != null &&
    library.following.isEmpty &&
    library.history.isEmpty &&
    homeRecents(library).links.isEmpty &&
    home.stream.isEmpty &&
    home.shelves.every((shelf) => shelf.items.isEmpty);

/// A section with the gap below it, so that a hidden one leaves no hole.
class _Padded extends StatelessWidget {
  const _Padded(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: WaveShape.sectionGap),
    child: child,
  );
}

/// My wave and up to six recent tracks beside it.
class _Top extends StatelessWidget {
  const _Top({required this.library, required this.history});

  static const double _linkGap = 10;

  final AsyncValue<LibraryData> library;
  final List<Track> history;

  @override
  Widget build(BuildContext context) {
    final scale = math.max(
      1.0,
      MediaQuery.textScalerOf(context).scale(14) / 14,
    );
    final link = 64 * scale;
    final height = link * 3 + _linkGap * 2;
    final value = library.asData?.value;
    final data = value == null ? null : withHistory(value, history);
    final loading = library.isLoading && value == null;
    final links = data == null ? const <Collection>[] : homeRecents(data).links;
    // The tile keeps its place in the row, and with it what it is doing.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: WaveShape.tileGap,
      children: [
        Expanded(child: WaveTile(height: height)),
        if (links.isNotEmpty || loading)
          Expanded(
            child: WaveSwap(
              id: loading,
              child: _Links(
                height: link,
                gap: _linkGap,
                children: loading
                    ? List.filled(
                        6,
                        WaveSkeleton(
                          height: link,
                          radius: WaveShape.radiusControl,
                        ),
                      )
                    : _links(links, data!.history, link),
              ),
            ),
          ),
      ],
    );
  }

  List<Widget> _links(
    List<Collection> links,
    List<Track> history,
    double height,
  ) {
    final queue = distinctTracks(history);
    final known = {for (final track in queue) track.id: track};
    return [
      for (final item in links)
        QuickLink(
          key: ValueKey(item.id),
          item: item,
          height: height,
          track: known[item.id],
          queue: queue,
        ),
    ];
  }
}

/// Three rows: one column while that is enough, then two.
class _Links extends StatelessWidget {
  const _Links({
    required this.height,
    required this.gap,
    required this.children,
  });

  final double height;
  final double gap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final columns = children.length > 3 ? 2 : 1;
    return Column(
      spacing: gap,
      children: [
        for (var from = 0; from < children.length; from += columns)
          Row(
            spacing: gap,
            children: [
              for (var i = from; i < from + columns; i++)
                Expanded(
                  child: i < children.length ? children[i] : const SizedBox(),
                ),
            ],
          ),
      ],
    );
  }
}

/// The newest tracks of the stream.
class _News extends ConsumerWidget {
  const _News({required this.tracks});

  final List<Track> tracks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (tracks.isEmpty) return const SizedBox.shrink();
    final (current, playing) = ref.watch(
      playerControllerProvider.select((p) => (p.track?.id, p.isPlaying)),
    );
    final player = ref.read(playerControllerProvider.notifier);
    return _Padded(
      GridSection.covers(
        title: 'New from people you follow',
        count: tracks.length,
        onSeeAll: () => context.go('/feed'),
        itemBuilder: (context, i) {
          final track = tracks[i];
          return CollectionCard(
            key: ValueKey(track.id),
            item: Collection(
              id: track.id,
              title: track.title,
              subtitle: track.artist,
              kind: CollectionKind.playlist,
              target: CollectionTarget.track,
              coverUrl: track.coverUrl,
            ),
            playing: playing && current == track.id,
            onPlay: () => current == track.id
                ? player.toggle()
                : player.play(track, queue: tracks),
            onSecondaryTap: (position) => showTrackContextMenu(
              context: context,
              ref: ref,
              track: track,
              queue: tracks,
              globalPosition: position,
            ),
          );
        },
      ),
    );
  }
}

class _FromLibrary extends StatelessWidget {
  const _FromLibrary({required this.data});

  final LibraryData data;

  @override
  Widget build(BuildContext context) {
    final rows = homeRecents(data).rows;
    return Column(
      children: [
        if (rows.isNotEmpty)
          _Padded(
            TracksSection(
              title: 'Recently played',
              tracks: rows,
              rows: _recentRows,
              onSeeAll: () => context.go('/library?tab=history'),
            ),
          ),
        if (data.following.isNotEmpty)
          _Padded(
            ShelfSection(
              title: 'Artists you follow',
              minWidth: 112,
              onSeeAll: () => context.go('/library?tab=following'),
              items: [for (final artist in data.following) _named(artist)],
            ),
          ),
      ],
    );
  }

  /// The heading already says that they are followed.
  Collection _named(Collection artist) => Collection(
    id: artist.id,
    title: artist.title,
    subtitle: '',
    kind: artist.kind,
    coverUrl: artist.coverUrl,
    target: artist.target,
    handle: artist.handle,
    circular: true,
  );
}
