import 'package:flutter/widgets.dart';

import 'wave_colors.dart';

/// Text styles of the redesign, all set in the bundled Geologica.
///
/// The weight goes through the variable `wght` axis; `fontWeight` carries the
/// nearest named weight for anything that only reads that.
@immutable
class WaveType {
  const WaveType._({
    required this.display,
    required this.title,
    required this.section,
    required this.body,
    required this.bodyStrong,
    required this.small,
    required this.numbers,
  });

  /// [high] colours headings and text, [mid] colours [small] and [numbers].
  factory WaveType.of({required Color high, required Color mid}) {
    final small = _style(13, 1.4, 450, FontWeight.w400, mid);
    return WaveType._(
      display: _style(46, 1.1, 650, FontWeight.w600, high, em: -0.025),
      title: _style(30, 1.15, 650, FontWeight.w600, high, em: -0.02),
      section: _style(18, 1.3, 650, FontWeight.w600, high),
      body: _style(14, 1.45, 450, FontWeight.w400, high),
      bodyStrong: _style(14, 1.45, 600, FontWeight.w600, high),
      small: small,
      numbers: small.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }

  static const String fontFamily = 'Geologica';

  /// System fonts for what Geologica lacks: `⌘ ⇧ ⌥ ⌃ ◆` and other scripts.
  /// Named so that each platform picks its own interface font first.
  static const List<String> fontFamilyFallback = [
    // macOS
    '.AppleSystemUIFont',
    // Windows
    'Segoe UI',
    'Segoe UI Symbol',
    // Linux
    'Noto Sans',
    'DejaVu Sans',
    'Noto Sans Symbols',
    'Noto Sans Symbols 2',
  ];

  final TextStyle display;
  final TextStyle title;
  final TextStyle section;
  final TextStyle body;
  final TextStyle bodyStrong;
  final TextStyle small;

  /// [small] with tabular figures, for columns and timers.
  final TextStyle numbers;

  static TextStyle _style(
    double size,
    double height,
    double wght,
    FontWeight weight,
    Color color, {
    double em = 0,
  }) => TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: size,
    height: height,
    fontWeight: weight,
    fontVariations: [FontVariation('wght', wght)],
    letterSpacing: em * size,
    color: color,
  );
}

extension WaveTypeContext on BuildContext {
  /// Text styles in the colours of the nearest theme.
  WaveType get type {
    final colors = this.colors;
    return WaveType.of(high: colors.textHi, mid: colors.textMid);
  }
}
