import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/wave_colors.dart';
import '../../../app/theme/wave_icons.dart';
import '../../../app/theme/wave_type.dart';
import '../../../core/recommendations/models.dart';
import '../../../shared/action_feedback.dart' show showLikeOutcome;
import '../../../shared/models/track.dart';
import '../../../shared/ui/ui.dart';
import '../../../shared/widgets/track_context_menu.dart';
import '../../player/player_controller.dart';
import '../wave_controller.dart';
import 'wave_track_slide.dart';

/// One line about the wave with at most one thing to do about it.
class WaveNotice extends StatelessWidget {
  const WaveNotice({super.key, required this.text, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 16,
    runSpacing: 8,
    children: [
      Semantics(
        liveRegion: true,
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: context.type.body.copyWith(color: context.colors.textMid),
        ),
      ),
      ?action,
    ],
  );
}

/// The playing track between "Not for me" and the heart.
class WaveNowPlaying extends ConsumerWidget {
  const WaveNowPlaying({super.key, required this.track});

  final Track track;

  static const _box = 44.0;
  static const _glyph = 21.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liked = ref.watch(playerControllerProvider.select((p) => p.liked));
    final canDislike = ref.watch(currentTrackInWaveProvider);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 26,
      children: [
        WaveIconButton(
          icon: WaveIcons.notForMe,
          label: 'Not for me',
          box: _box,
          size: _glyph,
          onTap: canDislike ? () => _dislike(context, ref) : null,
        ),
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: WaveTrackSlide(
              id: track.id,
              child: _TrackNames(
                track: track,
                // From here, for a menu can outlive the names it came from.
                onMenu: (position) => showTrackContextMenu(
                  context: context,
                  ref: ref,
                  track: track,
                  queue: null,
                  globalPosition: position,
                ),
              ),
            ),
          ),
        ),
        WaveLikeButton(
          key: ValueKey(track.id),
          liked: liked,
          box: _box,
          size: _glyph,
          onTap: () => _like(context, ref),
        ),
      ],
    );
  }

  Future<void> _like(BuildContext context, WidgetRef ref) async {
    final outcome = await ref
        .read(playerControllerProvider.notifier)
        .toggleLike();
    if (context.mounted) showLikeOutcome(context, outcome);
  }

  /// Moves on and leaves a moment to take it back.
  Future<void> _dislike(BuildContext context, WidgetRef ref) async {
    final wave = ref.read(waveControllerProvider.notifier);
    final dislike = await wave.dislikeCurrent();
    if (dislike == null || !context.mounted) return;
    if (!dislike.saved) {
      showToast(
        context,
        dislike.skipped
            ? "Skipped, but My wave couldn't remember it"
            : "My wave couldn't remember that",
      );
      return;
    }
    showToast(
      context,
      dislike.skipped
          ? "My wave won't suggest this again"
          : "My wave won't suggest this again. Nothing to skip to yet",
      action: (label: 'Undo', onTap: () => wave.undoDislike(dislike)),
    );
  }
}

/// Title and artist, each a link. A right click opens the track's menu.
class _TrackNames extends StatelessWidget {
  const _TrackNames({required this.track, required this.onMenu});

  final Track track;
  final ValueChanged<Offset> onMenu;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final colors = context.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _NameLink(
          text: track.title,
          style: type.section,
          hovered: colors.textMid,
          onTap: () => context.push('/track/${track.id}'),
          onSecondaryTap: onMenu,
        ),
        _NameLink(
          text: track.artist,
          style: type.body.copyWith(color: colors.textMid),
          hovered: colors.textHi,
          onTap: track.artistHandle.isEmpty
              ? null
              : () => context.push('/artist/${track.artistHandle}'),
          onSecondaryTap: onMenu,
        ),
      ],
    );
  }
}

class _NameLink extends StatelessWidget {
  const _NameLink({
    required this.text,
    required this.style,
    required this.hovered,
    required this.onTap,
    required this.onSecondaryTap,
  });

  final String text;
  final TextStyle style;

  /// Colour under the pointer.
  final Color hovered;
  final VoidCallback? onTap;
  final ValueChanged<Offset> onSecondaryTap;

  @override
  Widget build(BuildContext context) => WavePressable(
    label: text,
    onTap: onTap,
    onSecondaryTap: onSecondaryTap,
    builder: (context, states) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: states.hovered ? style.copyWith(color: hovered) : style,
    ),
  );
}

/// Why a track is here, in the words of the interface.
String waveReason(WaveSource source) => switch (source) {
  WaveSource.related => 'Close to tracks you like',
  WaveSource.stream => 'From your stream',
  WaveSource.coLikers => 'Liked by people with similar likes',
};

/// What went wrong, in the words of the interface.
String waveFailureText(WaveFailure failure) => switch (failure) {
  WaveFailure.signIn => 'Sign in to build your wave from your likes',
  WaveFailure.noTracks => 'No new tracks for your wave right now',
  WaveFailure.source => "Couldn't reach SoundCloud",
  WaveFailure.network => "Couldn't load your wave",
  WaveFailure.cancelled => 'Search cancelled',
};
