import 'dart:io';

import 'package:flutter/material.dart';

import '../../../app/theme/wave_colors.dart';
import '../../../app/theme/wave_type.dart';
import '../../../shared/ui/ui.dart';
import 'step_layout.dart';

/// Step 4: the five shortcuts worth knowing first.
class ShortcutsStep extends StatelessWidget {
  const ShortcutsStep({super.key});

  @override
  Widget build(BuildContext context) {
    final mod = Platform.isMacOS ? '⌘' : 'Ctrl';
    final shift = Platform.isMacOS ? '⇧' : 'Shift';
    final rows = [
      ('Search anything', [mod, 'K']),
      ('Play or pause', ['Space']),
      ('Seek 5 seconds', ['←', '→']),
      ('Volume', [shift, '↑', '↓']),
      ('Your likes', [mod, 'L']),
    ];
    return TwoColumns(
      left: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          StepTitle('Hands stay on the keys'),
          StepText(
            'One bar finds everything. Paste a SoundCloud link into it to '
            'jump straight there. Media keys work too.',
          ),
        ],
      ),
      right: Column(
        children: [
          for (final (i, (label, keys)) in rows.indexed)
            _Shortcut(label: label, keys: keys, first: i == 0),
        ],
      ),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.label,
    required this.keys,
    required this.first,
  });

  final String label;
  final List<String> keys;
  final bool first;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Container(
      height: 50,
      decoration: BoxDecoration(
        border: first
            ? null
            : Border(top: BorderSide(color: context.colors.line)),
      ),
      child: Row(
        spacing: 6,
        children: [
          Expanded(child: Text(label, style: context.type.body)),
          for (final key in keys) WaveKey(label: key),
        ],
      ),
    ),
  );
}
