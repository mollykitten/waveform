import 'package:flutter/material.dart';

import '../../../app/theme/wave_icons.dart';
import '../../../app/theme/wave_shape.dart';
import '../../../shared/ui/ui.dart';

/// A field to narrow a list down, and what else changes the list.
class FilterBar extends StatelessWidget {
  const FilterBar({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.trailing = const [],
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: WaveShape.tileGap),
    child: Row(
      spacing: 10,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: WaveField(
                controller: controller,
                hint: hint,
                icon: WaveIcons.search,
                onChanged: onChanged,
              ),
            ),
          ),
        ),
        ...trailing,
      ],
    ),
  );
}

/// The list is not empty, only filtered down to nothing.
class NothingFound extends StatelessWidget {
  const NothingFound({super.key, required this.query, required this.onClear});

  final String query;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: WaveIcons.search,
    title: query.isEmpty ? 'Nothing here' : 'Nothing matches “$query”',
    actionLabel: 'Clear the filter',
    onAction: onClear,
  );
}
