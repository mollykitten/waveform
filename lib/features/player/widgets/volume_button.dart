import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wave_icons.dart';
import '../../../app/theme/wave_type.dart';
import '../../../core/audio/audio_output.dart';
import '../../../shared/ui/ui.dart';
import '../player_controller.dart';
import 'audio_output_picker.dart';

typedef _Volume = ({double volume, bool muted});

_Volume _select(PlayerState p) => (volume: p.volume, muted: p.muted);

extension on _Volume {
  bool get silent => muted || volume == 0;
  String get percent => '${(volume * 100).round()}%';
  IconData get icon => silent ? WaveIcons.volumeMute : WaveIcons.volume;
}

/// Opens the volume slider and the outputs. The scroll wheel turns the volume
/// without opening anything.
class VolumeButton extends ConsumerWidget {
  const VolumeButton({super.key});

  void _wheel(WidgetRef ref, PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      final volume = ref.read(playerControllerProvider).volume;
      ref
          .read(playerControllerProvider.notifier)
          .setVolume((volume - event.scrollDelta.dy * 0.005).clamp(0, 1));
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final volume = ref.watch(playerControllerProvider.select(_select));
    final output = ref.watch(audioOutputProvider);
    final level = volume.muted ? 'Muted' : 'Volume ${volume.percent}';
    final label = output.supported
        ? '$level, audio output: ${output.selectedName}'
        : level;
    return Listener(
      onPointerSignal: (event) => _wheel(ref, event),
      child: WavePopover(
        width: 280,
        anchor: (context, open) => WaveIconButton(
          icon: volume.icon,
          label: label,
          size: 18,
          box: 34,
          onTap: open,
        ),
        content: (_) => const _VolumePanel(),
      ),
    );
  }
}

class _VolumePanel extends ConsumerWidget {
  const _VolumePanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final volume = ref.watch(playerControllerProvider.select(_select));
    final player = ref.read(playerControllerProvider.notifier);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Row(
          spacing: 8,
          children: [
            WaveIconButton(
              icon: volume.icon,
              label: volume.muted ? 'Unmute' : 'Mute',
              box: 32,
              onTap: player.toggleMute,
            ),
            Expanded(
              child: WaveSlider(
                value: volume.muted ? 0 : volume.volume,
                label: 'Volume',
                onChanged: player.setVolume,
              ),
            ),
            SizedBox(
              width: 40,
              child: Text(
                volume.muted ? '0%' : volume.percent,
                textAlign: TextAlign.end,
                style: context.type.numbers,
              ),
            ),
          ],
        ),
        AudioOutputPicker(onAirPlay: () => Navigator.of(context).pop()),
      ],
    );
  }
}
