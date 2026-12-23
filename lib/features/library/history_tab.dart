import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/wave_icons.dart';
import '../../core/api/oauth_token.dart';
import '../../shared/ui/ui.dart';
import '../../shared/widgets/track_row.dart';
import '../auth/login_dialog.dart';
import 'history_providers.dart';
import 'likes_query.dart';
import 'widgets/filter_bar.dart';
import 'widgets/growing_slivers.dart';
import 'widgets/page_parts.dart';
import 'widgets/row_skeleton.dart';

/// What was played last, as slivers of the library page.
class HistoryTab extends ConsumerStatefulWidget {
  const HistoryTab({super.key, required this.scroll});

  final ScrollController scroll;

  @override
  ConsumerState<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends ConsumerState<HistoryTab>
    with WidgetsBindingObserver {
  final _query = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.scroll.addListener(_loadMore);
    // Plays in SoundCloud's own clients since the list was read.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !ref.read(historyProvider).isInitial) _refresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.scroll.removeListener(_loadMore);
    _query.dispose();
    super.dispose();
  }

  Future<void> _refresh() => ref.read(historyProvider.notifier).refresh();

  void _loadMore() {
    if (!mounted || !widget.scroll.hasClients) return;
    final position = widget.scroll.position;
    // Early enough that the end is never seen.
    if (!position.hasContentDimensions || position.extentAfter > 800) return;
    ref.read(historyProvider.notifier).loadNext();
  }

  void _clear() => setState(_query.clear);

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(historyProvider);
    // A tall window may show the whole page: nothing to scroll, more to load.
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMore());

    if (history.tracks.isEmpty) {
      final waiting =
          history.isInitial || history.isLoadingMore || history.hasMore;
      return SliverSwap(
        id: waiting,
        sliver: SliverToBoxAdapter(
          child: waiting
              ? const RowSkeletons(count: 8)
              : history.error != null
              ? _failed(history.error!)
              : EmptyState(
                  icon: WaveIcons.history,
                  title: 'No history yet',
                  subtitle: 'Tracks you play appear here.',
                  actionLabel: 'Go explore',
                  onAction: () => context.go('/'),
                ),
        ),
      );
    }
    return SliverSwap(id: 'list', sliver: _list(history));
  }

  Widget _list(HistoryState history) {
    final tracks = [
      for (final track in history.tracks)
        if (trackMatches(track, _query.text)) track,
    ];
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: FilterBar(
            controller: _query,
            hint: 'Filter history',
            onChanged: (_) => setState(() {}),
          ),
        ),
        if (history.error != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: StatusLine(
                text: "Couldn't load history from SoundCloud.",
                onRetry: _refresh,
              ),
            ),
          ),
        if (tracks.isNotEmpty)
          SliverRows(
            itemExtent: trackRowExtent(context),
            count: tracks.length,
            builder: (_, i) => TrackRow(
              key: ValueKey(tracks[i].id),
              track: tracks[i],
              queue: tracks,
              showPlays: true,
            ),
          )
        // It may still turn up further back.
        else if (!history.hasMore)
          SliverToBoxAdapter(
            child: NothingFound(query: _query.text.trim(), onClear: _clear),
          ),
        if (history.isLoadingMore)
          const SliverToBoxAdapter(child: RowSkeletons(count: 3)),
      ],
    );
  }

  Widget _failed(Object error) {
    final expired = error is SessionExpiredException;
    return EmptyState(
      icon: WaveIcons.warning,
      title: expired
          ? 'Your session has expired'
          : "Couldn't load your history",
      subtitle: expired
          ? 'Sign in again to see your history.'
          : 'Check your connection and try again.',
      actionLabel: expired ? 'Sign in' : 'Try again',
      onAction: () async {
        if (expired) await showLoginDialog(context);
        if (mounted) await _refresh();
      },
    );
  }
}
