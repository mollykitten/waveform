import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wave_colors.dart';
import '../../../app/theme/wave_icons.dart';
import '../../../app/theme/wave_type.dart';
import '../../../core/api/soundcloud_api.dart';
import '../../../shared/format.dart';
import '../../../shared/models/artist.dart';
import '../../../shared/models/track.dart';
import '../../../shared/start_station.dart';
import '../../../shared/ui/ui.dart';
import '../../../shared/url_share.dart';
import '../../../shared/widgets/cover_art.dart';
import '../../../shared/widgets/selectable_block.dart';
import '../../player/player_controller.dart';
import '../../track/widgets/folded_text.dart';
import 'follow_button.dart';

/// Who the artist is, and what can be done with them.
class ArtistHeader extends StatelessWidget {
  const ArtistHeader({super.key, required this.profile, required this.tracks});

  final ArtistProfile profile;

  /// What Play starts.
  final List<Track> tracks;

  @override
  Widget build(BuildContext context) {
    final artist = profile.artist;
    final type = context.type;
    final bio = artist.description.trim();
    return Row(
      spacing: 26,
      children: [
        CoverArt(
          seed: artist.coverSeed,
          imageUrl: artist.avatarUrl,
          size: 176,
          circular: true,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                spacing: 10,
                children: [
                  Flexible(
                    child: SelectableBlock(
                      child: Semantics(
                        header: true,
                        child: Text(
                          artist.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: artist.name.length > 24
                              ? type.title
                              : type.title.copyWith(
                                  fontSize: 44,
                                  letterSpacing: -0.88,
                                ),
                        ),
                      ),
                    ),
                  ),
                  if (artist.verified)
                    WaveTooltip(
                      message: 'Verified',
                      child: Icon(
                        WaveIcons.verified,
                        size: 22,
                        color: context.colors.textMid,
                        semanticLabel: 'Verified',
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 18,
                children: [
                  _Stat(count: artist.followers, label: 'followers'),
                  _Stat(count: artist.followingsCount, label: 'following'),
                  _Stat(count: artist.trackCount, label: 'tracks'),
                ],
              ),
              if (bio.isNotEmpty) ...[
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: FoldedText(bio, lines: 3),
                ),
              ],
              if (profile.links.isNotEmpty) ...[
                const SizedBox(height: 6),
                _Links(links: profile.links),
              ],
              const SizedBox(height: 16),
              _Actions(artist: artist, tracks: tracks),
            ],
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.count, required this.label});

  final int count;
  final String label;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: Fmt.count(count),
          style: context.type.bodyStrong.copyWith(
            fontFeatures: context.type.numbers.fontFeatures,
          ),
        ),
        TextSpan(text: ' $label'),
      ],
    ),
    style: context.type.body.copyWith(color: context.colors.textMid),
  );
}

class _Links extends StatelessWidget {
  const _Links({required this.links});

  final List<ArtistLink> links;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 16,
    runSpacing: 4,
    children: [
      for (final link in links)
        WaveTooltip(
          message: link.url,
          child: WaveLink(
            text: link.title.isEmpty ? Uri.parse(link.url).host : link.title,
            style: context.type.small.copyWith(color: context.colors.textHi),
            onTap: () => openExternalUrl(link.url),
          ),
        ),
    ],
  );
}

class _Actions extends ConsumerStatefulWidget {
  const _Actions({required this.artist, required this.tracks});

  final Artist artist;
  final List<Track> tracks;

  @override
  ConsumerState<_Actions> createState() => _ActionsState();
}

class _ActionsState extends ConsumerState<_Actions> {
  bool _starting = false;

  bool _isMine(PlayerState player) =>
      widget.tracks.any((track) => track.id == player.track?.id);

  void _play() {
    final player = ref.read(playerControllerProvider.notifier);
    _isMine(ref.read(playerControllerProvider))
        ? player.toggle()
        : player.play(widget.tracks.first, queue: widget.tracks);
  }

  Future<void> _station() async {
    setState(() => _starting = true);
    await startStation(context, ref, artistStationId(widget.artist.id));
    if (mounted) setState(() => _starting = false);
  }

  Future<void> _more(BuildContext button) async {
    final link =
        'https://soundcloud.com/${Uri.encodeComponent(widget.artist.handle)}';
    final action = await showWaveMenu<VoidCallback>(
      button,
      entries: [
        WaveMenuItem(
          value: () =>
              copyToClipboard(context, link, message: 'Link copied', ref: ref),
          label: 'Copy link',
          icon: WaveIcons.link,
        ),
        WaveMenuItem(
          value: () => openExternalUrl(link),
          label: 'Open on SoundCloud',
          icon: WaveIcons.external,
        ),
      ],
    );
    if (mounted) action?.call();
  }

  @override
  Widget build(BuildContext context) {
    final playing = ref.watch(
      playerControllerProvider.select((s) => s.isPlaying && _isMine(s)),
    );
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (widget.tracks.isNotEmpty)
          WaveButton(
            icon: playing ? WaveIcons.pause : WaveIcons.play,
            label: playing ? 'Pause' : 'Play',
            kind: WaveButtonKind.primary,
            onTap: _play,
          ),
        FollowButton(
          artist: widget.artist,
          // One main action in a row.
          kind: widget.tracks.isEmpty
              ? WaveButtonKind.primary
              : WaveButtonKind.secondary,
        ),
        if (widget.tracks.isNotEmpty)
          WaveButton(
            icon: WaveIcons.station,
            label: 'Station',
            loading: _starting,
            onTap: _station,
          ),
        Builder(
          builder: (button) => WaveIconButton(
            icon: WaveIcons.more,
            label: 'More',
            onTap: () => _more(button),
          ),
        ),
      ],
    );
  }
}
