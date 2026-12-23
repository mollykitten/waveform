import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wave_type.dart';
import '../../../shared/format.dart';
import '../../../shared/ui/ui.dart';
import '../../../shared/widgets/live_waveform.dart';
import '../player_controller.dart';

/// The waveform of the playing track with its times: a slider that moves five
/// seconds at a time from the keyboard.
class SeekBar extends ConsumerStatefulWidget {
  const SeekBar({super.key});

  @override
  ConsumerState<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends ConsumerState<SeekBar> {
  static const _step = Duration(seconds: 5);

  bool _focused = false;

  void _seekBy(Duration delta) =>
      ref.read(playerControllerProvider.notifier).seekBy(delta);

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final delta = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowRight || LogicalKeyboardKey.arrowUp => _step,
      LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowDown => -_step,
      _ => null,
    };
    // With a modifier the arrows are shortcuts of the window.
    final keyboard = HardwareKeyboard.instance;
    if (delta == null ||
        keyboard.isMetaPressed ||
        keyboard.isShiftPressed ||
        keyboard.isControlPressed ||
        keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    if (event is! KeyUpEvent) _seekBy(delta);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final player = ref.watch(playerControllerProvider);
    final track = player.track;
    if (track == null) return const SizedBox.shrink();
    final total = Duration(milliseconds: track.durationMs);
    String at(Duration delta) {
      final ms = (player.position + delta).inMilliseconds;
      final clamped = ms.clamp(0, total.inMilliseconds);
      return '${Fmt.time(Duration(milliseconds: clamped))}'
          ' of ${Fmt.time(total)}';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 3,
      children: [
        Semantics(
          container: true,
          slider: true,
          label: 'Seek',
          value: at(Duration.zero),
          increasedValue: at(_step),
          decreasedValue: at(-_step),
          onIncrease: () => _seekBy(_step),
          onDecrease: () => _seekBy(-_step),
          child: Focus(
            debugLabel: 'seek',
            includeSemantics: false,
            onKeyEvent: _key,
            onFocusChange: (value) => setState(() => _focused = value),
            child: WaveFocusRing(
              visible: _focused,
              radius: 3,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                // This is the slider: the one inside only takes the pointer.
                child: ExcludeFocus(
                  child: ExcludeSemantics(
                    child: LiveWaveform(
                      duration: total > Duration.zero ? total : null,
                      waveformUrl: track.waveformUrl,
                      fallbackBars: track.waveform,
                      progress: player.progress,
                      buffered: player.bufferedFraction,
                      height: 28,
                      onSeek: ref
                          .read(playerControllerProvider.notifier)
                          .seekFraction,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(Fmt.time(player.position), style: context.type.numbers),
              Text(Fmt.time(total), style: context.type.numbers),
            ],
          ),
        ),
      ],
    );
  }
}
