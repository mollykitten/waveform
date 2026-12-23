import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Split so that this file does not match its own search.
const _banned = [
  'App'
      'Colors',
  'WaveColors.'
      'dark',
];

void main() {
  test('widgets read colours from the theme', () {
    final offenders = [
      for (final entry in Directory('lib').listSync(recursive: true))
        if (entry is File &&
            entry.path.endsWith('.dart') &&
            !entry.uri.path.contains('lib/app/theme/') &&
            // These show both themes side by side by design.
            !entry.path.endsWith('lib/shared/ui/kit_screen.dart') &&
            !entry.path.endsWith('lib/features/settings/theme_picker.dart') &&
            _banned.any(entry.readAsStringSync().contains))
          entry.path,
    ];
    expect(offenders, isEmpty, reason: 'use context.colors in: $offenders');
  });
}
