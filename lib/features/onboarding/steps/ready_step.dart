import 'package:flutter/material.dart';

import '../../../app/theme/wave_icons.dart';
import '../../../shared/ui/ui.dart';
import '../../settings/theme_picker.dart';
import 'step_layout.dart';

/// Step 5: choose the theme and go.
class ReadyStep extends StatelessWidget {
  const ReadyStep({super.key, required this.onFinish});

  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: stepPadding,
      child: Column(
        children: [
          const StepTitle(
            'Pick a look and press play',
            align: TextAlign.center,
          ),
          const SizedBox(height: 12),
          const StepText(
            'You can change the theme any time in Settings.',
            align: TextAlign.center,
          ),
          const SizedBox(height: 22),
          const ThemePicker(spacing: 24, labels: CrossAxisAlignment.center),
          const SizedBox(height: 26),
          WaveButton(
            label: 'Start listening',
            icon: WaveIcons.play,
            kind: WaveButtonKind.primary,
            height: 44,
            onTap: onFinish,
          ),
        ],
      ),
    ),
  );
}
