import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wave_colors.dart';
import '../../../app/theme/wave_icons.dart';
import '../../../app/theme/wave_motion.dart';
import '../../../app/theme/wave_shape.dart';
import '../../../app/theme/wave_type.dart';
import '../../../core/audio/audio_output.dart';
import '../../../shared/ui/ui.dart';

/// The list of audio outputs, shown under the volume slider.
class AudioOutputPicker extends ConsumerWidget {
  const AudioOutputPicker({super.key, this.onAirPlay});

  /// Runs as the system's own AirPlay picker opens, to get out of its way.
  final VoidCallback? onAirPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final output = ref.watch(audioOutputProvider);
    final controller = ref.read(audioOutputProvider.notifier);
    final local = !output.airPlayActive;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (output.supported) ...[
          const _Note('Audio output'),
          _OutputRow(
            name: 'System default',
            icon: WaveIcons.speaker,
            selected: local && output.requestedUid == null,
            onTap: () => controller.selectDevice(null),
          ),
          for (final device in output.devices)
            _OutputRow(
              name: device.name,
              icon: switch (device.transport.toLowerCase()) {
                'bluetooth' => WaveIcons.bluetooth,
                'usb' => WaveIcons.usb,
                _ => WaveIcons.speaker,
              },
              selected: local && output.requestedUid == device.uid,
              onTap: () => controller.selectDevice(device.uid),
            ),
          _OutputRow(
            name: 'AirPlay…',
            icon: WaveIcons.airplay,
            selected: output.airPlayActive,
            onTap: () {
              controller.showAirPlay();
              onAirPlay?.call();
            },
          ),
          if (output.preservePlayer)
            const _Note(
              'Gapless and crossfade are paused for AirPlay. '
              'Select a local output to restore them.',
            ),
        ],
        if (output.message case final message?) _Note(_message(message)),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    child: Text(text, style: context.type.small),
  );
}

/// A menu row whose name may take several lines: devices differ at the end.
class _OutputRow extends StatelessWidget {
  const _OutputRow({
    required this.name,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return WavePressable(
      onTap: onTap,
      label: name,
      selected: selected,
      scale: 1,
      builder: (context, states) => AnimatedContainer(
        duration: WaveMotion.fade(context, WaveMotion.hover),
        constraints: const BoxConstraints(minHeight: 32),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: colors.textHi.withValues(alpha: states.hovered ? 0.09 : 0),
          borderRadius: BorderRadius.circular(WaveShape.radiusControl),
        ),
        child: Row(
          spacing: 10,
          children: [
            Icon(icon, size: 16, color: colors.textHi),
            Expanded(child: Text(name, style: context.type.body)),
            SizedBox(
              width: 16,
              child: selected
                  ? Icon(WaveIcons.check, size: 16, color: colors.textHi)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

String _message(String message) => switch (message) {
  'device_unavailable' =>
    'Saved output is disconnected. Using the system default until it returns.',
  'airplay_route_unverified' =>
    'AirPlay connection is not confirmed. Choose a receiver in AirPlay.',
  'no_output_device' => 'No audio output device is available.',
  'audio_output_unavailable' => 'Audio output selection is unavailable.',
  'no_active_player' || 'Play a track before opening the AirPlay picker.' =>
    'Play a track before opening the AirPlay picker.',
  'Audio output selection is unavailable in this build.' =>
    'Audio output selection is unavailable in this build.',
  'Output selection is unavailable on this platform. '
      'It is currently supported on macOS.' =>
    'Output selection is unavailable on this platform. '
        'It is currently supported on macOS.',
  _ => 'Could not change audio output. Please try again.',
};
