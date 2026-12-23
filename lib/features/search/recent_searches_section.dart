import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/shell/rail_section.dart';
import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_type.dart';
import '../../shared/ui/ui.dart';
import '../omnibox/omnibox_providers.dart';
import '../omnibox/recent_queries.dart';

/// What was searched for lately, for the right column.
class RecentSearchesSection extends ConsumerWidget {
  const RecentSearchesSection({super.key});

  void _search(BuildContext context, WidgetRef ref, String query) {
    // The search field in the top bar shows what the page shows.
    ref.read(omniboxControllerProvider).text = query;
    ref.read(omniboxQueryProvider.notifier).set(query);
    ref.read(recentQueriesProvider.notifier).add(query);
    context.go('/search?q=${Uri.encodeQueryComponent(query)}');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => RailSection(
    title: 'Recent searches',
    actionLabel: 'Clear',
    onAction: ref.read(recentQueriesProvider.notifier).clear,
    children: [
      for (final query in ref.watch(recentQueriesProvider))
        HoverRow(
          key: ValueKey(query),
          height: 36,
          onTap: () => _search(context, ref, query),
          child: Row(
            spacing: 12,
            children: [
              Icon(WaveIcons.clock, size: 16, color: context.colors.textMid),
              Expanded(
                child: Text(
                  query,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.body,
                ),
              ),
            ],
          ),
        ),
    ],
  );
}
