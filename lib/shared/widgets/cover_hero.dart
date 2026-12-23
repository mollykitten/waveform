import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../app/theme/wave_motion.dart';
import '../ui/ui.dart';
import 'cover_art.dart';

/// A cover that travels between a row or a tile and the page it opens, changing
/// its corners on the way.
///
/// The same track can be on a page several times, so only the cover that was
/// clicked travels: call [CoverHeroState.depart] before opening the page. The
/// page itself has one such cover and sets [page].
class CoverHero extends StatefulWidget {
  const CoverHero({
    super.key,
    required this.tag,
    required this.child,
    this.page = false,
  });

  /// `cover-track-<id>` or `cover-playlist-<id>`.
  final String tag;
  final CoverArt child;
  final bool page;

  @override
  State<CoverHero> createState() => CoverHeroState();
}

class CoverHeroState extends State<CoverHero> {
  /// The last clicked cover of each tag; it also takes the way back.
  static final _departed = <String, CoverHeroState>{};

  String? _tag;

  /// Marks this cover as the one that travels. Nothing travels when the page
  /// is opened from the keyboard.
  void depart() {
    final tag = widget.tag;
    // A list may have given this state another track since the last time.
    if (_departed[_tag] == this) _departed.remove(_tag);
    _departed[tag]?._stay();
    if (WaveInput.keyboard) return;
    _departed[tag] = this;
    setState(() => _tag = tag);
  }

  void _stay() {
    _departed.remove(_tag);
    if (mounted) setState(() => _tag = null);
  }

  @override
  void dispose() {
    if (_departed[_tag] == this) _departed.remove(_tag);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HeroMode(
    enabled:
        !WaveMotion.reduced(context) && (widget.page || _tag == widget.tag),
    child: Hero(
      tag: widget.tag,
      createRectTween: (begin, end) => RectTween(begin: begin, end: end),
      flightShuttleBuilder: _fly,
      child: widget.child,
    ),
  );
}

Widget _fly(
  BuildContext context,
  Animation<double> animation,
  HeroFlightDirection direction,
  BuildContext from,
  BuildContext to,
) {
  final push = direction == HeroFlightDirection.push;
  // On the way back the animation runs from one to zero.
  final start = (push ? from : to).widget as Hero;
  final end = (push ? to : from).widget as Hero;
  final (small, large) = (start.child, end.child);
  if (small is! CoverArt || large is! CoverArt) return end.child;
  return AnimatedBuilder(
    animation: animation,
    builder: (context, _) => CoverArt(
      seed: large.seed,
      imageUrl: large.imageUrl ?? small.imageUrl,
      size: null,
      circular: small.circular && large.circular,
      radius: lerpDouble(small.corner, large.corner, animation.value),
    ),
  );
}
