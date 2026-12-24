import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/shell/page_frame.dart';
import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import '../../core/lyrics/lyrics.dart';
import '../../core/lyrics/lyrics_provider.dart';
import '../../shared/models/track.dart';
import '../../shared/ui/ui.dart';
import '../../shared/url_share.dart';
import '../../shared/widgets/cover_tone.dart';
import '../../shared/widgets/selectable_block.dart';
import '../player/player_controller.dart';
import 'genius_link.dart';
import 'widgets/lyrics_page.dart';
import 'widgets/synced_lyrics.dart';

/// The words of the playing track, in the colours of its cover.
class LyricsScreen extends ConsumerWidget {
  const LyricsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final track = ref.watch(playerControllerProvider.select((p) => p.track));
    // Around the frame, so that the queue in its column is tinted too.
    return CoverTone(
      child: PageFrame(
        child: Builder(
          builder: (context) => ColoredBox(
            color: context.colors.bg,
            child: track == null
                ? const EmptyState(
                    icon: WaveIcons.lyrics,
                    title: 'Nothing is playing',
                    subtitle: 'Play a track and its lyrics show up here.',
                  )
                : _TrackLyrics(track: track),
          ),
        ),
      ),
    );
  }
}

class _TrackLyrics extends ConsumerWidget {
  const _TrackLyrics({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = LyricsKey.of(track);
    final state = ref.watch(lyricsProvider(key));
    void search() => unawaited(openGenius(ref, track));
    final (name, child) = switch (state) {
      // Asking again after a failure keeps the old error next to the loading.
      AsyncValue(isLoading: true) => ('loading', const _Loading()),
      AsyncValue(hasError: true) => (
        'error',
        EmptyState(
          icon: WaveIcons.offline,
          title: "Couldn't load the lyrics",
          subtitle: 'Check the connection and try again.',
          actionLabel: 'Try again',
          onAction: () => ref.invalidate(lyricsProvider(key)),
        ),
      ),
      AsyncValue(value: null) => (
        'none',
        _NoLyrics(track: track, onGenius: search),
      ),
      AsyncValue(value: Lyrics(instrumental: true)) => (
        'instrumental',
        const EmptyState(
          icon: WaveIcons.wave,
          title: 'This one is instrumental',
          subtitle: 'No words here, just listen.',
        ),
      ),
      AsyncValue(value: final lyrics?) => (
        'lyrics',
        lyrics.synced
            ? SyncedLyrics(
                track: track,
                lyrics: lyrics,
                footer: _Footer(onSearch: search),
              )
            : _PlainLyrics(
                lyrics: lyrics,
                footer: _Footer(onSearch: search),
              ),
      ),
    };
    return WaveSwap(id: (track.id, name), fit: StackFit.expand, child: child);
  }
}

/// Nothing on LRCLIB. Genius is asked only now, and only for the page.
class _NoLyrics extends ConsumerWidget {
  const _NoLyrics({required this.track, required this.onGenius});

  final Track track;
  final VoidCallback onGenius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(geniusPageProvider(LyricsKey.of(track)));
    if (page.isLoading) return const _Loading();
    return page.value == null
        ? EmptyState(
            icon: WaveIcons.lyrics,
            title: 'No lyrics for this track',
            subtitle: 'Genius may have them. The search opens in your browser.',
            actionLabel: 'Search Genius',
            onAction: onGenius,
          )
        : EmptyState(
            icon: WaveIcons.lyrics,
            title: 'Genius has this song',
            subtitle: 'Its page opens in a window of its own.',
            actionLabel: 'Read on Genius',
            onAction: onGenius,
          );
  }
}

/// Lyrics without timing: smaller, to be read and copied.
class _PlainLyrics extends StatelessWidget {
  const _PlainLyrics({required this.lyrics, required this.footer});

  final Lyrics lyrics;
  final Widget footer;

  @override
  Widget build(BuildContext context) => LyricsPage(
    follows: false,
    footer: footer,
    children: [
      Text(
        "These aren't timed, so they won't follow the song.",
        style: context.type.small,
      ),
      const SizedBox(height: 20),
      SelectableBlock(
        child: Text(
          lyrics.lines.map((line) => line.text).join('\n'),
          style: context.type.section.copyWith(fontSize: 22, height: 1.6),
        ),
      ),
    ],
  );
}

class _Footer extends StatelessWidget {
  const _Footer({required this.onSearch});

  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final link = context.type.small.copyWith(color: context.colors.textHi);
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        Text('Lyrics from', style: context.type.small),
        WaveLink(
          text: 'LRCLIB',
          style: link,
          onTap: () => openExternalUrl('https://lrclib.net'),
        ),
        const SizedBox(width: 12),
        Text('Wrong words?', style: context.type.small),
        WaveLink(text: 'Search Genius', style: link, onTap: onSearch),
      ],
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  /// Shares of the width, uneven like verses.
  static const _widths = [0.62, 0.84, 0.48, 0.74, 0.56, 0.8];

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading lyrics',
    child: IgnorePointer(
      child: LyricsPage(
        footer: const SizedBox.shrink(),
        children: [
          for (final width in _widths)
            Padding(
              padding: LyricsPage.linePadding,
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: width,
                child: WaveSkeleton(
                  height: LyricsPage.styleOf(context).fontSize!,
                  radius: WaveShape.radiusControl,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
