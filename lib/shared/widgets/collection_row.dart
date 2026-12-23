import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_type.dart';
import '../models/collection.dart';
import '../play_collection.dart';
import '../ui/ui.dart';
import 'collection_card.dart';
import 'cover_art.dart';
import 'cover_hero.dart';

/// [CollectionCard] as a row of a list, as high as a track row. A click opens
/// the page, the button on the left plays.
class CollectionRow extends StatefulWidget {
  const CollectionRow({super.key, required this.item});

  final Collection item;

  @override
  State<CollectionRow> createState() => _CollectionRowState();
}

class _CollectionRowState extends State<CollectionRow> {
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
  Widget build(BuildContext context) {
    final type = context.type;
    final tag = coverTagOf(_item);
    final cover = CoverArt(
      seed: _item.coverSeed,
      imageUrl: _item.coverUrl,
      size: 36,
      circular: _item.isCircular,
    );
    return HoverRow(
      onTap: _open,
      passive: true,
      bleed: 8,
      padding: EdgeInsets.zero,
      child: Row(
        spacing: 12,
        children: [
          if (_item.target == CollectionTarget.artist)
            const SizedBox(width: 30)
          else
            _PlayGlyph(title: _item.title, loading: _loading, onTap: _play),
          if (tag == null)
            cover
          else
            CoverHero(key: _cover, tag: tag, child: cover),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WaveLink(
                  text: _item.title,
                  style: type.bodyStrong,
                  onTap: _open,
                ),
                if (_item.subtitle.isNotEmpty)
                  Text(
                    _item.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.small,
                  ),
              ],
            ),
          ),
          if (_item.trackCount > 0)
            Text(
              _item.trackCount == 1 ? '1 track' : '${_item.trackCount} tracks',
              style: type.numbers,
            ),
        ],
      ),
    );
  }
}

class _PlayGlyph extends StatelessWidget {
  const _PlayGlyph({
    required this.title,
    required this.loading,
    required this.onTap,
  });

  final String title;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => WavePressable(
    onTap: onTap,
    label: 'Play $title',
    builder: (context, _) => SizedBox.square(
      dimension: 30,
      child: Center(
        child: loading
            ? WaveSpinner(color: context.colors.textMid)
            : WavePlayPauseIcon(
                playing: false,
                size: 15,
                color: context.colors.textMid,
              ),
      ),
    ),
  );
}
