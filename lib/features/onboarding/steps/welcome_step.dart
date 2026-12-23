import 'package:flutter/material.dart';

import '../../../shared/ui/ui.dart';
import 'step_layout.dart';

/// Step 1: the name under the wave.
class WelcomeStep extends StatelessWidget {
  const WelcomeStep({super.key, required this.onNext});

  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) => Padding(
    padding: stepPadding,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        const StepTitle('Waveform', size: 52),
        const SizedBox(height: 12),
        const StepText(
          'A desktop client for the SoundCloud you already follow.',
          align: TextAlign.center,
        ),
        const SizedBox(height: 20),
        WaveButton(
          label: 'Get started',
          kind: WaveButtonKind.primary,
          height: 44,
          onTap: onNext,
        ),
        const SizedBox(height: 12),
      ],
    ),
  );
}
