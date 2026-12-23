import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import 'sliding_row.dart';
import 'wave_pressable.dart';

/// Picks one of a few options; the highlight slides to the chosen one.
class WaveChoice extends StatefulWidget {
  const WaveChoice({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelect,
    this.label,
  });

  final List<String> options;
  final int selected;

  /// Null disables the control.
  final ValueChanged<int>? onSelect;

  /// Screen reader name of the group.
  final String? label;

  @override
  State<WaveChoice> createState() => _WaveChoiceState();
}

class _WaveChoiceState extends State<WaveChoice> {
  final _nodes = <FocusNode>[];

  FocusNode _node(int index) {
    while (_nodes.length <= index) {
      _nodes.add(FocusNode(debugLabel: 'WaveChoice ${_nodes.length}'));
    }
    return _nodes[index];
  }

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowUp => -1,
      LogicalKeyboardKey.arrowRight || LogicalKeyboardKey.arrowDown => 1,
      _ => 0,
    };
    final select = widget.onSelect;
    if (step == 0 || select == null || WaveInput.modified) {
      return KeyEventResult.ignored;
    }
    if (event is! KeyUpEvent) {
      final next = (widget.selected + step).clamp(0, widget.options.length - 1);
      WaveInput.keyboard = true;
      _node(next).requestFocus();
      if (next != widget.selected) select(next);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final select = widget.onSelect;
    final target = widget.selected.toDouble();
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.label,
      child: Opacity(
        opacity: select == null ? 0.4 : 1,
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(WaveShape.radiusControl),
          ),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: target, end: target),
            duration: WaveInput.keyboard
                ? Duration.zero
                : WaveMotion.move(context, WaveMotion.page),
            curve: WaveMotion.easeInOut,
            builder: (context, position, _) => SlidingRow(
              position: position,
              indicator: SlidingIndicator.pill(colors.surface2, 4),
              children: [
                for (var i = 0; i < widget.options.length; i++) ...[
                  if (i > 0) const SizedBox(width: 2),
                  WavePressable(
                    onTap: select == null ? null : () => select(i),
                    label: widget.options[i],
                    selected: i == widget.selected,
                    radius: 4,
                    focusNode: _node(i),
                    skipTraversal: i != widget.selected,
                    onKeyEvent: _key,
                    builder: (context, states) => Container(
                      height: 30,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Text(
                        widget.options[i],
                        style: type.bodyStrong.copyWith(
                          color: i == widget.selected || states.hovered
                              ? colors.textHi
                              : colors.textMid,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
