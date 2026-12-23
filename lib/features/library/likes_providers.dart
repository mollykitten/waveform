import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/me_likes.dart';
import '../../shared/models/track.dart';
import 'likes_query.dart';

/// How the loading of the whole likes collection is going.
enum LikesLoad { idle, loading, failed }

/// Reads in every page of the likes: a filter, another order and shuffle need
/// all of them.
class LikesLoadController extends Notifier<LikesLoad> {
  Future<bool>? _run;

  @override
  LikesLoad build() {
    ref.listen(meLikesPagedProvider, (_, likes) {
      // Refreshing or scrolling can bring what this load could not.
      final over = likes.isInitial || !likes.hasMore;
      if (state == LikesLoad.failed && over) state = LikesLoad.idle;
    });
    return LikesLoad.idle;
  }

  /// True once everything is in. Calls made meanwhile share one run.
  Future<bool> loadAll() =>
      _run ??= _loadPages().whenComplete(() => _run = null);

  Future<bool> _loadPages() async {
    LikesPageState likes() => ref.read(meLikesPagedProvider);
    if (!likes().hasMore) return _end(LikesLoad.idle);
    state = LikesLoad.loading;
    await ref.read(meLikesPagedProvider.notifier).loadAll();
    if (!ref.mounted) return false;
    return _end(likes().error == null ? LikesLoad.idle : LikesLoad.failed);
  }

  bool _end(LikesLoad end) {
    if (state != end) state = end;
    return end == LikesLoad.idle;
  }
}

final likesLoadProvider = NotifierProvider<LikesLoadController, LikesLoad>(
  LikesLoadController.new,
);

/// The filter of the likes tab; forgotten when the tab is left.
class LikesFilterController extends Notifier<LikesFilter> {
  @override
  LikesFilter build() => noLikesFilter;

  void setQuery(String query) =>
      _set((query: query.trim(), genre: state.genre, order: state.order));

  void setGenre(String? genre) =>
      _set((query: state.query, genre: genre, order: state.order));

  void setOrder(LikesOrder order) =>
      _set((query: state.query, genre: state.genre, order: order));

  /// Shows all likes again; the order stays.
  void clear() => _set((query: '', genre: null, order: state.order));

  void _set(LikesFilter filter) {
    if (filter == state) return;
    state = filter;
    if (filter != noLikesFilter) {
      ref.read(likesLoadProvider.notifier).loadAll();
    }
  }
}

final likesFilterProvider =
    NotifierProvider.autoDispose<LikesFilterController, LikesFilter>(
      LikesFilterController.new,
    );

/// The likes as shown. While pages are still coming they keep the order of the
/// likes: sorted ones would jump about under the pointer.
final shownLikesProvider = Provider.autoDispose<List<Track>>((ref) {
  final tracks = ref.watch(meLikesPagedProvider.select((s) => s.tracks));
  final filter = ref.watch(likesFilterProvider);
  final loading = ref.watch(likesLoadProvider) == LikesLoad.loading;
  return likesView(tracks, (
    query: filter.query,
    genre: filter.genre,
    order: loading ? LikesOrder.recent : filter.order,
  ));
});
