import 'package:flutter/material.dart';

import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_type.dart';

/// A round picture of a person, or their initial on a colour of their own.
class WaveAvatar extends StatelessWidget {
  const WaveAvatar({
    super.key,
    required this.name,
    this.image,
    this.size = 32,
    this.ringColor,
  });

  final String name;

  /// The kit does not know the network; pass a cached provider.
  final ImageProvider? image;
  final double size;

  /// A 2 px ring that separates an avatar from a waveform under it.
  final Color? ringColor;

  /// Dark enough for a white initial, the same in both themes.
  static const colors = [
    Color(0xFF7A4FA3),
    Color(0xFF2B6FB0),
    Color(0xFF59646B),
    Color(0xFFA8442F),
    Color(0xFF8A5D00),
    Color(0xFF2F7D5B),
  ];

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final initial = trimmed.isEmpty
        ? '?'
        : trimmed.characters.first.toUpperCase();
    final seed = trimmed.codeUnits.fold(0, (sum, unit) => sum + unit);
    final fallback = ColoredBox(
      color: colors[seed % colors.length],
      child: Center(
        child: Text(
          initial,
          textScaler: TextScaler.noScaling,
          style: context.type.bodyStrong.copyWith(
            color: Colors.white,
            fontSize: (size * 0.4).clamp(13, 40).toDouble(),
            height: 1,
          ),
        ),
      ),
    );
    final picture = image;
    return Semantics(
      image: true,
      label: name,
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: ringColor == null
              ? null
              : [BoxShadow(color: ringColor!, spreadRadius: 2)],
        ),
        child: ClipOval(
          child: picture == null
              ? fallback
              : Image(
                  image: picture,
                  fit: BoxFit.cover,
                  frameBuilder: (context, child, frame, sync) => sync
                      ? child
                      : AnimatedSwitcher(
                          duration: WaveMotion.fade(
                            context,
                            WaveMotion.popover,
                          ),
                          child: frame == null ? fallback : child,
                        ),
                  errorBuilder: (_, _, _) => fallback,
                ),
        ),
      ),
    );
  }
}
