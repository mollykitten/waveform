import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Split so that this file does not match its own search.
const _banned = [
  'App'
      'Colors',
  'WaveColors.'
      'dark',
];

/// Files that need the colours of a theme other than the current one.
const _bothThemes = [
  // Shows every control in both themes.
  'lib/shared/ui/kit_screen.dart',
  // Previews of the themes to choose from.
  'lib/features/settings/theme_picker.dart',
  // The brand orange, also where the cover has replaced the accent.
  'lib/features/recommendations/widgets/wave_ribbon.dart',
  // The scrim stays dark in both themes.
  'lib/features/shortcuts/shortcuts_overlay.dart',
];

void main() {
  test('widgets read colours from the theme', () {
    final offenders = [
      for (final entry in Directory('lib').listSync(recursive: true))
        if (entry is File &&
            entry.path.endsWith('.dart') &&
            !entry.uri.path.contains('lib/app/theme/') &&
            !_bothThemes.any(entry.uri.path.endsWith) &&
            _banned.any(entry.readAsStringSync().contains))
          entry.path,
    ];
    expect(offenders, isEmpty, reason: 'use context.colors in: $offenders');
  });
}
