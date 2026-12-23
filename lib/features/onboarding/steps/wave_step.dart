import 'package:flutter/material.dart';

import '../../../app/theme/wave_colors.dart';
import '../../../app/theme/wave_type.dart';
import 'step_layout.dart';

/// Step 3: how My wave picks tracks. The wave itself and the colours of a
/// cover come from the screen, which carries them over from step 1.
class WaveStep extends StatelessWidget {
  const WaveStep({super.key});

  static const _points = [
    (
      'Starts from what you like',
      'Real SoundCloud tracks close to your likes.',
    ),
    ('Skips steer it', 'A track marked Not for me stays away for a while.'),
    ('Stays on this computer', 'What My wave remembers is stored only here.'),
  ];

  @override
  Widget build(BuildContext context) => Padding(
    padding: stepPadding,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        const StepTitle('A queue that never runs dry', align: TextAlign.center),
        const SizedBox(height: 26),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 36,
            children: [
              for (final (title, text) in _points)
                Expanded(
                  child: _Point(title: title, text: text),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
      ],
    ),
  );
}

class _Point extends StatelessWidget {
  const _Point({required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      spacing: 2,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: context.type.bodyStrong,
        ),
        Text(
          text,
          textAlign: TextAlign.center,
          style: context.type.body.copyWith(color: context.colors.textMid),
        ),
      ],
    ),
  );
}
