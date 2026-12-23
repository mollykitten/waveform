import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_type.dart';
import 'wave_pressable.dart';

/// The title of a section, with an optional "See all" on the right.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.trailing,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Sits at the right end, after the action.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final label = actionLabel;
    return Row(
      spacing: 12,
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.section,
            ),
          ),
        ),
        if (label != null)
          WavePressable(
            onTap: onAction,
            label: label,
            radius: 3,
            builder: (context, states) => SizedBox(
              height: 28,
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  style: context.type.small.copyWith(
                    color: states.hovered
                        ? context.colors.textHi
                        : context.colors.textMid,
                  ),
                ),
              ),
            ),
          ),
        ?trailing,
      ],
    );
  }
}
