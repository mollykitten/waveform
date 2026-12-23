import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wave_colors.dart';
import '../../../app/theme/wave_motion.dart';
import '../../../app/theme/wave_shape.dart';
import '../../../app/theme/wave_type.dart';
import '../../../shared/models/collection.dart';
import '../../../shared/models/track.dart';
import '../../../shared/play_collection.dart';
import '../../../shared/ui/ui.dart';
import '../../../shared/widgets/collection_card.dart';
import '../../../shared/widgets/cover_art.dart';
import '../../../shared/widgets/cover_hero.dart';
import '../../../shared/widgets/track_context_menu.dart';
import '../../player/player_controller.dart';

/// A recent track at the top of the home page. It opens the track; the button
/// on the cover plays it.
class QuickLink extends ConsumerStatefulWidget {
  const QuickLink({
    super.key,
    required this.item,
    required this.height,
    this.track,
    this.queue,
  });

  final Collection item;
  final double height;

  /// The whole track where the history has it, for the queue and the menu.
  final Track? track;
  final List<Track>? queue;

  @override
  ConsumerState<QuickLink> createState() => _QuickLinkState();
}

class _QuickLinkState extends ConsumerState<QuickLink> {
  final _cover = GlobalKey<CoverHeroState>();
  bool _loading = false;

  Collection get _item => widget.item;

  void _open() {
    _cover.currentState?.depart();
    openCollection(context, _item);
  }

  Future<void> _play() async {
    final player = ref.read(playerControllerProvider.notifier);
    if (ref.read(playerControllerProvider).track?.id == _item.id) {
      return player.toggle();
    }
    if (widget.track case final track?) {
      return player.play(track, queue: widget.queue);
    }
    setState(() => _loading = true);
    await playCollection(context, _item);
    if (mounted) setState(() => _loading = false);
  }

  void _menu(Offset position) => showTrackContextMenu(
    context: context,
    ref: ref,
    track: widget.track!,
    queue: widget.queue,
    globalPosition: position,
  );

  @override
  Widget build(BuildContext context) {
    final playing = ref.watch(
      playerControllerProvider.select(
        (p) => p.isPlaying && p.track?.id == _item.id,
      ),
    );
    return SizedBox(
      height: widget.height,
      child: HoverArea(
        builder: (context, active) => Stack(
          fit: StackFit.expand,
          children: [
            _card(context),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: SizedBox.square(
                dimension: widget.height,
                child: Center(
                  child: HoverReveal(
                    visible: active || playing || _loading,
                    child: WavePlayButton(
                      playing: playing,
                      loading: _loading,
                      size: 40,
                      accent: true,
                      label: '${playing ? 'Pause' : 'Play'} ${_item.title}',
                      onTap: _play,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context) {
    final colors = context.colors;
    return WavePressable(
      onTap: _open,
      onSecondaryTap: widget.track == null ? null : _menu,
      label: '${_item.title}, ${_item.subtitle}',
      builder: (context, states) => AnimatedContainer(
        duration: WaveMotion.fade(context, WaveMotion.hover),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: states.hovered || states.focused
              ? colors.surface2
              : colors.surface,
          borderRadius: BorderRadius.circular(WaveShape.radiusControl),
        ),
        child: Row(
          spacing: 10,
          children: [
            CoverHero(
              key: _cover,
              tag: 'cover-track-${_item.id}',
              child: CoverArt(
                seed: _item.coverSeed,
                imageUrl: _item.coverUrl,
                size: widget.height,
                radius: 0,
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.bodyStrong.copyWith(height: 1.25),
                    ),
                    Text(
                      _item.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.small,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
