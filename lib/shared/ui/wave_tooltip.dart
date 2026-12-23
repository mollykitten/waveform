import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_type.dart';
import 'ink.dart';
import 'wave_anchored.dart';

/// A name over a control after a moment of hovering. Neighbours answer at
/// once while one has just been read.
class WaveTooltip extends StatefulWidget {
  const WaveTooltip({super.key, required this.message, required this.child});

  static const delay = Duration(milliseconds: 500);

  final String message;
  final Widget child;

  @override
  State<WaveTooltip> createState() => _WaveTooltipState();
}

class _WaveTooltipState extends State<WaveTooltip>
    with SingleTickerProviderStateMixin {
  /// A timer, not frame times: those stand still while nothing is drawn.
  static Timer? _warm;
  static int _mounted = 0;

  final _portal = OverlayPortalController();
  late final AnimationController _fade;
  Timer? _timer;
  Rect _anchor = Rect.zero;
  bool _listening = false;

  @override
  void initState() {
    super.initState();
    // Not lazy: a tooltip that was never shown must not build it in dispose.
    _fade = AnimationController(vsync: this);
    _mounted++;
  }

  void _enter() {
    _timer?.cancel();
    if (_warm?.isActive ?? false) {
      _show(instant: true);
    } else {
      _timer = Timer(WaveTooltip.delay, _show);
    }
  }

  void _show({bool instant = false}) {
    final overlay = Overlay.maybeOf(context)?.context.findRenderObject();
    final box = context.findRenderObject();
    if (overlay is! RenderBox || box is! RenderBox) return;
    setState(() {
      _anchor = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
    });
    _portal.show();
    _listen(true);
    if (instant) {
      _fade.value = 1;
    } else {
      _fade.animateTo(
        1,
        duration: WaveMotion.fade(context, WaveMotion.popover),
      );
    }
  }

  void _hide() {
    _timer?.cancel();
    if (!_portal.isShowing) return;
    _warm?.cancel();
    _warm = Timer(const Duration(milliseconds: 400), () {});
    _listen(false);
    _fade.animateTo(0, duration: const Duration(milliseconds: 80)).then((_) {
      if (mounted) _portal.hide();
    });
  }

  void _listen(bool on) {
    if (on == _listening) return;
    _listening = on;
    if (on) {
      HardwareKeyboard.instance.addHandler(_escape);
    } else {
      HardwareKeyboard.instance.removeHandler(_escape);
    }
  }

  bool _escape(KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _hide();
    }
    return false;
  }

  @override
  void dispose() {
    _timer?.cancel();
    // The last tooltip takes the shared timer with it.
    if (--_mounted == 0) _warm?.cancel();
    _listen(false);
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => OverlayPortal(
    controller: _portal,
    overlayChildBuilder: (context) => Positioned.fill(
      child: IgnorePointer(
        child: GrowFrom(
          animation: _fade,
          origin: _anchor.topCenter,
          child: CustomSingleChildLayout(
            delegate: AnchorLayout(_anchor, above: true, centred: true),
            child: _Bubble(widget.message),
          ),
        ),
      ),
    ),
    child: Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onFocusChange: (focused) => focused ? _enter() : _hide(),
      child: Semantics(
        tooltip: widget.message,
        child: MouseRegion(
          onEnter: (_) => _enter(),
          onExit: (_) => _hide(),
          child: Listener(onPointerDown: (_) => _hide(), child: widget.child),
        ),
      ),
    ),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ExcludeSemantics(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 280),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: colors.surface2,
          borderRadius: BorderRadius.circular(5),
          boxShadow: kFloatingShadow,
        ),
        child: Text(
          message,
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
          style: context.type.small.copyWith(
            color: colors.textHi,
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }
}
