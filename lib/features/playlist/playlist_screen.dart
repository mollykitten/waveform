import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/shell/page_frame.dart';
import '../../app/shell/up_next_section.dart';
import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import '../../core/api/feeds.dart';
import '../../core/api/soundcloud_api.dart';
import '../../shared/models/collection.dart';
import '../../shared/models/track.dart';
import '../../shared/ui/ui.dart';
import '../../shared/widgets/cover_art.dart';
import '../../shared/widgets/cover_hero.dart';
import '../../shared/widgets/track_row.dart';
import '../library/widgets/growing_slivers.dart';
import '../library/widgets/page_parts.dart';
import '../library/widgets/row_skeleton.dart';
import '../player/player_controller.dart';
import '../library/play_shuffled.dart';
import 'playlist_providers.dart';
import 'would_fit_section.dart';

/// `/playlist/:id`: a playlist or an album and its tracks.
class PlaylistScreen extends ConsumerWidget {
  const PlaylistScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(playlistProvider(id));
    final data = detail.value;
    return PageFrame(
      rail: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const UpNextSection(),
          WouldFitSection(id: id),
        ],
      ),
      child: data == null && detail.hasError
          ? LoadFailed(
              title: "Couldn't load this playlist",
              loading: detail.isLoading,
              onRetry: () => ref.invalidate(playlistProvider(id)),
            )
          : _Page(id: id, detail: data),
    );
  }
}

class _Page extends ConsumerWidget {
  const _Page({required this.id, required this.detail});

  final String id;

  /// Null while it loads: the cover is there already, as it may be flying in.
  final PlaylistDetail? detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = this.detail;
    final whole = detail == null ? null : ref.watch(playlistTracksProvider(id));
    final tracks = whole?.value ?? detail?.tracks ?? const <Track>[];
    // An empty answer is not "still coming".
    final incomplete = whole != null && !whole.hasValue;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            WaveShape.pagePad,
            pageTop,
            WaveShape.pagePad,
            pageBottom,
          ),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(
                child: _Header(
                  id: id,
                  playlist: detail?.playlist,
                  tracks: tracks,
                  complete: !incomplete,
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 20)),
              SliverSwap(
                id: detail == null,
                sliver: detail == null
                    ? const SliverToBoxAdapter(child: RowSkeletons(count: 10))
                    : tracks.isEmpty && !incomplete
                    ? SliverToBoxAdapter(child: _empty(context))
                    : SliverRows(
                        itemExtent: trackRowExtent(context),
                        count: tracks.length,
                        builder: (_, i) => TrackRow(
                          key: ValueKey((tracks[i].id, i)),
                          track: tracks[i],
                          queue: tracks,
                          index: i + 1,
                        ),
                      ),
              ),
              if (incomplete)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: whole.isLoading
                        ? const StatusLine(text: 'Loading the other tracks')
                        : StatusLine(
                            text: "Couldn't load the other tracks.",
                            onRetry: () =>
                                ref.invalidate(playlistTracksProvider(id)),
                          ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _empty(BuildContext context) => EmptyState(
    icon: WaveIcons.playlist,
    title: 'No tracks to play here',
    subtitle: 'SoundCloud gives no tracks for this playlist.',
    actionLabel: 'Go explore',
    onAction: () => context.go('/'),
  );
}

class _Header extends ConsumerWidget {
  const _Header({
    required this.id,
    required this.playlist,
    required this.tracks,
    required this.complete,
  });

  final String id;
  final Collection? playlist;
  final List<Track> tracks;

  /// Whether [tracks] are all there is.
  final bool complete;

  String _origin(Collection playlist, String? me) {
    final kind = switch (playlist.kind) {
      CollectionKind.album => 'Album',
      CollectionKind.station => 'Station',
      CollectionKind.mix || CollectionKind.autoMix => 'Mix',
      CollectionKind.playlist => 'Playlist',
    };
    final owner = playlist.subtitle;
    if (owner.isEmpty) return kind;
    return '$kind by ${owner == me ? 'you' : owner}';
  }

  String _size(Collection playlist) {
    final all = playlist.trackCount;
    final count = tracks.length < all
        ? '${tracks.length} of ${countOf(all, 'track')}'
        : countOf(tracks.length, 'track');
    if (!complete || tracks.isEmpty) return count;
    final length = tracks.fold(
      Duration.zero,
      (sum, track) => sum + track.duration,
    );
    return '$count, ${lengthInWords(length)}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlist = this.playlist;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 26,
      children: [
        CoverHero(
          tag: 'cover-playlist-$id',
          page: true,
          child: CoverArt(seed: id, imageUrl: playlist?.coverUrl, size: 208),
        ),
        Expanded(
          child: playlist == null
              ? const _HeaderSkeleton()
              : _about(context, ref, playlist),
        ),
      ],
    );
  }

  Widget _about(BuildContext context, WidgetRef ref, Collection playlist) {
    final me = ref.watch(railProvider).value?.me?.name;
    final muted = context.type.body.copyWith(color: context.colors.textMid);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _origin(playlist, me),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: muted,
        ),
        const SizedBox(height: 4),
        Semantics(
          header: true,
          child: Text(
            playlist.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.type.display,
          ),
        ),
        const SizedBox(height: 6),
        Text(_size(playlist), style: muted),
        if (tracks.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(
            spacing: 8,
            children: [
              WaveButton(
                label: 'Play',
                icon: WaveIcons.play,
                kind: WaveButtonKind.primary,
                onTap: () => ref
                    .read(playerControllerProvider.notifier)
                    .play(tracks.first, queue: tracks),
              ),
              _Shuffle(id: id, loaded: tracks),
            ],
          ),
        ],
      ],
    );
  }
}

class _HeaderSkeleton extends StatelessWidget {
  const _HeaderSkeleton();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      WaveSkeleton(width: 120, height: 14),
      SizedBox(height: 14),
      WaveSkeleton(width: 280, height: 38),
      SizedBox(height: 14),
      WaveSkeleton(width: 190, height: 14),
      SizedBox(height: 18),
      WaveSkeleton(width: 190, height: 36),
    ],
  );
}

/// Plays the whole playlist in random order, also the tracks that are not
/// loaded yet: the shuffle of soundcloud.com stops at those.
class _Shuffle extends ConsumerStatefulWidget {
  const _Shuffle({required this.id, required this.loaded});

  final String id;
  final List<Track> loaded;

  @override
  ConsumerState<_Shuffle> createState() => _ShuffleState();
}

class _ShuffleState extends ConsumerState<_Shuffle> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    final container = ProviderScope.containerOf(context, listen: false);
    await playShuffled(container, () => _whole(container));
    if (mounted) setState(() => _busy = false);
  }

  Future<List<Track>> _whole(ProviderContainer container) async {
    final loaded = widget.loaded;
    final whole = playlistTracksProvider(widget.id);
    // It keeps an error until asked again.
    if (container.read(whole).hasError) container.invalidate(whole);
    // Leaving the page must not drop the load the user is waiting for.
    final load = container.listen(whole.future, (_, _) {});
    try {
      final all = await load.read();
      return all.isEmpty ? loaded : all;
    } catch (_) {
      // Logged by the provider and shown under the list: what is loaded plays.
      return loaded;
    } finally {
      load.close();
    }
  }

  @override
  Widget build(BuildContext context) => WaveButton(
    label: 'Shuffle',
    icon: WaveIcons.shuffle,
    loading: _busy,
    onTap: _run,
  );
}
