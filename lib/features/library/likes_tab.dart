import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/wave_icons.dart';
import '../../core/api/feeds.dart';
import '../../core/api/liked_tracks.dart';
import '../../core/api/me_likes.dart';
import '../../core/api/oauth_token.dart';
import '../../core/log/talker.dart';
import '../../shared/models/track.dart';
import '../../shared/ui/ui.dart';
import '../../shared/view_mode.dart';
import '../../shared/widgets/track_row.dart';
import '../auth/login_dialog.dart';
import '../player/player_controller.dart';
import 'likes_providers.dart';
import 'likes_query.dart';
import 'widgets/cover_tiles.dart';
import 'widgets/filter_bar.dart';
import 'widgets/like_tile.dart';
import 'widgets/growing_slivers.dart';
import 'widgets/page_parts.dart';
import 'widgets/row_skeleton.dart';

/// Reads the newest likes again without disturbing the list; [full] also
/// rereads the set behind the hearts.
void refreshLikes(WidgetRef ref, {bool full = false}) {
  final liked = ref.read(likedTracksProvider.notifier);
  final log = ref.read(talkerProvider);
  (full ? liked.reload() : liked.syncRecent()).catchError((
    Object e,
    StackTrace st,
  ) {
    log.warning('likes sync failed', e, st);
  });
  ref.read(meLikesPagedProvider.notifier).refresh();
}

/// How many likes there are and what one can do with all of them.
class LikesHeading extends ConsumerWidget {
  const LikesHeading({super.key});

  String? _subtitle(LikesPageState likes, int? total) {
    final loaded = likes.tracks.length;
    if (loaded == 0) return null;
    if (!likes.hasMore) {
      final length = likes.tracks.fold(
        Duration.zero,
        (sum, track) => sum + track.duration,
      );
      return '${countOf(loaded, 'track')}, ${lengthInWords(length)}';
    }
    // The account knows the total before the list is read to the end.
    return total != null && total > loaded
        ? countOf(total, 'track')
        : '$loaded+ tracks';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final likes = ref.watch(meLikesPagedProvider);
    final shown = ref.watch(shownLikesProvider);
    final total = ref.watch(railProvider).value?.me?.likesCount;
    return PageHeading(
      title: 'Likes',
      subtitle: _subtitle(likes, total),
      actions: likes.tracks.isEmpty
          ? const []
          : [
              WaveIconButton(
                icon: WaveIcons.refresh,
                label: 'Refresh',
                onTap: () => refreshLikes(ref, full: true),
              ),
              WaveButton(
                label: 'Play',
                icon: WaveIcons.play,
                kind: WaveButtonKind.primary,
                onTap: shown.isEmpty
                    ? null
                    : () => ref
                          .read(playerControllerProvider.notifier)
                          .play(shown.first, queue: shown),
              ),
              const _ShuffleAll(),
            ],
    );
  }
}

/// Plays every like in random order, filter or not.
class _ShuffleAll extends ConsumerStatefulWidget {
  const _ShuffleAll();

  @override
  ConsumerState<_ShuffleAll> createState() => _ShuffleAllState();
}

class _ShuffleAllState extends ConsumerState<_ShuffleAll> {
  static final _random = Random();
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    final container = ProviderScope.containerOf(context, listen: false);
    // After a failure what is there still plays; the status line tells.
    await container.read(likesLoadProvider.notifier).loadAll();
    final all = [...container.read(meLikesPagedProvider).tracks]
      ..shuffle(_random);
    if (all.isNotEmpty) {
      container.read(playerControllerProvider.notifier)
        // Before the play, so that next and previous follow the new order.
        ..setShuffle(true)
        ..play(all.first, queue: all);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => WaveButton(
    label: 'Shuffle all',
    icon: WaveIcons.shuffle,
    loading: _busy,
    onTap: _run,
  );
}

/// The likes themselves, as slivers of the library page.
class LikesTab extends ConsumerStatefulWidget {
  const LikesTab({super.key, required this.scroll});

  final ScrollController scroll;

  @override
  ConsumerState<LikesTab> createState() => _LikesTabState();
}

class _LikesTabState extends ConsumerState<LikesTab>
    with WidgetsBindingObserver {
  final _query = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.scroll.addListener(_loadMore);
    // Tracks liked elsewhere since the first load.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) refreshLikes(ref);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back in the window, for example after a like on soundcloud.com.
    if (state == AppLifecycleState.resumed) refreshLikes(ref);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.scroll.removeListener(_loadMore);
    _query.dispose();
    super.dispose();
  }

  void _loadMore() {
    if (!mounted || !widget.scroll.hasClients) return;
    final position = widget.scroll.position;
    // Early enough that the end is never seen; a failure waits for a click.
    if (!position.hasContentDimensions || position.extentAfter > 800) return;
    if (ref.read(meLikesPagedProvider).error != null) return;
    ref.read(meLikesPagedProvider.notifier).loadNext();
  }

  void _clear() {
    _query.clear();
    ref.read(likesFilterProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context) {
    final likes = ref.watch(meLikesPagedProvider);
    // A tall window may show the whole page: nothing to scroll, more to load.
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMore());

    if (likes.tracks.isEmpty) {
      final waiting = likes.isInitial || likes.isLoadingMore;
      return SliverSwap(
        id: waiting,
        sliver: SliverToBoxAdapter(
          child: waiting
              ? const RowSkeletons(count: 10)
              : likes.error != null
              ? _failed(likes.error!)
              : EmptyState(
                  icon: WaveIcons.heart,
                  title: 'No likes yet',
                  subtitle: 'Tracks you like are kept here.',
                  actionLabel: 'Go explore',
                  onAction: () => context.go('/'),
                ),
        ),
      );
    }
    return SliverSwap(
      id: 'list',
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(child: _Toolbar(query: _query)),
          const SliverToBoxAdapter(child: _LoadStatus()),
          _Likes(onClear: _clear),
          SliverToBoxAdapter(child: _more(likes)),
        ],
      ),
    );
  }

  Widget _failed(Object error) {
    final expired = error is SessionExpiredException;
    final likes = ref.read(meLikesPagedProvider.notifier);
    return EmptyState(
      icon: WaveIcons.warning,
      title: expired ? 'Your session has expired' : "Couldn't load your likes",
      subtitle: expired
          ? 'Sign in again to see your likes.'
          : 'Check your connection and try again.',
      actionLabel: expired ? 'Sign in' : 'Try again',
      onAction: () async {
        if (expired) await showLoginDialog(context);
        await likes.reset();
      },
    );
  }

  /// The end of the list while there is more to come.
  Widget _more(LikesPageState likes) {
    // The status line above the list speaks for a load of everything.
    if (ref.watch(likesLoadProvider) != LikesLoad.idle) {
      return const SizedBox.shrink();
    }
    if (likes.isLoadingMore) return const RowSkeletons(count: 3);
    if (likes.error == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: StatusLine(
        text: "Couldn't load more likes.",
        onRetry: ref.read(meLikesPagedProvider.notifier).loadNext,
      ),
    );
  }
}

class _Toolbar extends ConsumerStatefulWidget {
  const _Toolbar({required this.query});

  final TextEditingController query;

  @override
  ConsumerState<_Toolbar> createState() => _ToolbarState();
}

class _ToolbarState extends ConsumerState<_Toolbar> {
  /// Distinguishes "All genres" from a menu closed without a choice.
  static const _allGenres = '';
  bool _collecting = false;

  Future<void> _pickOrder(BuildContext chip) async {
    final filter = ref.read(likesFilterProvider.notifier);
    final order = await showWaveMenu<LikesOrder>(
      chip,
      entries: [
        for (final order in LikesOrder.values)
          WaveMenuItem(
            value: order,
            label: order.label,
            checked: order == ref.read(likesFilterProvider).order,
          ),
      ],
    );
    if (order != null && mounted) filter.setOrder(order);
  }

  /// The menu can only list genres that are known, so all likes come first.
  Future<void> _pickGenre(BuildContext chip) async {
    if (_collecting) return;
    setState(() => _collecting = true);
    final complete = await ref.read(likesLoadProvider.notifier).loadAll();
    if (!mounted) return;
    setState(() => _collecting = false);
    // The page may be covered by now: no menu out of nowhere.
    if (!complete ||
        !chip.mounted ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    final current = ref.read(likesFilterProvider).genre;
    final genre = await showWaveMenu<String>(
      chip,
      entries: [
        WaveMenuItem(
          value: _allGenres,
          label: 'All genres',
          checked: current == null,
        ),
        for (final genre in genresOf(ref.read(meLikesPagedProvider).tracks))
          WaveMenuItem(value: genre, label: genre, checked: genre == current),
      ],
    );
    if (genre == null || !mounted) return;
    ref
        .read(likesFilterProvider.notifier)
        .setGenre(genre == _allGenres ? null : genre);
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(likesFilterProvider);
    return FilterBar(
      controller: widget.query,
      hint: 'Filter likes',
      onChanged: ref.read(likesFilterProvider.notifier).setQuery,
      trailing: [
        Builder(
          builder: (chip) => WaveChip(
            label: filter.order.label,
            semanticLabel: 'Order: ${filter.order.label}',
            trailingIcon: WaveIcons.chevronDown,
            onTap: () => _pickOrder(chip),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 180),
          child: Builder(
            builder: (chip) => WaveChip(
              label: filter.genre ?? 'All genres',
              semanticLabel: 'Genre: ${filter.genre ?? 'all'}',
              trailingIcon: WaveIcons.chevronDown,
              selected: filter.genre != null,
              onTap: () => _pickGenre(chip),
            ),
          ),
        ),
        const ViewButton(),
      ],
    );
  }
}

/// Says how far the loading of all likes has come, or that it broke off.
class _LoadStatus extends ConsumerWidget {
  const _LoadStatus();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final load = ref.watch(likesLoadProvider);
    if (load == LikesLoad.idle) return const SizedBox.shrink();
    final loaded = ref.watch(
      meLikesPagedProvider.select((likes) => likes.tracks.length),
    );
    final total = ref.watch(railProvider).value?.me?.likesCount ?? 0;
    final progress = total > loaded ? '$loaded of $total' : '$loaded so far';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: load == LikesLoad.loading
          ? StatusLine(text: 'Loading all your likes, $progress')
          : StatusLine(
              text: "Couldn't load all your likes, only $loaded are here.",
              onRetry: ref.read(likesLoadProvider.notifier).loadAll,
            ),
    );
  }
}

class _Likes extends ConsumerWidget {
  const _Likes({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracks = ref.watch(shownLikesProvider);
    if (tracks.isEmpty) {
      // It may still turn up on a page that is on its way.
      final loading = ref.watch(likesLoadProvider) == LikesLoad.loading;
      return SliverToBoxAdapter(
        child: loading
            ? const SizedBox.shrink()
            : NothingFound(
                query: ref.watch(likesFilterProvider).query,
                onClear: onClear,
              ),
      );
    }
    if (ref.watch(viewModeProvider) == ViewMode.tiles) {
      return SliverPadding(
        padding: const EdgeInsets.only(top: 4),
        sliver: SliverCoverTiles(
          count: tracks.length,
          builder: (_, i) => LikeTile(
            key: ValueKey(tracks[i].id),
            track: tracks[i],
            queue: tracks,
          ),
        ),
      );
    }
    final dated = tracks.any((track) => track.likedAt != null);
    final now = DateTime.now();
    return SliverRows(
      itemExtent: trackRowExtent(context),
      count: tracks.length,
      builder: (_, i) => TrackRow(
        key: ValueKey(tracks[i].id),
        track: tracks[i],
        queue: tracks,
        index: i + 1,
        showPlays: true,
        // An unknown date keeps its column.
        trailing: dated ? _date(tracks[i], now) : null,
      ),
    );
  }

  String _date(Track track, DateTime now) {
    final at = track.likedAt;
    return at == null ? '' : likedOn(at, now);
  }
}
