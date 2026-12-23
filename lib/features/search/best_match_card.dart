import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_type.dart';
import '../../core/api/feeds.dart';
import '../../core/api/followed_users.dart';
import '../../core/api/providers.dart';
import '../../core/api/soundcloud_auth.dart';
import '../../shared/action_feedback.dart';
import '../../shared/format.dart';
import '../../shared/models/artist.dart';
import '../../shared/models/collection.dart';
import '../../shared/models/track.dart';
import '../../shared/play_collection.dart';
import '../../shared/start_station.dart';
import '../../shared/ui/ui.dart';
import '../../shared/widgets/cover_art.dart';
import '../../shared/widgets/cover_hero.dart';
import '../auth/login_dialog.dart';
import '../player/player_controller.dart';
import 'best_match.dart';

/// The best match with its main actions.
class BestMatchCard extends ConsumerStatefulWidget {
  const BestMatchCard({super.key, required this.match, required this.tracks});

  final BestMatch match;

  /// The found tracks: a track plays among them.
  final List<Track> tracks;

  @override
  ConsumerState<BestMatchCard> createState() => _BestMatchCardState();
}

class _BestMatchCardState extends ConsumerState<BestMatchCard> {
  static const _cover = 112.0;

  final _hero = GlobalKey<CoverHeroState>();
  bool _loading = false;

  void _open() {
    _hero.currentState?.depart();
    context.push(switch (widget.match) {
      TrackMatch(:final track) => '/track/${track.id}',
      ArtistMatch(:final artist) =>
        '/artist/${Uri.encodeComponent(artist.handle)}',
      CollectionMatch(:final item) =>
        '/playlist/${Uri.encodeComponent(item.id)}',
    });
  }

  Future<void> _play() async {
    final player = ref.read(playerControllerProvider.notifier);
    switch (widget.match) {
      case TrackMatch(:final track):
        final current = ref.read(playerControllerProvider).track?.id;
        current == track.id
            ? player.toggle()
            : player.play(track, queue: widget.tracks);
      case ArtistMatch(:final artist):
        await _wait(() => _playArtist(artist));
      case CollectionMatch(:final item):
        await _wait(() => playCollection(context, item));
    }
  }

  Future<void> _playArtist(Artist artist) {
    final api = ref.read(soundcloudApiProvider);
    return playLoaded(
      context,
      name: 'artist ${artist.id}',
      failed: "Couldn't play ${artist.name}",
      load: () async {
        final profile = await api.artistProfile(artist.handle);
        return profile.popular.isEmpty ? profile.tracks : profile.popular;
      },
    );
  }

  Future<void> _wait(Future<void> Function() load) async {
    setState(() => _loading = true);
    await load();
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final (seed, image, name, about) = switch (widget.match) {
      TrackMatch(:final track) => (
        track.id,
        track.coverUrl,
        track.title,
        'Track by ${track.artist}',
      ),
      ArtistMatch(:final artist) => (
        artist.coverSeed,
        artist.avatarUrl,
        artist.name,
        'Artist, ${Fmt.count(artist.followers)} followers',
      ),
      CollectionMatch(:final item) => (
        item.coverSeed,
        item.coverUrl,
        item.title,
        '${item.kind == CollectionKind.album ? 'Album' : 'Playlist'}'
            ' by ${item.subtitle}',
      ),
    };
    final artist = switch (widget.match) {
      ArtistMatch(:final artist) => artist,
      _ => null,
    };
    return WaveCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        spacing: 18,
        children: [
          _art(
            CoverArt(
              seed: seed,
              imageUrl: image,
              size: _cover,
              circular: artist != null,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Best match', style: context.type.small),
                Row(
                  spacing: 8,
                  children: [
                    Flexible(
                      child: WaveLink(
                        text: name,
                        onTap: _open,
                        style: context.type.title,
                      ),
                    ),
                    if (artist != null && artist.verified) const VerifiedMark(),
                  ],
                ),
                Text(
                  about,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.body.copyWith(
                    color: context.colors.textMid,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  spacing: 8,
                  children: [
                    _playButton(),
                    if (artist != null) _FollowButton(artist: artist),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _art(CoverArt cover) {
    final tag = switch (widget.match) {
      TrackMatch(:final track) => 'cover-track-${track.id}',
      CollectionMatch(:final item) => 'cover-playlist-${item.id}',
      ArtistMatch() => null,
    };
    return tag == null ? cover : CoverHero(key: _hero, tag: tag, child: cover);
  }

  Widget _playButton() {
    final playing = ref.watch(
      playerControllerProvider.select(
        (player) => switch (widget.match) {
          TrackMatch(:final track) =>
            player.isPlaying && player.track?.id == track.id,
          _ => false,
        },
      ),
    );
    return WaveButton(
      label: playing ? 'Pause' : 'Play',
      icon: playing ? WaveIcons.pause : WaveIcons.play,
      kind: WaveButtonKind.primary,
      height: 34,
      loading: _loading,
      onTap: _play,
    );
  }
}

class _FollowButton extends ConsumerWidget {
  const _FollowButton({required this.artist});

  final Artist artist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // One does not follow oneself.
    final me = ref.watch(railProvider).value?.me?.id;
    if (me == artist.id) return const SizedBox.shrink();
    final following = ref.watch(
      followedUsersProvider.select((ids) => ids.contains(artist.id)),
    );
    return WaveButton(
      label: following ? 'Following' : 'Follow',
      icon: following ? WaveIcons.check : null,
      height: 34,
      onTap: () async {
        if (!ref.read(authControllerProvider).isAuthenticated) {
          return showLoginDialog(context);
        }
        final outcome = await ref
            .read(followedUsersProvider.notifier)
            .toggle(artist.id);
        if (context.mounted) showWriteOutcome(context, outcome, verb: 'follow');
      },
    );
  }
}

/// Stands next to the name of an account SoundCloud has verified.
class VerifiedMark extends StatelessWidget {
  const VerifiedMark({super.key});

  @override
  Widget build(BuildContext context) => Icon(
    WaveIcons.verified,
    size: 16,
    color: context.colors.textMid,
    semanticLabel: 'Verified',
  );
}
