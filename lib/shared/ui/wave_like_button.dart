import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_shape.dart';
import 'wave_pressable.dart';
import 'wave_tooltip.dart';

/// The heart. It springs once when liked and simply goes out when unliked.
class WaveLikeButton extends StatefulWidget {
  const WaveLikeButton({
    super.key,
    required this.liked,
    this.onTap,
    this.size = 20,
    this.box = 36,
    this.label,
  });

  final bool liked;
  final VoidCallback? onTap;
  final double size;
  final double box;

  /// What a screen reader says; "Like" or "Unlike" by default. The tooltip is
  /// always the short one.
  final String? label;

  @override
  State<WaveLikeButton> createState() => _WaveLikeButtonState();
}

class _WaveLikeButtonState extends State<WaveLikeButton>
    with SingleTickerProviderStateMixin {
  /// The scale of the heart itself, so a change of mind starts from here.
  late final AnimationController _pop = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );

  @override
  void didUpdateWidget(WaveLikeButton old) {
    super.didUpdateWidget(old);
    if (old.liked == widget.liked) return;
    if (WaveMotion.reduced(context) || WaveInput.keyboard) {
      _pop.value = 1;
    } else if (widget.liked) {
      _pop
          .animateTo(
            1.18,
            duration: WaveMotion.press,
            curve: WaveMotion.easeOut,
          )
          .then((_) => _settle());
    } else {
      _settle();
    }
  }

  void _settle() =>
      _pop.animateTo(1, duration: WaveMotion.popover, curve: Curves.easeInOut);

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final action = widget.liked ? 'Unlike' : 'Like';
    return WaveTooltip(
      message: action,
      child: WavePressable(
        onTap: widget.onTap,
        label: widget.label ?? action,
        toggled: widget.liked,
        builder: (context, states) => AnimatedContainer(
          duration: WaveMotion.fade(context, WaveMotion.hover),
          width: widget.box,
          height: widget.box,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.textHi.withValues(alpha: states.hovered ? 0.07 : 0),
            borderRadius: BorderRadius.circular(WaveShape.radiusControl),
          ),
          child: ScaleTransition(
            scale: _pop,
            child: AnimatedSwitcher(
              duration: WaveMotion.fade(context, WaveMotion.hover),
              child: Icon(
                widget.liked ? WaveIcons.heartFill : WaveIcons.heart,
                key: ValueKey(widget.liked),
                size: widget.size,
                color: widget.liked || states.hovered
                    ? colors.textHi
                    : colors.textMid,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
