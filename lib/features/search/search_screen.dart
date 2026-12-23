import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/shell/page_frame.dart';
import '../../app/shell/queue_actions.dart';
import '../omnibox/recent_queries.dart';
import '../player/player_controller.dart';
import '../../app/shell/up_next_section.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_shape.dart';
import '../../core/api/feeds.dart';
import '../../core/api/soundcloud_api.dart';
import '../../shared/ui/ui.dart';
import '../library/widgets/page_parts.dart';
import '../library/widgets/row_skeleton.dart';
import '../omnibox/omnibox_providers.dart';
import 'recent_searches_section.dart';
import 'search_results.dart';

/// `/search?q=…`: what the search field in the top bar found.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, required this.query});

  final String query;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _scroll = ScrollController();
  SearchTab _tab = SearchTab.all;

  String get _query => widget.query.trim();

  @override
  void didUpdateWidget(SearchScreen old) {
    super.didUpdateWidget(old);
    if (old.query != widget.query) _toTop();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _toTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _show(SearchTab tab) {
    setState(() => _tab = tab);
    _toTop();
  }

  void _search() => ref.read(omniboxOpenProvider.notifier).open();

  @override
  Widget build(BuildContext context) {
    ref.watch(playerControllerProvider.select(queueOrder));
    final hasRail =
        ref.watch(recentQueriesProvider.select((all) => all.isNotEmpty)) ||
        ref.read(playerControllerProvider.notifier).upcomingTracks.isNotEmpty;
    return _page(hasRail);
  }

  Widget _page(bool hasRail) => PageFrame(
    // An empty column would be a line beside nothing.
    rail: hasRail
        ? const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [RecentSearchesSection(), UpNextSection()],
          )
        : null,
    child: _query.isEmpty
        ? EmptyState(
            icon: WaveIcons.search,
            title: 'Find tracks, people, playlists and albums',
            actionLabel: 'Search',
            onAction: _search,
          )
        : CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  WaveShape.pagePad,
                  pageTop,
                  WaveShape.pagePad,
                  pageBottom,
                ),
                sliver: SliverMainAxisGroup(
                  slivers: [
                    SliverToBoxAdapter(child: _tabs()),
                    _found(),
                  ],
                ),
              ),
            ],
          ),
  );

  Widget _tabs() => Padding(
    padding: const EdgeInsets.only(bottom: 22),
    child: WaveTabs(
      tabs: [for (final tab in SearchTab.values) tab.label],
      current: _tab.index,
      onSelect: (index) => _show(SearchTab.values[index]),
      trailing: switch (_tab) {
        SearchTab.playlists || SearchTab.albums => const ViewButton(),
        _ => null,
      },
    ),
  );

  Widget _found() {
    final found = ref.watch(searchProvider(_query));
    final results = found.value;
    return SliverSwap(
      id: (_query, _tab, results != null),
      sliver: results != null
          ? _results(results)
          : SliverToBoxAdapter(
              child: found.hasError
                  ? LoadFailed(
                      title: "Couldn't search SoundCloud",
                      state: found,
                      onRetry: () => ref.invalidate(searchProvider(_query)),
                    )
                  : _Skeleton(overview: _tab == SearchTab.all),
            ),
    );
  }

  Widget _results(SearchResults results) {
    if (_tab.countIn(results) == 0) {
      final others = SearchTab.all.countIn(results) > 0;
      return SliverToBoxAdapter(
        child: NothingFoundFor(
          query: _query,
          tab: _tab,
          onSearch: _search,
          onShowAll: others ? () => _show(SearchTab.all) : null,
        ),
      );
    }
    return _tab == SearchTab.all
        ? SliverToBoxAdapter(
            child: SearchOverview(
              results: results,
              query: _query,
              onSeeAll: _show,
            ),
          )
        : SearchList(results: results, tab: _tab);
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton({required this.overview});

  final bool overview;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 22,
    children: [
      if (overview)
        const WaveSkeleton(height: 148, radius: WaveShape.radiusPanel),
      const RowSkeletons(count: 7),
    ],
  );
}
