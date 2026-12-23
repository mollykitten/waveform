import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Screens are assembled from `lib/shared/ui/`; this keeps them from drawing
/// their own controls.
///
/// Files that have not been redone yet. Remove a file once it is clean: the
/// test fails on an entry that no longer breaks a rule. Do not add to it.
const _notRedone = <String>{
  'lib/features/artist/artist_screen.dart',
  'lib/features/auth/login_dialog.dart',
  'lib/features/feed/feed_screen.dart',
  'lib/features/feed/widgets/feed_post_card.dart',
  'lib/features/home/widgets/track_feed_card.dart',
  'lib/features/library/library_screen.dart',
  'lib/features/omnibox/omnibox_dropdown.dart',
  'lib/features/onboarding/onboarding_kit.dart',
  'lib/features/onboarding/onboarding_screen.dart',
  'lib/features/onboarding/steps/ready_step.dart',
  'lib/features/onboarding/steps/shortcuts_step.dart',
  'lib/features/onboarding/steps/step_layout.dart',
  'lib/features/onboarding/steps/wave_step.dart',
  'lib/features/onboarding/steps/welcome_step.dart',
  'lib/features/player/widgets/audio_output_picker.dart',
  'lib/features/player/widgets/bottom_player.dart',
  'lib/features/playlist/playlist_screen.dart',
  'lib/features/queue/queue_panel.dart',
  'lib/features/recommendations/recommendations_screen.dart',
  'lib/features/recommendations/wave_controls.dart',
  'lib/features/recommendations/widgets/wave_energy.dart',
  'lib/features/recommendations/widgets/wave_hero.dart',
  'lib/features/search/search_screen.dart',
  'lib/features/settings/settings_screen.dart',
  'lib/features/shortcuts/shortcuts_overlay.dart',
  'lib/features/stats/stats_screen.dart',
  'lib/features/track/track_screen.dart',
};

/// Painters that draw data and may use the canvas as they like.
final _dataPainter = RegExp(
  r'class\s+_?\w*(Waveform|Heatmap)\w*Painter\s+extends\s+CustomPainter',
);

/// A line with this comment may keep a number that is not an animation.
const _notMotion = '// not motion';

final _rules = <String, RegExp>{
  'a colour by value (use context.colors)': RegExp(r'\bColor\(0x'),
  'a material colour (use context.colors)': RegExp(
    r'\bColors\.(?!transparent\b)',
  ),
  'its own text style (use context.type)': RegExp(
    r'\bTextStyle\(|\bGoogleFonts\b',
  ),
  'a material icon (use WaveIcons)': RegExp(r'\bIcons\.'),
  'a raw gesture or ink (use WavePressable)': RegExp(
    r'\b(GestureDetector|InkWell|InkResponse)\b|\bMaterial\(',
  ),
  'a material button (use WaveButton)': RegExp(
    r'\b(Text|Filled|Outlined|Elevated|Icon|FloatingAction|PopupMenu|'
    r'Dropdown)Button\b',
  ),
  'a material control (use the kit)': RegExp(
    r'\b(Slider|Switch|Checkbox|Radio|TextField|TextFormField)'
    r'(\.\w+)?\s*[<(]',
  ),
  'a material dialog or menu (use showWaveDialog, showWaveMenu)': RegExp(
    r'\b(Dialog|AlertDialog|SimpleDialog)(\.\w+)?\(|'
    r'\bshow(General)?(Dialog|Menu)\s*[<(]',
  ),
  'a shadow (the kit owns them)': RegExp(r'\bBoxShadow\b'),
};

final _duration = RegExp(r'\bDuration\(\s*milliseconds:\s*\d');
final _usesWidgets = RegExp(
  r'''import\s+['"]package:flutter/(material|widgets|cupertino)\.dart''',
);

/// The source without comments and without the data painters.
List<String> _code(String source) {
  var text = source.replaceAllMapped(
    RegExp(r'/\*.*?\*/', dotAll: true),
    (m) => '\n' * '\n'.allMatches(m[0]!).length,
  );
  for (
    var match = _dataPainter.firstMatch(text);
    match != null;
    match = _dataPainter.firstMatch(text)
  ) {
    var depth = 0;
    var end = text.indexOf('{', match.end);
    do {
      if (text[end] == '{') depth++;
      if (text[end] == '}') depth--;
      end++;
    } while (depth > 0 && end < text.length);
    final lines = '\n'.allMatches(text.substring(match.start, end)).length;
    text = text.replaceRange(match.start, end, '\n' * lines);
  }
  return [
    for (final line in text.split('\n'))
      if (line.contains(_notMotion))
        ''
      else
        // Not the two slashes of a URL.
        line.replaceFirst(RegExp(r'(?<!:)//.*$'), ''),
  ];
}

/// What [source] breaks, as `line: rule`.
List<String> violations(String source) {
  final lines = _code(source);
  final text = lines.join('\n');
  int lineOf(int offset) =>
      '\n'.allMatches(text.substring(0, offset)).length + 1;
  return [
    for (final MapEntry(key: name, value: rule) in _rules.entries)
      for (final match in rule.allMatches(text))
        '${lineOf(match.start)}: $name',
    // Timers of controllers are not animations.
    if (_usesWidgets.hasMatch(source))
      for (final match in _duration.allMatches(text))
        '${lineOf(match.start)}: a duration by number (use WaveMotion)',
  ];
}

Map<String, List<String>> _scan() => {
  for (final file
      in Directory('lib/features')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart')))
    file.path.replaceAll(r'\', '/'): violations(file.readAsStringSync()),
};

void main() {
  test('screens that were redone use only the kit', () {
    final broken = [
      for (final MapEntry(key: path, value: found) in _scan().entries)
        if (!_notRedone.contains(path))
          for (final violation in found) '$path:$violation',
    ];
    expect(broken, isEmpty, reason: 'assemble screens from lib/shared/ui');
  });

  test('the list of files left to redo has nothing clean or gone', () {
    final found = _scan();
    expect([
      for (final path in _notRedone)
        if (found[path]?.isEmpty ?? true) path,
    ], isEmpty);
  });

  test('every rule catches its own example', () {
    const examples = [
      'final c = Color(0xFF000000);',
      'color: Colors.red,',
      'style: TextStyle(fontSize: 11),',
      'style: GoogleFonts.inter(),',
      'Icon(Icons.close)',
      'GestureDetector(onTap: go)',
      'InkWell(onTap: go)',
      'Material(child: x)',
      'TextButton(onPressed: go)',
      'IconButton.filled(onPressed: go)',
      'Slider(value: 1)',
      'Switch.adaptive(value: true)',
      'TextField()',
      'AlertDialog(title: t)',
      'Dialog(child: x)',
      'showDialog<void>(context: context)',
      'showMenu(context: context)',
      'BoxShadow(blurRadius: 4)',
      "import 'package:flutter/material.dart';\n"
          'const d = Duration(milliseconds: 200);',
    ];
    for (final example in examples) {
      expect(violations(example), hasLength(1), reason: example);
    }
  });

  test('the kit, comments, painters and timers pass', () {
    const allowed = [
      'WaveSlider(value: 1) WaveSwitch(value: on) WaveIconButton(icon: i)',
      'Icon(WaveIcons.close, color: Colors.transparent)',
      'color: context.colors.textHi, style: context.type.body,',
      'showWaveDialog<bool>(context) showWaveMenu(context)',
      'switch (state) { case 1: }',
      '// Colors.red and https://example.com',
      '/* InkWell */',
      'const poll = Duration(milliseconds: 600);',
      "import 'package:flutter/material.dart';\n"
          'Timer(const Duration(milliseconds: 250), go); // not motion',
      'class _HeatmapPainter extends CustomPainter {\n'
          '  void paint() { final c = Color(0xFF000000); }\n}',
    ];
    for (final example in allowed) {
      expect(violations(example), isEmpty, reason: example);
    }
  });
}
