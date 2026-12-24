import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wave_icons.dart';
import '../../../app/theme/wave_motion.dart';
import '../../../app/theme/wave_type.dart';
import '../../../core/lyrics/lyrics.dart';
import '../../../shared/models/track.dart';
import '../../../shared/ui/ui.dart';
import '../../player/player_controller.dart';
import '../lyrics_clock.dart';
import '../lyrics_shift.dart';
import 'break_bars.dart';
import 'lyrics_page.dart';
import 'shift_control.dart';
import 'sung_text.dart';

/// Lyrics that follow the song. A press on a line plays from there; scrolling
/// by hand stops the following until it is asked for again.
class SyncedLyrics extends ConsumerStatefulWidget {
  const SyncedLyrics({
    super.key,
    required this.track,
    required this.lyrics,
    required this.footer,
  });

  final Track track;
  final Lyrics lyrics;
  final Widget footer;

  @override
  ConsumerState<SyncedLyrics> createState() => _SyncedLyricsState();
}

class _SyncedLyricsState extends ConsumerState<SyncedLyrics>
    with SingleTickerProviderStateMixin {
  /// A line comes up a little early, so that it is in place when it is sung.
  static const _lead = Duration(milliseconds: 180); // not motion

  final _scroll = ScrollController();
  late final LyricsClock _clock;
  late final List<GlobalKey> _keys = [
    for (final _ in widget.lyrics.lines) GlobalKey(),
  ];
  late int _current;
  bool _following = true;
  int _seeks = 0;
  Size? _size;

  /// The lyrics as they are timed now.
  late Lyrics _lyrics;

  int get _lineNow => _lyrics.lineAt(_clock.value + _lead);

  @override
  void initState() {
    super.initState();
    _lyrics = _shiftedBy(
      widget.lyrics.offLength
          ? ref.read(lyricsShiftProvider(widget.track.id))
          : Duration.zero,
    );
    final player = ref.read(playerControllerProvider);
    _seeks = player.seekVersion;
    _clock = LyricsClock(this, position: player.position)
      ..report(player.position, playing: player.isPlaying);
    _current = _lineNow;
    _clock.addListener(_advance);
  }

  @override
  void dispose() {
    _clock.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onPlayer(PlayerState? previous, PlayerState next) {
    // While the next track comes in, this page is on its way out.
    if (next.track?.id != widget.track.id) {
      _clock.report(_clock.value, playing: false);
      return;
    }
    final sought = next.seekVersion != _seeks;
    _seeks = next.seekVersion;
    // The state also changes for the volume, a like or the buffer. Reporting the
    // old position again would throw the clock back to it.
    if (!sought &&
        previous?.track?.id == next.track?.id &&
        previous?.position == next.position &&
        previous?.isPlaying == next.isPlaying) {
      return;
    }
    if (sought) _following = true;
    _clock.report(next.position, playing: next.isPlaying);
    if (sought) {
      setState(() => _current = _lineNow);
      _reveal(jump: WaveInput.keyboard);
    }
  }

  Lyrics _shiftedBy(Duration shift) => widget.lyrics.shifted(shift);

  void _onShift(Duration? _, Duration shift) {
    setState(() {
      _lyrics = _shiftedBy(shift);
      _current = _lineNow;
    });
    if (_following) _reveal(jump: WaveInput.keyboard);
  }

  void _advance() {
    final line = _lineNow;
    if (line == _current) return;
    setState(() => _current = line);
    if (_following) _reveal();
  }

  void _reveal({bool jump = false}) {
    if (!_scroll.hasClients) return;
    final target = _offsetOf(_current);
    if (target == null) return;
    final duration = jump
        ? Duration.zero
        : WaveMotion.move(context, WaveMotion.color);
    if (duration == Duration.zero) {
      _scroll.jumpTo(target);
    } else {
      unawaited(
        _scroll.animateTo(target, duration: duration, curve: WaveMotion.drawer),
      );
    }
  }

  /// Where to scroll for [line] to sit at the reading height.
  double? _offsetOf(int line) {
    if (line < 0) return 0;
    final box = _keys[line].currentContext?.findRenderObject();
    if (box == null || !box.attached) return null;
    final position = _scroll.position;
    return RenderAbstractViewport.of(box)
        .getOffsetToReveal(box, LyricsPage.readingHeight)
        .offset
        .clamp(position.minScrollExtent, position.maxScrollExtent);
  }

  void _follow() {
    setState(() => _following = true);
    _reveal(jump: WaveInput.keyboard);
  }

  bool _onScroll(UserScrollNotification notification) {
    if (_following && notification.direction != ScrollDirection.idle) {
      setState(() => _following = false);
    }
    return false;
  }

  void _playFrom(LyricLine line) {
    final total = widget.track.durationMs;
    final start = line.start;
    if (start == null) return;
    // A longer recording may have lines after the end of this one.
    if (start.inMilliseconds >= total) return;
    ref
        .read(playerControllerProvider.notifier)
        .seekFraction((start.inMilliseconds / total).clamp(0.0, 1.0));
  }

  /// Lines wrap differently at another size, which moves the current one.
  void _onSize(Size size) {
    if (_size == size) return;
    _size = size;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _following) _reveal(jump: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(playerControllerProvider, _onPlayer);
    final movable = widget.lyrics.offLength;
    if (movable) ref.listen(lyricsShiftProvider(widget.track.id), _onShift);
    return LayoutBuilder(
      builder: (context, constraints) {
        _onSize(constraints.biggest);
        return Stack(
          children: [
            Positioned.fill(
              child: NotificationListener<UserScrollNotification>(
                onNotification: _onScroll,
                child: LyricsPage(
                  controller: _scroll,
                  footer: widget.footer,
                  children: [
                    if (movable)
                      Padding(
                        padding: LyricsPage.linePadding,
                        child: Text(
                          'Timed for a recording of another length. If the '
                          'words come early or late, move them with the arrows.',
                          style: context.type.small,
                        ),
                      ),
                    for (final (i, line) in _lyrics.lines.indexed)
                      RepaintBoundary(
                        key: _keys[i],
                        child: _Line(
                          line: line,
                          current: i == _current,
                          position: _clock,
                          onTap: () => _playFrom(line),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (movable)
              Positioned(
                right: 24,
                bottom: 20,
                child: ShiftControl(trackId: widget.track.id),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 24,
              child: Center(
                child: WaveReveal(
                  visible: !_following,
                  child: WaveButton(
                    label: 'Follow the song',
                    icon: WaveIcons.wave,
                    kind: WaveButtonKind.primary,
                    onTap: _follow,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Line extends StatefulWidget {
  const _Line({
    required this.line,
    required this.current,
    required this.position,
    required this.onTap,
  });

  final LyricLine line;
  final bool current;
  final ValueListenable<Duration> position;
  final VoidCallback onTap;

  @override
  State<_Line> createState() => _LineState();
}

class _LineState extends State<_Line> with SingleTickerProviderStateMixin {
  late final _light = AnimationController(
    vsync: this,
    value: widget.current ? 1 : 0,
  )..addStatusListener(_onLight);

  /// Only a lit line follows the song; the others would repaint for nothing.
  late bool _lit = widget.current;

  void _onLight(AnimationStatus status) {
    if (status.isDismissed && !widget.current) setState(() => _lit = false);
  }

  @override
  void didUpdateWidget(_Line old) {
    super.didUpdateWidget(old);
    if (old.current == widget.current) return;
    if (widget.current) _lit = true;
    _light.animateTo(
      widget.current ? 1 : 0,
      duration: WaveMotion.fade(context, WaveMotion.panel),
      curve: WaveMotion.easeOut,
    );
  }

  @override
  void dispose() {
    _light.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final line = widget.line;
    final ValueListenable<Duration> position = _lit
        ? widget.position
        : const AlwaysStoppedAnimation(Duration.zero);
    final style = LyricsPage.styleOf(context);
    return WavePressable(
      onTap: widget.onTap,
      label: line.isBreak ? 'Instrumental break' : line.text,
      selected: widget.current,
      // One Tab stop instead of a hundred.
      skipTraversal: !widget.current,
      scale: 0.99,
      builder: (context, states) => Padding(
        padding: LyricsPage.linePadding,
        child: line.isBreak
            ? Align(
                alignment: Alignment.centerLeft,
                child: BreakBars(
                  line: line,
                  position: position,
                  light: _light,
                  height: style.fontSize!,
                ),
              )
            : SungText(
                line: line,
                style: style,
                position: position,
                light: _light,
                hovered: states.hovered,
              ),
      ),
    );
  }
}
