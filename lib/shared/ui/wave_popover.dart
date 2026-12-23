import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_shape.dart';
import 'ink.dart';
import 'wave_anchored.dart';
import 'wave_pressable.dart';

/// A button with a floating panel of its own: volume and output devices.
///
/// The content is a separate route, so anything that changes inside it has to
/// listen for itself (a `Consumer`, a `ListenableBuilder`).
class WavePopover extends StatelessWidget {
  const WavePopover({
    super.key,
    required this.anchor,
    required this.content,
    this.width = 240,
  });

  /// Builds the button; call `open` from its `onTap`.
  final Widget Function(BuildContext context, VoidCallback open) anchor;
  final WidgetBuilder content;
  final double width;

  void _open(BuildContext context) => showAnchored<void>(
    context,
    animate: !WaveInput.keyboard,
    builder: (context) => Container(
      width: width,
      decoration: BoxDecoration(
        color: context.colors.surface2,
        borderRadius: BorderRadius.circular(WaveShape.radiusPanel),
        boxShadow: kFloatingShadow,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: content(context),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) =>
      Builder(builder: (context) => anchor(context, () => _open(context)));
}
