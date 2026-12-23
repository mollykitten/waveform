import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Rows of equal height for a list that grows while it is shown.
///
/// Flutter lays a lazy list out again only when the children in sight change.
/// Items added further down would leave the scroll extent as it was, and
/// "load more near the end" would go on loading.
class SliverRows extends SliverFixedExtentList {
  SliverRows({
    super.key,
    required super.itemExtent,
    required int count,
    required NullableIndexedWidgetBuilder builder,
  }) : super(delegate: SliverChildBuilderDelegate(builder, childCount: count));

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSliverFixedExtentList renderObject,
  ) {
    super.updateRenderObject(context, renderObject);
    renderObject.markNeedsLayout();
  }
}

/// The same for a grid.
class SliverTiles extends SliverGrid {
  SliverTiles({
    super.key,
    required super.gridDelegate,
    required int count,
    required NullableIndexedWidgetBuilder builder,
  }) : super(delegate: SliverChildBuilderDelegate(builder, childCount: count));

  @override
  void updateRenderObject(BuildContext context, RenderSliverGrid renderObject) {
    super.updateRenderObject(context, renderObject);
    renderObject.markNeedsLayout();
  }
}
