import 'package:flutter/material.dart';

import '../../app/theme/wave_motion.dart';

/// Puts a floating layer next to [anchor] and keeps it inside the window:
/// below and left-aligned by default, flipped when there is no room.
class AnchorLayout extends SingleChildLayoutDelegate {
  const AnchorLayout(this.anchor, {this.above = false, this.centred = false});

  final Rect anchor;
  final bool above;
  final bool centred;

  static const margin = 8.0;
  static const gap = 6.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.loose(
        Size(
          constraints.maxWidth - margin * 2,
          constraints.maxHeight - margin * 2,
        ),
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final child = childSize;
    var x = centred ? anchor.center.dx - child.width / 2 : anchor.left;
    if (!centred && x + child.width > size.width - margin) {
      x = anchor.right - child.width;
    }
    final below = anchor.bottom + gap;
    final over = anchor.top - gap - child.height;
    var y = above ? over : below;
    if (!above && below + child.height > size.height - margin && over >= 0) {
      y = over;
    }
    if (above && over < margin) y = below;
    return Offset(
      x.clamp(margin, _max(size.width, child.width)).toDouble(),
      y.clamp(margin, _max(size.height, child.height)).toDouble(),
    );
  }

  double _max(double window, double child) =>
      (window - margin - child).clamp(margin, double.infinity).toDouble();

  @override
  bool shouldRelayout(AnchorLayout old) =>
      old.anchor != anchor || old.above != above || old.centred != centred;
}

/// Fades a floating layer in while it grows from [origin], a point of the
/// window. Scaling the whole layer about that point needs no size of the child.
class GrowFrom extends StatelessWidget {
  const GrowFrom({
    super.key,
    required this.animation,
    required this.origin,
    required this.child,
  });

  final Animation<double> animation;
  final Offset origin;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: WaveMotion.easeOut,
      reverseCurve: WaveMotion.easeOut.flipped,
    );
    final faded = FadeTransition(opacity: curved, child: child);
    if (WaveMotion.reduced(context)) return faded;
    return AnimatedBuilder(
      animation: curved,
      builder: (context, child) => Transform(
        transform: Matrix4.identity()
          ..translateByDouble(origin.dx, origin.dy, 0, 1)
          ..scaleByDouble(
            0.97 + 0.03 * curved.value,
            0.97 + 0.03 * curved.value,
            1,
            1,
          )
          ..translateByDouble(-origin.dx, -origin.dy, 0, 1),
        child: child,
      ),
      child: faded,
    );
  }
}

/// The overlay route under menus and popovers: Esc and a click outside close
/// it, and the focus goes back where it was.
class AnchoredRoute<T> extends PopupRoute<T> {
  AnchoredRoute({
    required this.anchor,
    required this.builder,
    required this.themes,
    required this.animate,
    required this.still,
  });

  final Rect anchor;
  final WidgetBuilder builder;

  /// Carries a cover palette from where the layer was opened.
  final CapturedThemes themes;

  /// False for a keyboard action.
  final bool animate;
  final bool still;

  static const _close = Duration(milliseconds: 100);

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => 'Dismiss';

  @override
  Duration get transitionDuration => !animate
      ? Duration.zero
      : still
      ? WaveMotion.hover
      : WaveMotion.popover;

  @override
  Duration get reverseTransitionDuration => animate ? _close : Duration.zero;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => themes.wrap(
    _CloseOnResize(
      close: _dismiss,
      child: CustomSingleChildLayout(
        delegate: AnchorLayout(anchor),
        child: Semantics(
          scopesRoute: true,
          explicitChildNodes: true,
          child: Material(
            type: MaterialType.transparency,
            child: Builder(builder: builder),
          ),
        ),
      ),
    ),
  );

  void _dismiss() {
    if (!isActive) return;
    isCurrent ? navigator?.pop() : navigator?.removeRoute(this);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => GrowFrom(animation: animation, origin: anchor.center, child: child);
}

/// The anchor is measured once, so a layer would hang in the wrong place after
/// the window changes its size.
class _CloseOnResize extends StatefulWidget {
  const _CloseOnResize({required this.close, required this.child});

  final VoidCallback close;
  final Widget child;

  @override
  State<_CloseOnResize> createState() => _CloseOnResizeState();
}

class _CloseOnResizeState extends State<_CloseOnResize> {
  Size? _size;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    if (_size != null && _size != size) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.close();
      });
    }
    _size = size;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Opens [builder] next to the widget of [context], or at [position].
Future<T?> showAnchored<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  Offset? position,
  required bool animate,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
  final Rect anchor;
  if (position != null) {
    anchor = overlay.globalToLocal(position) & Size.zero;
  } else {
    final box = context.findRenderObject()! as RenderBox;
    anchor = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
  }
  return navigator.push(
    AnchoredRoute<T>(
      anchor: anchor,
      builder: builder,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      animate: animate,
      still: WaveMotion.reduced(context),
    ),
  );
}
