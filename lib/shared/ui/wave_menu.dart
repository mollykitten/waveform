import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import 'ink.dart';
import 'wave_anchored.dart';
import 'wave_pressable.dart';

sealed class WaveMenuEntry<T> {
  const WaveMenuEntry();
}

class WaveMenuItem<T> extends WaveMenuEntry<T> {
  const WaveMenuItem({
    required this.value,
    required this.label,
    this.icon,
    this.enabled = true,
    this.checked = false,
  });

  final T value;
  final String label;
  final IconData? icon;
  final bool enabled;

  /// Marks the current choice of a sort or filter menu.
  final bool checked;
}

class WaveMenuDivider<T> extends WaveMenuEntry<T> {
  const WaveMenuDivider();
}

/// A menu that grows from the widget of [context], or from [position] for a
/// right click. Completes with the chosen value, or null.
///
/// Call it with the context of the button itself.
Future<T?> showWaveMenu<T>(
  BuildContext context, {
  required List<WaveMenuEntry<T>> entries,
  Offset? position,
}) {
  final keyboard = WaveInput.keyboard;
  return showAnchored<T>(
    context,
    position: position,
    animate: !keyboard,
    builder: (_) => WaveMenuPanel<T>(entries: entries, autofocus: keyboard),
  );
}

/// The panel itself; `showWaveMenu` is the way to open it.
class WaveMenuPanel<T> extends StatefulWidget {
  const WaveMenuPanel({
    super.key,
    required this.entries,
    this.autofocus = false,
  });

  final List<WaveMenuEntry<T>> entries;

  /// Highlights the first item, for a menu opened from the keyboard.
  final bool autofocus;

  @override
  State<WaveMenuPanel<T>> createState() => _WaveMenuPanelState<T>();
}

class _WaveMenuPanelState<T> extends State<WaveMenuPanel<T>> {
  late final List<WaveMenuItem<T>> _items = [
    for (final entry in widget.entries)
      if (entry is WaveMenuItem<T>) entry,
  ];
  late final List<FocusNode> _nodes = [
    for (final item in _items) FocusNode(debugLabel: item.label),
  ];
  final _panel = FocusNode(debugLabel: 'WaveMenu');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final first = _items.indexWhere((item) => item.enabled);
      if (widget.autofocus && first >= 0) {
        _nodes[first].requestFocus();
      } else {
        _panel.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    _panel.dispose();
    super.dispose();
  }

  /// Moves the focus [step] enabled items on, wrapping round.
  void _move(int from, int step) {
    for (var i = 1; i <= _items.length; i++) {
      final next = (from + step * i) % _items.length;
      if (!_items[next].enabled) continue;
      _nodes[next].requestFocus();
      _reveal(_nodes[next].context);
      return;
    }
  }

  /// Scrolls a long menu just enough, whichever way the item lies.
  void _reveal(BuildContext? item) {
    if (item == null) return;
    for (final policy in [
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    ]) {
      Scrollable.ensureVisible(item, alignmentPolicy: policy);
    }
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final at = _nodes.indexWhere((n) => n.hasPrimaryFocus);
    final move = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowDown => (at, 1),
      LogicalKeyboardKey.arrowUp => (at < 0 ? _items.length : at, -1),
      LogicalKeyboardKey.home => (-1, 1),
      LogicalKeyboardKey.end => (_items.length, -1),
      _ => null,
    };
    if (move == null) return KeyEventResult.ignored;
    if (event is! KeyUpEvent) {
      WaveInput.keyboard = true;
      _move(move.$1, move.$2);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    var index = 0;
    return Focus(
      focusNode: _panel,
      skipTraversal: true,
      onKeyEvent: _key,
      child: Container(
        constraints: const BoxConstraints(minWidth: 184, maxWidth: 300),
        decoration: BoxDecoration(
          color: colors.surface2,
          borderRadius: BorderRadius.circular(WaveShape.radiusPanel),
          boxShadow: kFloatingShadow,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(5),
          child: IntrinsicWidth(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final entry in widget.entries)
                  if (entry is WaveMenuItem<T>)
                    _MenuRow<T>(item: entry, focusNode: _nodes[index++])
                  else
                    Container(
                      height: 1,
                      margin: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      color: colors.textMid.withValues(alpha: 0.25),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuRow<T> extends StatelessWidget {
  const _MenuRow({required this.item, required this.focusNode});

  final WaveMenuItem<T> item;
  final FocusNode focusNode;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return WavePressable(
      onTap: item.enabled ? () => Navigator.of(context).pop(item.value) : null,
      label: item.label,
      selected: item.checked ? true : null,
      focusNode: focusNode,
      scale: 1,
      builder: (context, states) => AnimatedContainer(
        // Arrow keys move the highlight at once.
        duration: WaveInput.keyboard
            ? Duration.zero
            : WaveMotion.fade(context, WaveMotion.hover),
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: colors.textHi.withValues(
            alpha: states.hovered || states.focused ? 0.09 : 0,
          ),
          borderRadius: BorderRadius.circular(WaveShape.radiusControl),
        ),
        child: Opacity(
          opacity: states.disabled ? 0.4 : 1,
          child: Row(
            spacing: 10,
            children: [
              if (item.icon != null)
                Icon(item.icon, size: 16, color: colors.textHi),
              Expanded(
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.body,
                ),
              ),
              if (item.checked)
                Icon(WaveIcons.check, size: 15, color: colors.textHi),
            ],
          ),
        ),
      ),
    );
  }
}
