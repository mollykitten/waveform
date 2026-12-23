import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/theme_mode_provider.dart';
import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import '../../shared/ui/ui.dart';
import 'sample_cover.dart';

/// Three small windows to pick the theme from. One tab stop; arrows move
/// between them.
class ThemePicker extends ConsumerStatefulWidget {
  const ThemePicker({
    super.key,
    this.spacing = 18,
    this.labels = CrossAxisAlignment.start,
  });

  final double spacing;

  /// Where the names stand under the pictures.
  final CrossAxisAlignment labels;

  @override
  ConsumerState<ThemePicker> createState() => _ThemePickerState();
}

class _ThemePickerState extends ConsumerState<ThemePicker> {
  static const _options = [
    (ThemeMode.system, 'Like the system'),
    (ThemeMode.dark, 'Dark'),
    (ThemeMode.light, 'Light'),
  ];

  final _nodes = [
    for (final (_, label) in _options) FocusNode(debugLabel: 'theme $label'),
  ];

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _select(ThemeMode mode) =>
      ref.read(themeModeProvider.notifier).set(mode);

  KeyEventResult _onKey(int index, KeyEvent event) {
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowUp => -1,
      LogicalKeyboardKey.arrowRight || LogicalKeyboardKey.arrowDown => 1,
      _ => 0,
    };
    if (step == 0 || WaveInput.modified) return KeyEventResult.ignored;
    if (event is! KeyUpEvent) {
      final next = (index + step).clamp(0, _options.length - 1);
      _nodes[next].requestFocus();
      _select(_options[next].$1);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(themeModeProvider);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Theme',
      child: Wrap(
        spacing: widget.spacing,
        runSpacing: 16,
        children: [
          for (final (i, (option, label)) in _options.indexed)
            _ThemeTile(
              mode: option,
              align: widget.labels,
              label: label,
              selected: option == mode,
              focusNode: _nodes[i],
              onTap: () => _select(option),
              onKeyEvent: (_, event) => _onKey(i, event),
            ),
        ],
      ),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.mode,
    required this.align,
    required this.label,
    required this.selected,
    required this.focusNode,
    required this.onTap,
    required this.onKeyEvent,
  });

  final ThemeMode mode;
  final CrossAxisAlignment align;
  final String label;
  final bool selected;
  final FocusNode focusNode;
  final VoidCallback onTap;
  final FocusOnKeyEventCallback onKeyEvent;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    return WavePressable(
      onTap: onTap,
      label: label,
      selected: selected,
      focusNode: focusNode,
      skipTraversal: !selected,
      onKeyEvent: onKeyEvent,
      builder: (context, states) => SizedBox(
        width: 132,
        child: Column(
          crossAxisAlignment: align,
          spacing: 8,
          children: [
            Container(
              height: 84,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(WaveShape.radiusControl),
              ),
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(WaveShape.radiusControl),
                border: Border.all(
                  color: selected
                      ? colors.accent
                      : states.hovered
                      ? colors.wave
                      : colors.waveLow,
                  width: selected ? 2 : 1,
                ),
              ),
              child: switch (mode) {
                ThemeMode.system => const _BothThemes(),
                ThemeMode.dark => const _MiniWindow(Brightness.dark),
                ThemeMode.light => const _MiniWindow(Brightness.light),
              },
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: selected ? type.bodyStrong : type.body,
            ),
          ],
        ),
      ),
    );
  }
}

class _BothThemes extends StatelessWidget {
  const _BothThemes();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: const Alignment(-1, -0.45),
        end: const Alignment(1, 0.45),
        colors: [
          WaveColors.dark.bg,
          WaveColors.dark.bg,
          WaveColors.light.bg,
          WaveColors.light.bg,
        ],
        stops: const [0, 0.5, 0.5, 1],
      ),
    ),
    child: const SizedBox.expand(),
  );
}

/// The window in miniature: the side column in a cover's colour and a page.
class _MiniWindow extends StatelessWidget {
  const _MiniWindow(this.brightness);

  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final colors = brightness == Brightness.dark
        ? WaveColors.dark
        : WaveColors.light;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(
          color: sampleCoverColors(brightness).bg,
          child: const SizedBox(width: 34),
        ),
        Expanded(
          child: Container(
            color: colors.bg,
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                FractionallySizedBox(
                  widthFactor: 0.7,
                  child: _Bar(height: 8, color: colors.wave),
                ),
                _Bar(height: 28, color: colors.waveLow),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.height, required this.color});

  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(WaveShape.radiusThumb),
    ),
  );
}
