import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import '../models/collection.dart';
import '../play_collection.dart';
import '../ui/ui.dart';
import 'cover_art.dart';
import 'cover_hero.dart';

/// Opens the page of [item].
void openCollection(BuildContext context, Collection item) {
  context.push(switch (item.target) {
    CollectionTarget.track => '/track/${item.id}',
    CollectionTarget.playlist => '/playlist/${Uri.encodeComponent(item.id)}',
    CollectionTarget.artist =>
      '/artist/${Uri.encodeComponent(item.handle ?? item.title)}',
  });
}

/// The tag under which the cover of [item] travels to its page. Null when the
/// API gave no id: such covers would all share one tag.
String? coverTagOf(Collection item) =>
    item.id.isEmpty || item.id == '0' || item.target == CollectionTarget.artist
    ? null
    : 'cover-${item.target.name}-${item.id}';

/// A cover with a title and a line under it: a playlist, an album, a station,
/// a track or, round, an artist. Fills a cell of [CoverGrid]; where the width
/// is free it is 150 px wide.
class CollectionCard extends StatefulWidget {
  const CollectionCard({
    super.key,
    required this.item,
    this.onPlay,
    this.playing = false,
    this.onSecondaryTap,
  });

  static const double freeWidth = 150;

  final Collection item;

  /// What the play button does; by default it loads [item] and plays it. Give
  /// it for a track that is already at hand, to keep its queue.
  final VoidCallback? onPlay;

  /// Shows pause, and keeps the button in sight.
  final bool playing;

  /// Right click or the menu key, with a position for the track menu.
  final ValueChanged<Offset>? onSecondaryTap;

  @override
  State<CollectionCard> createState() => _CollectionCardState();
}

class _CollectionCardState extends State<CollectionCard> {
  final _cover = GlobalKey<CoverHeroState>();
  bool _loading = false;

  Collection get _item => widget.item;

  void _open() {
    _cover.currentState?.depart();
    openCollection(context, _item);
  }

  Future<void> _play() async {
    if (_loading) return;
    final own = widget.onPlay;
    if (own != null) return own();
    setState(() => _loading = true);
    await playCollection(context, _item);
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final side = constraints.hasTightWidth
          ? constraints.maxWidth
          : CollectionCard.freeWidth;
      return SizedBox(
        width: side,
        child: HoverArea(
          builder: (context, active) => Stack(
            children: [
              _tile(context, side),
              if (_item.target != CollectionTarget.artist)
                Positioned(
                  left: 0,
                  top: 0,
                  width: side,
                  height: side,
                  child: _playButton(active),
                ),
            ],
          ),
        ),
      );
    },
  );

  Widget _tile(BuildContext context, double side) {
    final round = _item.isCircular;
    final align = round ? TextAlign.center : TextAlign.start;
    final cover = CoverArt(
      seed: _item.coverSeed,
      imageUrl: _item.coverUrl,
      size: side,
      circular: round,
      radius: WaveShape.radiusCover,
    );
    final tag = coverTagOf(_item);
    return WavePressable(
      onTap: _open,
      onSecondaryTap: widget.onSecondaryTap,
      radius: WaveShape.radiusCover,
      label: [
        _item.title,
        if (_item.subtitle.isNotEmpty) _item.subtitle,
      ].join(', '),
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (tag == null)
            cover
          else
            CoverHero(key: _cover, tag: tag, child: cover),
          const SizedBox(height: 7),
          Text(
            _item.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: align,
            style: context.type.bodyStrong,
          ),
          if (_item.subtitle.isNotEmpty)
            Text(
              _item.subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: align,
              style: context.type.small,
            ),
        ],
      ),
    );
  }

  Widget _playButton(bool active) => Align(
    alignment: _item.isCircular ? Alignment.center : Alignment.bottomRight,
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: HoverReveal(
        visible: active || _loading || widget.playing,
        child: WavePlayButton(
          playing: widget.playing,
          loading: _loading,
          size: 40,
          accent: true,
          label: '${widget.playing ? 'Pause' : 'Play'} ${_item.title}',
          onTap: _play,
        ),
      ),
    ),
  );
}
