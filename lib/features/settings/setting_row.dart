import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_type.dart';

/// One setting: what it is on the left, its control on the right, a line above.
/// In a narrow column the control goes under the text.
class SettingRow extends StatelessWidget {
  const SettingRow({
    super.key,
    required this.title,
    this.caption,
    this.leading,
    this.trailing,
  });

  final String title;
  final String? caption;
  final Widget? leading;
  final Widget? trailing;

  static const _stackBelow = 420.0;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final caption = this.caption;
    final leading = this.leading;
    final trailing = this.trailing;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: type.bodyStrong,
        ),
        if (caption != null)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Text(caption, style: type.small),
          ),
      ],
    );
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.colors.line)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stacked =
              trailing != null && constraints.maxWidth < _stackBelow;
          final row = Row(
            children: [
              if (leading != null) ...[leading, const SizedBox(width: 16)],
              Expanded(child: text),
              if (trailing != null && !stacked) ...[
                const SizedBox(width: 24),
                trailing,
              ],
            ],
          );
          if (!stacked) return row;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [row, trailing],
          );
        },
      ),
    );
  }
}
