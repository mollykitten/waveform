import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// A row that paints one indicator under its items and can put it anywhere
/// between two of them. Items are the children at even indexes; odd ones are
/// gaps.
class SlidingRow extends Flex {
  const SlidingRow({
    super.key,
    required this.position,
    required this.indicator,
    required super.children,
  }) : super(direction: Axis.horizontal, mainAxisSize: MainAxisSize.min);

  /// Item index, fractional while moving.
  final double position;

  /// Paints over the rectangle of the current item.
  final SlidingIndicator indicator;

  @override
  RenderFlex createRenderObject(BuildContext context) => RenderSlidingRow(
    position: position,
    indicator: indicator,
    textDirection: getEffectiveTextDirection(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderSlidingRow renderObject) {
    renderObject
      ..position = position
      ..indicator = indicator
      ..textDirection = getEffectiveTextDirection(context);
  }
}

@immutable
class SlidingIndicator {
  const SlidingIndicator.underline(this.color) : radius = null;
  const SlidingIndicator.pill(this.color, double this.radius);

  final Color color;

  /// Null paints a 2 px line along the bottom edge instead of a fill.
  final double? radius;

  @override
  bool operator ==(Object other) =>
      other is SlidingIndicator &&
      other.color == color &&
      other.radius == radius;

  @override
  int get hashCode => Object.hash(color, radius);
}

class RenderSlidingRow extends RenderFlex {
  RenderSlidingRow({
    required double position,
    required SlidingIndicator indicator,
    super.textDirection,
  }) : _position = position,
       _indicator = indicator,
       super(mainAxisSize: MainAxisSize.min);

  double _position;
  double get position => _position;
  set position(double value) {
    if (value == _position) return;
    _position = value;
    markNeedsPaint();
  }

  SlidingIndicator _indicator;
  SlidingIndicator get indicator => _indicator;
  set indicator(SlidingIndicator value) {
    if (value == _indicator) return;
    _indicator = value;
    markNeedsPaint();
  }

  /// Where the indicator currently is, in local coordinates.
  Rect get indicatorRect {
    final items = <Rect>[];
    var index = 0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if (index.isEven) {
        final data = child.parentData! as FlexParentData;
        items.add(data.offset & child.size);
      }
      index++;
    }
    if (items.isEmpty) return Rect.zero;
    final at = _position.clamp(0, items.length - 1).toDouble();
    return Rect.lerp(items[at.floor()], items[at.ceil()], at - at.floor())!;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final item = indicatorRect.shift(offset);
    final paint = Paint()..color = _indicator.color;
    final radius = _indicator.radius;
    if (radius == null) {
      context.canvas.drawRect(
        Rect.fromLTWH(item.left, item.bottom - 2, item.width, 2),
        paint,
      );
    } else {
      context.canvas.drawRRect(
        RRect.fromRectAndRadius(item, Radius.circular(radius)),
        paint,
      );
    }
    super.paint(context, offset);
  }
}
