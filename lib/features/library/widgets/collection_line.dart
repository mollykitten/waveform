import 'package:flutter/material.dart';

import '../../../app/theme/wave_type.dart';
import '../../../shared/models/collection.dart';
import '../../../shared/play_collection.dart';
import '../../../shared/ui/ui.dart';
import '../../../shared/widgets/collection_card.dart';
import '../../../shared/widgets/cover_art.dart';
import '../../../shared/widgets/cover_hero.dart';
import 'page_parts.dart';

/// A playlist, an album or an artist in a list: the row form of
/// [CollectionCard].
class CollectionLine extends StatefulWidget {
  const CollectionLine({super.key, required this.item});

  static const double height = 56;

  final Collection item;

  @override
  State<CollectionLine> createState() => _CollectionLineState();
}

class _CollectionLineState extends State<CollectionLine> {
  final _cover = GlobalKey<CoverHeroState>();
  bool _loading = false;

  Collection get _item => widget.item;

  void _open() {
    _cover.currentState?.depart();
    openCollection(context, _item);
  }

  Future<void> _play() async {
    if (_loading) return;
    setState(() => _loading = true);
    await playCollection(context, _item);
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) => HoverRow(
    height: CollectionLine.height,
    bleed: 8,
    padding: EdgeInsets.zero,
    onTap: _open,
    builder: (context, active) => Row(
      spacing: 12,
      children: [
        _art(),
        Expanded(child: _names(context)),
        if (_item.target != CollectionTarget.artist)
          HoverReveal(
            visible: active || _loading,
            child: WavePlayButton(
              playing: false,
              loading: _loading,
              size: 32,
              accent: true,
              label: 'Play ${_item.title}',
              onTap: _play,
            ),
          ),
        if (_item.trackCount > 0)
          Text(countOf(_item.trackCount, 'track'), style: context.type.numbers),
      ],
    ),
  );

  Widget _art() {
    final cover = CoverArt(
      seed: _item.coverSeed,
      imageUrl: _item.coverUrl,
      size: 44,
      circular: _item.isCircular,
    );
    final tag = coverTagOf(_item);
    return tag == null ? cover : CoverHero(key: _cover, tag: tag, child: cover);
  }

  Widget _names(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        _item.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.type.bodyStrong,
      ),
      if (_item.subtitle.isNotEmpty)
        Text(
          _item.subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.type.small,
        ),
    ],
  );
}
