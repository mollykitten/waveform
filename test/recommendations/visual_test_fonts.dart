import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../support/package_fonts.dart';

/// Explicit local opt-in; ordinary test runs never produce visual evidence.
/// Create this ignored marker to regenerate the wave captures.
bool get waveVisualCaptureEnabled =>
    File('build/visual-review/.capture-wave').existsSync();

/// Registers the fonts the app ships: Geologica, both Phosphor weights and
/// Material Icons. System fallback fonts do not exist under flutter test, so
/// `⌘` and the like stay boxes in captures.
Future<void> installVisualTestFonts() async {
  await loadGeologica();
  await loadPhosphorFonts();
  final config =
      jsonDecode(await File('.dart_tool/package_config.json').readAsString())
          as Map<String, dynamic>;
  final icons = await File.fromUri(
    Uri.parse(
      '${config['flutterRoot']}/',
    ).resolve('bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'),
  ).readAsBytes();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(Future.value(ByteData.sublistView(icons)))).load();
}
