import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_type.dart';
import 'sliding_row.dart';
import 'wave_pressable.dart';

/// Tabs with an underline that travels from the old one to the new one.
///
/// The content under them is the caller's; wrap it in `WaveSwap`.
class WaveTabs extends StatefulWidget {
  const WaveTabs({
    super.key,
    required this.tabs,
    required this.current,
    required this.onSelect,
    this.trailing,
  });

  final List<String> tabs;
  final int current;
  final ValueChanged<int> onSelect;

  /// Sits at the right end, on the same line.
  final Widget? trailing;

  @override
  State<WaveTabs> createState() => _WaveTabsState();
}

class _WaveTabsState extends State<WaveTabs> {
  final _nodes = <FocusNode>[];

  FocusNode _node(int index) {
    while (_nodes.length <= index) {
      _nodes.add(FocusNode(debugLabel: 'WaveTab ${_nodes.length}'));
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
    final last = widget.tabs.length - 1;
    final target = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft => widget.current - 1,
      LogicalKeyboardKey.arrowRight => widget.current + 1,
      LogicalKeyboardKey.home => 0,
      LogicalKeyboardKey.end => last,
      _ => null,
    };
    if (target == null || WaveInput.modified) return KeyEventResult.ignored;
    if (event is! KeyUpEvent) {
      final next = target.clamp(0, last);
      WaveInput.keyboard = true;
      _node(next).requestFocus();
      if (next != widget.current) widget.onSelect(next);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final target = widget.current.toDouble();
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              // Room for the focus frame, which paints outside its tab.
              padding: const EdgeInsets.only(top: 3),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: target, end: target),
                duration: WaveInput.keyboard
                    ? Duration.zero
                    : WaveMotion.move(context, WaveMotion.page),
                curve: WaveMotion.easeInOut,
                builder: (context, position, _) => SlidingRow(
                  position: position,
                  indicator: SlidingIndicator.underline(colors.accent),
                  children: [
                    for (var i = 0; i < widget.tabs.length; i++) ...[
                      if (i > 0) const SizedBox(width: 22),
                      _Tab(
                        label: widget.tabs[i],
                        selected: i == widget.current,
                        focusNode: _node(i),
                        onKeyEvent: _key,
                        onTap: () => widget.onSelect(i),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          ?widget.trailing,
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.selected,
    required this.focusNode,
    required this.onKeyEvent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final FocusNode focusNode;
  final FocusOnKeyEventCallback onKeyEvent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    return WavePressable(
      onTap: onTap,
      label: label,
      selected: selected,
      radius: 3,
      focusNode: focusNode,
      // One stop for Tab; the arrows move between tabs.
      skipTraversal: !selected,
      onKeyEvent: onKeyEvent,
      builder: (context, states) => SizedBox(
        height: 38,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Holds the bold width, so selecting does not move the neighbours.
            Visibility(
              visible: false,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: Text(label, style: type.bodyStrong),
            ),
            Text(
              label,
              style: selected
                  ? type.bodyStrong
                  : type.body.copyWith(
                      color: states.hovered
                          ? context.colors.textHi
                          : context.colors.textMid,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
