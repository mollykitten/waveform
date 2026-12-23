import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/wave_icons.dart';
import '../ui/ui.dart';
import '../view_mode.dart';

/// Switches collections between tiles and a list.
class ViewToggle extends ConsumerWidget {
  const ViewToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(viewModeProvider);
    final set = ref.read(viewModeProvider.notifier).set;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        WaveIconButton(
          icon: WaveIcons.grid,
          label: 'Tiles',
          size: 18,
          box: 32,
          selected: mode == ViewMode.tiles,
          onTap: () => set(ViewMode.tiles),
        ),
        WaveIconButton(
          icon: WaveIcons.list,
          label: 'List',
          size: 18,
          box: 32,
          selected: mode == ViewMode.list,
          onTap: () => set(ViewMode.list),
        ),
      ],
    );
  }
}
