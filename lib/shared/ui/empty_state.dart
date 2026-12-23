import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_type.dart';
import 'wave_button.dart';

/// One sentence and one action in place of an empty or failed section.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Icon(icon, size: 32, color: context.colors.textMid),
            Text(
              title,
              textAlign: TextAlign.center,
              style: context.type.bodyStrong,
            ),
            if (subtitle != null)
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: context.type.small,
              ),
            if (actionLabel != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: WaveButton(label: actionLabel!, onTap: onAction),
              ),
          ],
        ),
      ),
    ),
  );
}
