import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;

import 'lrc_parser.dart';
import 'lyrics.dart';

/// The words on a Genius song page, or null when it has none.
Lyrics? parseGeniusPage(String source, Uri page) {
  final text = StringBuffer();
  final blocks = html
      .parse(source)
      .querySelectorAll('[data-lyrics-container="true"]');
  for (final block in blocks) {
    // Contributors, the menu of translations, the description.
    for (final extra in block.querySelectorAll(
      '[data-exclude-from-selection="true"], button, svg, script, style',
    )) {
      extra.remove();
    }
    _write(block, text);
    text.write('\n');
  }
  final lines = parsePlain('$text').lines;
  return lines.isEmpty ? null : Lyrics(lines: lines, page: page);
}

void _write(Node node, StringBuffer text) {
  for (final child in node.nodes) {
    switch (child) {
      case Text():
        // A line of the source is not a line of the song; `br` is.
        text.write(child.data.replaceAll(RegExp(r'\s+'), ' '));
      case Element(localName: 'br'):
        text.write('\n');
      case Element():
        _write(child, text);
    }
  }
}
