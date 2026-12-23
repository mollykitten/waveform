import 'package:flutter/material.dart';

import '../../shared/ui/ui.dart';
import 'shell_layout.dart';

/// A titled block of the right column. It carries its own gap below, so a
/// hidden section leaves no hole; without [children] it takes no room at all.
///
/// [children] are rows with 8 of their own padding, like `HoverRow`, so that
/// their contents line up with the title while the wash sticks out.
class RailSection extends StatelessWidget {
  const RailSection({
    super.key,
    required this.title,
    required this.children,
    this.actionLabel,
    this.onAction,
  });

  static const double gapBelow = 26;

  final String title;
  final List<Widget> children;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: gapBelow),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: ShellLayout.rowInset,
            ),
            child: SectionHeader(
              title: title,
              actionLabel: actionLabel,
              onAction: onAction,
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ],
      ),
    );
  }
}
