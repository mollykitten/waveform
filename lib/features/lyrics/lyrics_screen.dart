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

class _TrackLyrics extends ConsumerStatefulWidget {
  const _TrackLyrics({required this.track});

  final Track track;

  @override
  ConsumerState<_TrackLyrics> createState() => _TrackLyricsState();
}

class _TrackLyricsState extends ConsumerState<_TrackLyrics> {
  /// The track whose words the user wants from Genius instead of LRCLIB.
  String? _fromGenius;

  /// The track being looked for there.
  String? _asking;

  /// Stays with LRCLIB until Genius has answered; without an answer the page
  /// or the search opens.
  Future<void> _askGenius(Track track) async {
    if (_asking == track.id) return;
    setState(() => _asking = track.id);
    final key = LyricsKey.of(track);
    // A failure is kept like an answer; pressing again asks again.
    if (ref.read(geniusPageProvider(key)).hasError) {
      ref.invalidate(geniusPageProvider(key));
    }
    if (ref.read(geniusLyricsProvider(key)).hasError) {
      ref.invalidate(geniusLyricsProvider(key));
    }
    Lyrics? words;
    try {
      words = await ref.read(geniusLyricsProvider(key).future);
    } catch (_) {
      // Logged by the provider; the page can still be opened.
    }
    if (!mounted) return;
    final here = widget.track.id == track.id;
    setState(() {
      if (_asking == track.id) _asking = null;
      // Without LRCLIB's words the page shows those of Genius by itself.
      if (here &&
          words != null &&
          ref.read(lyricsProvider(key)).value != null) {
        _fromGenius = track.id;
      }
    });
    if (!here) return;
    if (words == null) await openGenius(ref, track);
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.track;
    final key = LyricsKey.of(track);
    final genius = _fromGenius == track.id;
    final state = ref.watch(
      genius ? geniusLyricsProvider(key) : lyricsProvider(key),
    );
    void search() => unawaited(openGenius(ref, track));
    final footer = genius
        ? _GeniusFooter(
            onOpen: search,
            onBack: () => setState(() => _fromGenius = null),
          )
        : _Footer(
            asking: _asking == track.id,
            onGenius: () => unawaited(_askGenius(track)),
          );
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
        _NoLyrics(
          track: track,
          onOpen: search,
          onAsk: () => unawaited(_askGenius(track)),
        ),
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
            ? SyncedLyrics(track: track, lyrics: lyrics, footer: footer)
            : _PlainLyrics(lyrics: lyrics, footer: footer),
      ),
    };
    return WaveSwap(
      id: (track.id, name, genius),
      fit: StackFit.expand,
      child: child,
    );
  }
}

/// Nothing on LRCLIB, so Genius is asked. If it keeps the words to itself, its
/// page opens in a window.
class _NoLyrics extends ConsumerWidget {
  const _NoLyrics({
    required this.track,
    required this.onOpen,
    required this.onAsk,
  });

  final Track track;

  /// Opens the page.
  final VoidCallback onOpen;

  /// Asks for the words again, and opens the page without them.
  final VoidCallback onAsk;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = LyricsKey.of(track);
    final words = ref.watch(geniusLyricsProvider(key));
    if (words.isLoading) return const _Loading();
    if (words.value case final lyrics?) {
      return _PlainLyrics(
        lyrics: lyrics,
        footer: _GeniusFooter(onOpen: onOpen),
      );
    }
    final page = ref.watch(geniusPageProvider(key));
    return page.value == null
        ? EmptyState(
            icon: WaveIcons.lyrics,
            title: 'No lyrics for this track',
            subtitle: 'Genius may have them. The search opens in your browser.',
            actionLabel: 'Search Genius',
            onAction: onAsk,
          )
        : EmptyState(
            icon: WaveIcons.lyrics,
            title: 'Genius has this song',
            subtitle: 'Its page opens in a window of its own.',
            actionLabel: 'Read on Genius',
            onAction: onAsk,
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
  const _Footer({required this.asking, required this.onGenius});

  final bool asking;
  final VoidCallback onGenius;

  @override
  Widget build(BuildContext context) => _Credit(
    source: 'LRCLIB',
    onSource: () => openExternalUrl('https://lrclib.net'),
    question: 'Wrong words?',
    action: asking ? 'Asking Genius…' : 'Try Genius',
    onAction: onGenius,
  );
}

class _GeniusFooter extends StatelessWidget {
  const _GeniusFooter({required this.onOpen, this.onBack});

  final VoidCallback onOpen;

  /// Null when LRCLIB has nothing to go back to.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => _Credit(
    source: 'Genius',
    onSource: onOpen,
    question: onBack == null ? null : 'Not better?',
    action: 'Back to LRCLIB',
    onAction: onBack,
  );
}

/// Where the words are from, and where else to look.
class _Credit extends StatelessWidget {
  const _Credit({
    required this.source,
    required this.onSource,
    required this.question,
    required this.action,
    required this.onAction,
  });

  final String source;
  final VoidCallback onSource;
  final String? question;
  final String action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final link = context.type.small.copyWith(color: context.colors.textHi);
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        Text('Lyrics from', style: context.type.small),
        WaveLink(text: source, style: link, onTap: onSource),
        if (question case final question?) ...[
          const SizedBox(width: 12),
          Text(question, style: context.type.small),
          WaveLink(text: action, style: link, onTap: onAction),
        ],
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
