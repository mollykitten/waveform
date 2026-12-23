import 'package:flutter/material.dart';

import '../../app/shell/track_line.dart';
import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_shape.dart';
import '../../shared/models/track.dart';
import '../../shared/ui/ui.dart';

/// A queued track: a handle to drag it by, the track itself, which a click
/// plays, and its buttons. Moving up and down shows on hover or focus.
class QueueRow extends StatefulWidget {
  const QueueRow({
    super.key,
    required this.track,
    required this.dragIndex,
    required this.focusNode,
    required this.onPlay,
    required this.onMenu,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onRemove,
    this.note,
  });

  static const double height = 48;

  final Track track;

  /// Place in the reorderable list around it.
  final int dragIndex;
  final FocusNode focusNode;
  final String? note;
  final VoidCallback onPlay;
  final ValueChanged<Offset> onMenu;

  /// Null at the ends of the queue.
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback onRemove;

  @override
  State<QueueRow> createState() => _QueueRowState();
}

class _QueueRowState extends State<QueueRow> {
  static const _handle = 28.0;
  static const _button = 28.0;
  static const _edge = 4.0;

  bool _hovered = false;
  bool _focusWithin = false;

  bool get _active => _hovered || _focusWithin;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _hovered = true),
    onExit: (_) => setState(() => _hovered = false),
    child: Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onFocusChange: (value) => setState(() => _focusWithin = value),
      child: SizedBox(
        height: QueueRow.height,
        child: Stack(
          children: [
            Positioned.fill(child: _track(context)),
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: _handle,
              child: _dragHandle(context),
            ),
            Positioned(
              right: _edge,
              top: 0,
              bottom: 0,
              child: _buttons(context),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _track(BuildContext context) => WavePressable(
    onTap: widget.onPlay,
    onSecondaryTap: widget.onMenu,
    label: 'Play ${widget.track.title}, ${widget.track.artist}',
    focusNode: widget.focusNode,
    scale: 1,
    builder: (context, _) => AnimatedContainer(
      duration: WaveMotion.fade(context, WaveMotion.hover),
      padding: const EdgeInsets.only(left: _handle, right: _button + _edge * 2),
      decoration: BoxDecoration(
        color: context.colors.surface.withValues(alpha: _active ? 1 : 0),
        borderRadius: BorderRadius.circular(WaveShape.radiusControl),
      ),
      child: TrackLine(track: widget.track, note: widget.note),
    ),
  );

  Widget _dragHandle(BuildContext context) => ReorderableDragStartListener(
    index: widget.dragIndex,
    child: MouseRegion(
      cursor: SystemMouseCursors.grab,
      child: ColoredBox(
        color: Colors.transparent,
        child: Center(
          child: ExcludeSemantics(
            child: Icon(
              WaveIcons.drag,
              size: 16,
              color: context.colors.textMid,
            ),
          ),
        ),
      ),
    ),
  );

  Widget _buttons(BuildContext context) {
    final title = widget.track.title;
    final surface = context.colors.surface;
    return Row(
      children: [
        AnimatedOpacity(
          opacity: _active ? 1 : 0,
          // The names stay reachable for a screen reader.
          alwaysIncludeSemantics: true,
          duration: WaveMotion.fade(context, WaveMotion.hover),
          child: DecoratedBox(
            // The end of a long title dissolves under the buttons.
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [surface.withValues(alpha: 0), surface, surface],
                stops: const [0, 0.22, 1],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.only(left: 18),
              child: Row(
                children: [
                  WaveIconButton(
                    icon: WaveIcons.chevronUp,
                    label: 'Move $title up',
                    size: 16,
                    box: _button,
                    onTap: widget.onMoveUp,
                  ),
                  WaveIconButton(
                    icon: WaveIcons.chevronDown,
                    label: 'Move $title down',
                    size: 16,
                    box: _button,
                    onTap: widget.onMoveDown,
                  ),
                ],
              ),
            ),
          ),
        ),
        WaveIconButton(
          icon: WaveIcons.close,
          label: 'Remove $title from queue',
          size: 16,
          box: _button,
          onTap: widget.onRemove,
        ),
      ],
    );
  }
}

/// A row held by its handle.
class QueueRowLifted extends StatelessWidget {
  const QueueRowLifted({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.surface2,
      borderRadius: BorderRadius.circular(WaveShape.radiusControl),
    ),
    child: child,
  );
}
