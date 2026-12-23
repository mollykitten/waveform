import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// Registers the app's real fonts: `flutter_test` otherwise draws every glyph
/// with its box font, which makes width and pixel checks meaningless.
Future<void> loadGeologica() =>
    _load('Geologica', File('assets/fonts/Geologica[CRSV,SHRP,slnt,wght].ttf'));

/// Both Phosphor weights used by `WaveIcons`.
Future<void> loadPhosphorFonts() async {
  final config =
      jsonDecode(await File('.dart_tool/package_config.json').readAsString())
          as Map<String, dynamic>;
  final package = (config['packages'] as List<dynamic>)
      .cast<Map<String, dynamic>>()
      .firstWhere((p) => p['name'] == 'phosphoricons_flutter');
  final root = Uri.parse('${package['rootUri']}/');
  const files = {
    'PhosphorRegular': 'lib/fonts/Phosphor.ttf',
    'PhosphorFill': 'lib/fonts/Phosphor-Fill.ttf',
  };
  for (final font in files.entries) {
    await _load(
      'packages/phosphoricons_flutter/${font.key}',
      File.fromUri(root.resolve(font.value)),
    );
  }
}

Future<void> _load(String family, File file) async {
  final bytes = await file.readAsBytes();
  await (FontLoader(
    family,
  )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
}
