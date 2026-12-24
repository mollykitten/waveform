import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wave_colors.dart';
import '../../../app/theme/wave_icons.dart';
import '../../../app/theme/wave_type.dart';
import '../../../shared/ui/ui.dart';
import '../lyrics_shift.dart';

/// Moves the words of a track earlier or later by half a second.
class ShiftControl extends ConsumerWidget {
  const ShiftControl({super.key, required this.trackId});

  final String trackId;

  static const _labelWidth = 104.0;

  static String describe(Duration shift) {
    if (shift == Duration.zero) return 'As written';
    final seconds = shift.inMilliseconds.abs() / 1000;
    final number = seconds.toStringAsFixed(seconds % 1 == 0 ? 0 : 1);
    return '$number s ${shift.isNegative ? 'earlier' : 'later'}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shift = ref.watch(lyricsShiftProvider(trackId));
    final control = ref.read(lyricsShiftProvider(trackId).notifier);
    return WaveCard(
      padding: const EdgeInsets.all(4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          WaveIconButton(
            icon: WaveIcons.back,
            label: 'Words earlier',
            onTap: shift <= -LyricsShift.limit ? null : control.earlier,
          ),
          SizedBox(
            width: _labelWidth,
            child: WavePressable(
              onTap: shift == Duration.zero ? null : control.reset,
              label: shift == Duration.zero
                  ? describe(shift)
                  : '${describe(shift)}, reset',
              builder: (context, states) => Text(
                describe(shift),
                textAlign: TextAlign.center,
                style: context.type.numbers.copyWith(
                  color: context.colors.textHi,
                ),
              ),
            ),
          ),
          WaveIconButton(
            icon: WaveIcons.forward,
            label: 'Words later',
            onTap: shift >= LyricsShift.limit ? null : control.later,
          ),
        ],
      ),
    );
  }
}
