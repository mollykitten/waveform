import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/wave_type.dart';
import '../../../core/recommendations/models.dart';
import '../../../core/recommendations/providers.dart';
import '../../../shared/ui/ui.dart';
import '../../../shared/widgets/cover_tone.dart';
import '../../player/player_controller.dart';
import '../../recommendations/wave_controller.dart';
import '../../recommendations/widgets/wave_footer.dart' show waveFailureText;
import '../../recommendations/widgets/wave_ribbon.dart';

/// My wave at the top of the home page: the button plays it, the rest of the
/// tile opens its page. The picture stands still.
class WaveTile extends ConsumerStatefulWidget {
  const WaveTile({super.key, required this.height});

  final double height;

  @override
  ConsumerState<WaveTile> createState() => _WaveTileState();
}

class _WaveTileState extends ConsumerState<WaveTile> {
  static const double _button = 54;

  bool _starting = false;

  Future<void> _start() async {
    if (_starting ||
        ref.read(waveControllerProvider).discovering ||
        ref.read(recommendationsProvider).busy) {
      return;
    }
    final wave = ref.read(waveControllerProvider.notifier);
    setState(() => _starting = true);
    try {
      await wave.start();
    } finally {
      if (mounted) setState(() => _starting = false);
    }
    if (!mounted) return;
    final failure = ref.read(recommendationsProvider).error;
    if (failure == null || failure == WaveFailure.cancelled) return;
    showToast(
      context,
      waveFailureText(failure),
      action: (label: 'Try again', onTap: () => _retry(wave)),
    );
  }

  /// The toast can outlive the tile.
  void _retry(WaveController wave) => mounted ? _start() : wave.start();

  @override
  Widget build(BuildContext context) {
    final wave = ref.watch(waveControllerProvider);
    final (id, playing) = ref.watch(
      playerControllerProvider.select((p) => (p.track?.id, p.isPlaying)),
    );
    final onAir =
        wave.active &&
        id != null &&
        ref.read(waveControllerProvider.notifier).ownsTrack(id);
    return SizedBox(
      height: widget.height,
      child: Stack(
        children: [
          Positioned.fill(
            child: WaveCard(
              padding: EdgeInsets.zero,
              semanticLabel: 'Open My wave',
              onTap: () => context.go('/recommendations'),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const CoverTone(child: WaveRibbon.still()),
                  Positioned(
                    left: 18,
                    bottom: 14,
                    child: Text(
                      'My wave',
                      style: context.type.section.copyWith(fontSize: 20),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: widget.height * ribbonCentre - _button / 2,
            child: Center(
              child: WavePlayButton(
                playing: onAir && playing,
                loading: !onAir && (_starting || wave.discovering),
                size: _button,
                accent: true,
                label: onAir && playing ? 'Pause My wave' : 'Play My wave',
                onTap: onAir
                    ? ref.read(playerControllerProvider.notifier).toggle
                    : _start,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
