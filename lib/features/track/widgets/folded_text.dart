import 'package:flutter/material.dart';

import '../../../app/theme/wave_colors.dart';
import '../../../app/theme/wave_type.dart';
import '../../../shared/ui/ui.dart';
import '../../../shared/widgets/selectable_block.dart';

/// Selectable text with links that shows [lines] of itself until asked for
/// the rest.
class FoldedText extends StatefulWidget {
  const FoldedText(this.text, {super.key, required this.lines, this.style});

  final String text;
  final int lines;

  /// `body` by default.
  final TextStyle? style;

  @override
  State<FoldedText> createState() => _FoldedTextState();
}

class _FoldedTextState extends State<FoldedText> {
  bool _open = false;

  bool _overflows(BuildContext context, TextStyle style, double width) {
    final painter = TextPainter(
      text: TextSpan(text: widget.text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: widget.lines,
    )..layout(maxWidth: width);
    final overflows = painter.didExceedMaxLines;
    painter.dispose();
    return overflows;
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style ?? context.type.body;
    return LayoutBuilder(
      builder: (context, constraints) {
        final long = _overflows(context, style, constraints.maxWidth);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SelectableBlock(
              child: DefaultTextStyle.merge(
                maxLines: long && !_open ? widget.lines : null,
                overflow: long && !_open
                    ? TextOverflow.ellipsis
                    : TextOverflow.clip,
                child: LinkifiedText(
                  widget.text,
                  style: style,
                  linkColor: context.colors.textHi,
                ),
              ),
            ),
            if (long)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: WaveLink(
                  text: _open ? 'Show less' : 'Show more',
                  onTap: () => setState(() => _open = !_open),
                ),
              ),
          ],
        );
      },
    );
  }
}
