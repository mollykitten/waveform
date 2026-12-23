import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/me_likes.dart';
import '../../core/api/soundcloud_auth.dart';
import '../../shared/models/track.dart';
import 'likes_query.dart';

/// How the loading of the whole likes collection is going.
enum LikesLoad { idle, loading, failed }

/// Reads in every page of the likes: a filter, another order and shuffle need
/// all of them.
class LikesLoadController extends Notifier<LikesLoad> {
  /// A guard against a cursor that never ends (about 10,000 tracks).
  static const _maxPages = 200;

  Future<bool>? _run;

  String? _account;

  @override
  LikesLoad build() {
    ref.listen(meLikesPagedProvider, (_, likes) {
      // Refreshing or scrolling can bring what this load could not.
      final over = likes.isInitial || !likes.hasMore;
      if (state == LikesLoad.failed && over) state = LikesLoad.idle;
    });
    // The list itself outlives a change of account.
    ref.listen(
      authControllerProvider.select((auth) => auth.accountKey),
      (_, account) {
        if (account == null) return;
        final last = _account;
        _account = account;
        if (last == null || last == account) return;
        // This can come in the middle of a build, where nothing may change.
        Future.microtask(() {
          if (ref.mounted) ref.read(meLikesPagedProvider.notifier).reset();
        });
      },
      fireImmediately: true,
    );
    return LikesLoad.idle;
  }

  /// True once everything is in. Calls made meanwhile share one run.
  Future<bool> loadAll() =>
      _run ??= _loadPages().whenComplete(() => _run = null);

  Future<bool> _loadPages() async {
    LikesPageState likes() => ref.read(meLikesPagedProvider);
    if (!likes().hasMore) return _end(LikesLoad.idle);
    state = LikesLoad.loading;
    for (var pages = 0; pages < _maxPages && likes().hasMore;) {
      // The list may be reading a page of its own: `loadNext` would then
      // return at once without it.
      if (likes().isLoadingMore) {
        await _settled();
      } else {
        pages++;
        await ref.read(meLikesPagedProvider.notifier).loadNext();
      }
      if (!ref.mounted) return false;
      if (likes().error != null && !likes().isLoadingMore) {
        return _end(LikesLoad.failed);
      }
    }
    return _end(LikesLoad.idle);
  }

  bool _end(LikesLoad end) {
    if (state != end) state = end;
    return end == LikesLoad.idle;
  }

  Future<void> _settled() {
    final done = Completer<void>();
    final watch = ref.listen(meLikesPagedProvider, (_, next) {
      if (!next.isLoadingMore && !done.isCompleted) done.complete();
    });
    return done.future.whenComplete(watch.close);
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
