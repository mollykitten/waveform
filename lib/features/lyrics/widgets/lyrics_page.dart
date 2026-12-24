import 'package:flutter/material.dart';

import '../../../app/theme/wave_colors.dart';
import '../../../app/theme/wave_type.dart';

/// The column of lines, running out into the background at both ends.
class LyricsPage extends StatelessWidget {
  const LyricsPage({
    super.key,
    required this.children,
    required this.footer,
    this.controller,
    this.follows = true,
  });

  final List<Widget> children;
  final Widget footer;
  final ScrollController? controller;

  /// Leaves room for the first and the last line to reach [readingHeight].
  final bool follows;

  /// Where the current line sits, as a share of the height.
  static const readingHeight = 0.34;

  static const linePadding = EdgeInsets.symmetric(vertical: 10);
  static const _maxWidth = 860.0;
  static const _fade = 88.0;

  /// Large enough to read from across the room, smaller in a narrow window.
  static TextStyle styleOf(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final size = width >= 1360
        ? 40.0
        : width >= 1100
        ? 34.0
        : 28.0;
    return context.type.display.copyWith(
      fontSize: size,
      height: 1.2,
      letterSpacing: -0.02 * size,
    );
  }

  static double sideOf(double width) => width >= 720 ? 56 : 28;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final height = constraints.maxHeight;
      return Stack(
        children: [
          Positioned.fill(
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(
                context,
              ).copyWith(scrollbars: false),
              child: SingleChildScrollView(
                controller: controller,
                primary: false,
                padding: EdgeInsets.fromLTRB(
                  sideOf(constraints.maxWidth),
                  follows ? height * readingHeight : 40,
                  sideOf(constraints.maxWidth),
                  follows ? height * 0.4 : _fade,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: _maxWidth),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ...children,
                        const SizedBox(height: 40),
                        footer,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (follows) const _Edge(top: true),
          const _Edge(top: false),
        ],
      );
    },
  );
}

class _Edge extends StatelessWidget {
  const _Edge({required this.top});

  final bool top;

  @override
  Widget build(BuildContext context) {
    final color = context.colors.bg;
    return Positioned(
      top: top ? 0 : null,
      bottom: top ? null : 0,
      left: 0,
      right: 0,
      height: LyricsPage._fade,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: top ? Alignment.topCenter : Alignment.bottomCenter,
              end: top ? Alignment.bottomCenter : Alignment.topCenter,
              colors: [color, color.withValues(alpha: 0)],
            ),
          ),
        ),
      ),
    );
  }
}
