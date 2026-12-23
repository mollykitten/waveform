import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/wave_colors.dart';
import '../../../app/theme/wave_icons.dart';
import '../../../app/theme/wave_motion.dart';
import '../../../app/theme/wave_shape.dart';
import '../../../app/theme/wave_type.dart';
import '../../../core/api/soundcloud_auth.dart';
import '../../../core/recommendations/listening_event.dart';
import '../../../shared/action_feedback.dart';
import '../../../shared/models/track.dart';
import '../../../shared/ui/ui.dart';
import '../../../shared/widgets/cover_art.dart';
import '../../../shared/widgets/go_plus_badge.dart';
import '../../../shared/widgets/track_context_menu.dart';
import '../../queue/queue_visibility.dart';
import '../../recommendations/wave_controller.dart';
import '../player_controller.dart';
import 'seek_bar.dart';

/// The player at the foot of the sidebar. A right click or the menu key opens
/// the menu of the playing track.
class SidebarPlayer extends ConsumerStatefulWidget {
  const SidebarPlayer({super.key, this.showCover = true});

  /// Off on the My wave screen, which is all cover already.
  final bool showCover;

  /// As wide as the column when the navigation leaves room for that, which it
  /// does from a height of 760 on: the navigation and the rest of the player
  /// take 536.
  static double coverSide(double windowHeight) =>
      (windowHeight - 536).clamp(100, 224).toDouble();

  @override
  ConsumerState<SidebarPlayer> createState() => _SidebarPlayerState();
}

class _SidebarPlayerState extends ConsumerState<SidebarPlayer> {
  String? _shownId;

  /// Counts the tracks that a key brought in. A new count starts the cover
  /// and the names afresh, so that the old ones do not linger in a fade.
  int _cuts = 0;

  void _menu(Offset position) {
    final track = ref.read(playerControllerProvider).track;
    if (track == null) return;
    showTrackContextMenu(
      context: context,
      ref: ref,
      track: track,
      queue: ref.read(playerControllerProvider.notifier).queueSnapshot,
      globalPosition: position,
    );
  }

  @override
  Widget build(BuildContext context) {
    final track = ref.watch(playerControllerProvider.select((p) => p.track));
    if (track == null) return const _Idle();
    if (track.id != _shownId) {
      if (!_animatesTrackChange(ref)) _cuts++;
      _shownId = track.id;
    }
    void menuFromKeyboard() {
      final box = context.findRenderObject()! as RenderBox;
      _menu(box.localToGlobal(box.size.center(Offset.zero)));
    }

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.contextMenu): menuFromKeyboard,
        const SingleActivator(LogicalKeyboardKey.f10, shift: true):
            menuFromKeyboard,
      },
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) {
          if (event.buttons & kSecondaryButton != 0) {
            _menu(event.position);
          }
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.showCover) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: _Cover(
                    track: track,
                    cuts: _cuts,
                    side: SidebarPlayer.coverSide(
                      MediaQuery.sizeOf(context).height,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              _TitleRow(track: track, cuts: _cuts),
              const SizedBox(height: 6),
              const SeekBar(),
              const SizedBox(height: 4),
              const _Controls(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Whether a new track may arrive with motion: not when a key asked for it.
bool _animatesTrackChange(WidgetRef ref) {
  if (!WaveInput.keyboard) return true;
  final cause = ref.read(playerControllerProvider).transitionCause;
  return cause == ListeningTransitionCause.naturalCompletion ||
      cause == ListeningTransitionCause.crossfadeCompletion;
}

class _Idle extends ConsumerWidget {
  const _Idle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(
      authControllerProvider.select((auth) => auth.isAuthenticated),
    );
    final searching = ref.watch(
      waveControllerProvider.select((wave) => wave.discovering),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
      child: Text(
        searching
            ? 'Finding your next tracks…'
            : signedIn
            ? 'Nothing playing. Pick a track, or press Space to start My wave.'
            : 'Nothing playing. Pick a track to start.',
        style: context.type.body.copyWith(color: context.colors.textMid),
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.track, required this.cuts, required this.side});

  final Track track;
  final int cuts;
  final double side;

  @override
  Widget build(BuildContext context) => WavePressable(
    onTap: () => context.push('/track/${track.id}'),
    label: 'Open track page',
    builder: (context, _) => ClipRRect(
      borderRadius: BorderRadius.circular(WaveShape.radiusControl),
      child: SizedBox.square(
        dimension: side,
        child: AnimatedSwitcher(
          key: ValueKey(cuts),
          duration: WaveMotion.fade(context, WaveMotion.panel),
          switchInCurve: Curves.easeInOut,
          // The new cover appears over the old one, which stays whole: fading
          // both would let the background through.
          switchOutCurve: const Threshold(0),
          child: CoverArt(
            key: ValueKey(track.coverUrl ?? track.id),
            seed: track.id,
            imageUrl: track.coverUrl,
            size: side,
          ),
        ),
      ),
    ),
  );
}

class _TitleRow extends ConsumerWidget {
  const _TitleRow({required this.track, required this.cuts});

  final Track track;
  final int cuts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liked = ref.watch(playerControllerProvider.select((p) => p.liked));
    final queueOpen = ref.watch(queueVisibleProvider);
    return Row(
      children: [
        Expanded(
          child: WaveSwap(
            key: ValueKey(cuts),
            id: track.id,
            child: _Names(track: track),
          ),
        ),
        const SizedBox(width: 6),
        if (ref.watch(currentTrackInWaveProvider))
          WaveIconButton(
            icon: WaveIcons.notForMe,
            label: 'Not for me',
            size: 18,
            box: 32,
            onTap: () => _notForMe(context, ref),
          ),
        WaveLikeButton(
          liked: liked,
          size: 18,
          box: 32,
          onTap: () async {
            final outcome = await ref
                .read(playerControllerProvider.notifier)
                .toggleLike();
            if (context.mounted) showLikeOutcome(context, outcome);
          },
        ),
        WaveIconButton(
          icon: WaveIcons.queue,
          label: 'Queue',
          size: 18,
          box: 32,
          selected: queueOpen,
          onTap: ref.read(queueVisibleProvider.notifier).toggle,
        ),
      ],
    );
  }
}

class _Names extends StatelessWidget {
  const _Names({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _NameLink(
          text: track.title,
          style: context.type.section.copyWith(fontSize: 16, height: 1.35),
          onTap: () => context.push('/track/${track.id}'),
        ),
        Row(
          spacing: 6,
          children: [
            Flexible(
              child: _NameLink(
                text: track.artist,
                style: context.type.body.copyWith(
                  height: 1.35,
                  color: context.colors.textMid,
                ),
                hovered: context.colors.textHi,
                onTap: () => context.go(
                  '/artist/${Uri.encodeComponent(track.artistHandle)}',
                ),
              ),
            ),
            if (track.goPlus) const GoPlusBadge(),
          ],
        ),
      ],
    ),
  );
}

class _NameLink extends StatelessWidget {
  const _NameLink({
    required this.text,
    required this.style,
    required this.onTap,
    this.hovered,
  });

  final String text;
  final TextStyle style;
  final VoidCallback onTap;
  final Color? hovered;

  @override
  Widget build(BuildContext context) => WavePressable(
    onTap: onTap,
    label: text,
    scale: 1,
    radius: 2,
    builder: (context, states) => AnimatedDefaultTextStyle(
      duration: WaveMotion.fade(context, WaveMotion.hover),
      style: states.hovered ? style.copyWith(color: hovered) : style,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      child: Text(text),
    ),
  );
}

class _Controls extends ConsumerWidget {
  const _Controls();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:playing, :shuffle, :repeat) = ref.watch(
      playerControllerProvider.select(
        (p) => (playing: p.isPlaying, shuffle: p.shuffle, repeat: p.repeat),
      ),
    );
    final player = ref.read(playerControllerProvider.notifier);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        WaveIconButton(
          icon: WaveIcons.shuffle,
          label: shuffle ? 'Shuffle is on' : 'Shuffle',
          size: 18,
          box: 34,
          selected: shuffle,
          onTap: player.toggleShuffle,
        ),
        WaveIconButton(
          icon: WaveIcons.previous,
          label: 'Previous',
          size: 18,
          box: 34,
          onTap: player.previous,
        ),
        WavePlayButton(playing: playing, size: 42, onTap: player.toggle),
        WaveIconButton(
          icon: WaveIcons.next,
          label: 'Next',
          size: 18,
          box: 34,
          onTap: player.next,
        ),
        WaveIconButton(
          icon: WaveIcons.repeat,
          label: repeat ? 'Repeat is on' : 'Repeat',
          size: 18,
          box: 34,
          selected: repeat,
          onTap: player.toggleRepeat,
        ),
      ],
    );
  }
}

Future<void> _notForMe(BuildContext context, WidgetRef ref) async {
  final wave = ref.read(waveControllerProvider.notifier);
  final dislike = await wave.dislikeCurrent();
  if (dislike == null || !context.mounted) return;
  if (!dislike.saved) {
    showToast(
      context,
      dislike.skipped
          ? "Skipped, but couldn't remember that you didn't like it"
          : "Couldn't remember that you didn't like it",
    );
    return;
  }
  showToast(
    context,
    dislike.skipped
        ? "Won't suggest this again"
        : "Won't suggest this again. Nothing is queued to skip to yet",
    action: (label: 'Undo', onTap: () => wave.undoDislike(dislike)),
  );
}
