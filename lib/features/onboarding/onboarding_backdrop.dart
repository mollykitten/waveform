import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';
import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_motion.dart';
import '../recommendations/widgets/wave_ribbon.dart';
import '../settings/sample_cover.dart';

/// Moves everything below to the colours of an example cover and back.
class CoverSample extends StatelessWidget {
  const CoverSample({
    super.key,
    required this.on,
    required this.duration,
    required this.child,
  });

  final bool on;
  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = context.colors;
    return TweenAnimationBuilder(
      tween: Tween(end: on ? 1.0 : 0.0),
      duration: duration,
      curve: WaveMotion.easeOut,
      child: child,
      builder: (context, amount, child) => Theme(
        data: amount == 0
            ? theme
            : AppTheme.of(
                base.lerp(sampleCoverColors(theme.brightness), amount),
                theme.brightness,
              ),
        child: child!,
      ),
    );
  }
}

/// The wave behind steps 1 and 3. One widget for the whole tour, so its
/// threads flow from one step into the other instead of starting again.
class OnboardingWave extends StatelessWidget {
  const OnboardingWave({
    super.key,
    required this.visible,
    required this.showPlay,
    required this.duration,
  });

  final bool visible;

  /// Shows what the wave parts around. A picture, not a button.
  final bool showPlay;
  final Duration duration;

  static const _share = 0.76;
  static const _play = 92.0;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: duration,
        curve: WaveMotion.easeOut,
        child: TickerMode(
          enabled: visible,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final height = constraints.maxHeight * _share;
              return Stack(
                children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: height,
                    child: WaveRibbon(open: visible, playing: true),
                  ),
                  Positioned(
                    top: height * ribbonCentre - _play / 2,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: AnimatedOpacity(
                        opacity: showPlay ? 1 : 0,
                        duration: duration,
                        child: const _PlayPicture(size: _play),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

class _PlayPicture extends StatelessWidget {
  const _PlayPicture({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: context.colors.textHi,
      shape: BoxShape.circle,
    ),
    child: Icon(WaveIcons.play, size: size / 3, color: context.colors.bg),
  );
}
