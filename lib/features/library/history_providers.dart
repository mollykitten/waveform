import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/providers.dart';
import '../../core/api/soundcloud_api.dart';
import '../../core/api/soundcloud_auth.dart';
import '../../core/recommendations/listening_event.dart';
import '../../core/recommendations/listening_providers.dart';
import '../../shared/models/track.dart';
import '../player/player_controller.dart';
import 'history_merge.dart';

class HistoryState {
  const HistoryState({
    this.tracks = const [],
    this.isInitial = true,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.error,
  });

  final List<Track> tracks;
  final bool isInitial;
  final bool isLoadingMore;
  final bool hasMore;

  /// What kept SoundCloud's part from being read; the local one is still here.
  final Object? error;
}

/// What was played last, here and in SoundCloud's own clients.
///
/// SoundCloud takes no history from third parties, so the plays of this app
/// come from its local listening facts and never leave it.
class HistoryController extends Notifier<HistoryState> {
  static const _pageSize = 50;

  /// Pages read ahead at once, should they be repeats of one track.
  static const _maxFill = 3;

  /// Grows with every account: what an earlier one asked for is dropped.
  int _gen = 0;
  Future<void> _work = Future.value();
  Future<void>? _more;

  var _server = <HistoryPlay>[];
  int _offset = 0;
  bool _serverDone = false;
  bool _initial = true;
  Object? _error;

  /// The ids of the last page, to tell a server that ignores the offset.
  Set<HistoryPlay> _lastPage = const {};

  /// Set while titles of some plays could not be read.
  Object? _tracksError;

  String? _identity;
  var _stored = <String, DateTime>{};
  final _tracks = <String, Track>{};

  /// Asked for and not returned: removed or unavailable.
  final _missing = <String>{};
  int _window = _pageSize;
  int _total = 0;

  @override
  HistoryState build() {
    ref.watch(authControllerProvider.select((auth) => auth.accountKey));
    _forget();
    final live = ref.watch(livePlaysProvider);
    live.addListener(_heard);
    ref.onDispose(() => live.removeListener(_heard));
    ref.listen(listeningPartitionProvider, (_, partition) {
      // While another account loads the value is still the last one's.
      final identity = partition.isLoading || partition.hasError
          ? null
          : partition.value;
      if (identity != null) _enqueue((gen) => _adopt(identity, gen));
    }, fireImmediately: true);
    _enqueue(_readFirst);
    return const HistoryState();
  }

  void _forget() {
    _gen++;
    _work = Future.value();
    _more = null;
    _server = [];
    _offset = 0;
    _serverDone = false;
    _initial = true;
    _error = null;
    _lastPage = const {};
    _tracksError = null;
    _identity = null;
    _stored = {};
    _tracks.clear();
    _missing.clear();
    _window = _pageSize;
    _total = 0;
  }

  bool _current(int gen) {
    if (!ref.mounted) return false;
    // Lets a change of account through first.
    state;
    return gen == _gen;
  }

  /// One step at a time, so that none publishes over a newer one.
  Future<void> _enqueue(Future<void> Function(int gen) step) {
    final gen = _gen;
    return _work = _work.then((_) async {
      if (_current(gen)) await step(gen);
    });
  }

  Future<void> _adopt(String identity, int gen) async {
    if (identity == 'anonymous') return;
    final events = await ref.read(listeningStoreProvider).read(identity);
    if (!_current(gen)) return;
    _identity = identity;
    _stored = {};
    for (final event in events) {
      if (event.cause == ListeningTransitionCause.unplayable) continue;
      if (!countsAsPlayed(event.heardMs, event.durationMs)) continue;
      final known = _stored[event.trackId];
      if (known == null || event.startedAt.isAfter(known)) {
        _stored[event.trackId] = event.startedAt;
      }
    }
    await _publish(gen);
  }

  /// A play began to count. Deferred: the tracker may call while another
  /// provider is being built.
  void _heard() {
    final gen = _gen;
    scheduleMicrotask(() {
      if (!_current(gen)) return;
      final playing = ref.read(playerControllerProvider).track;
      if (playing != null) _tracks[playing.id] = playing;
      _enqueue(_publish);
    });
  }

  Future<void> _readFirst(int gen) async {
    await _readPage(gen);
    if (!_current(gen)) return;
    // Show what there is before reading further back.
    _initial = false;
    await _publish(gen);
    await _fill(gen);
    await _publish(gen);
  }

  /// Reads on while the window has room: a short answer does not say whether
  /// there is more, and until it is known older local plays are held back.
  Future<void> _fill(int gen) async {
    for (var i = 0; i < _maxFill && _current(gen); i++) {
      if (_serverDone || _error != null || _merged().length >= _window) return;
      await _readPage(gen);
    }
  }

  Future<void> _readPage(int gen) async {
    try {
      final page = await ref
          .read(soundcloudApiProvider)
          .recentPlaysPage(limit: _pageSize, offset: _offset);
      if (!_current(gen)) return;
      final fresh = _take(page);
      _server = [..._server, ...fresh];
      _offset += _pageSize;
      // A page of known plays is not the end: newer ones push the older down
      // the offsets. The same page twice is a server that ignores them.
      final keys = {for (final play in page) _key(play)};
      _serverDone =
          page.isEmpty || (fresh.isEmpty && setEquals(keys, _lastPage));
      _lastPage = keys;
      _error = null;
    } catch (e) {
      if (_current(gen)) _error = e;
    }
  }

  HistoryPlay _key(TimedPlay play) => (id: play.track.id, at: play.playedAt);

  /// The plays of [page] that are not listed yet; keeps their tracks.
  List<HistoryPlay> _take(List<TimedPlay> page) {
    final known = {for (final play in _server) play};
    return [
      for (final play in page)
        if (!known.contains((id: play.track.id, at: play.playedAt)))
          (id: (_tracks[play.track.id] = play.track).id, at: play.playedAt),
    ];
  }

  /// Reads the newest plays again and asks once more for what was missing.
  Future<void> refresh() => _enqueue((gen) async {
    _missing.clear();
    if (_server.isEmpty) {
      _offset = 0;
      _serverDone = false;
      await _readPage(gen);
    } else {
      await _readHead(gen);
    }
    await _fill(gen);
    if (!_current(gen)) return;
    _initial = false;
    await _publish(gen);
  });

  Future<void> _readHead(int gen) async {
    try {
      final page = await ref
          .read(soundcloudApiProvider)
          .recentPlaysPage(limit: _pageSize);
      if (!_current(gen)) return;
      final fresh = _take(page);
      // Nothing in common: plays are missing in between, so start over.
      if (fresh.length == page.length && page.length == _pageSize) {
        _server = fresh;
        _offset = _pageSize;
        _serverDone = false;
      } else {
        _server = [...fresh, ..._server];
      }
      _error = null;
    } catch (e) {
      if (_current(gen)) _error = e;
    }
  }

  /// The next rows, while there are any.
  Future<void> loadNext() {
    if (!state.hasMore) return Future.value();
    return _more ??= _enqueue((gen) async {
      _publishState(loading: true);
      // After a failure only the local part goes on, until a refresh.
      if (_total <= _window && !_serverDone && _error == null) {
        await _readPage(gen);
        if (!_current(gen)) return;
      }
      _window += _pageSize;
      await _fill(gen);
      await _publish(gen);
    }).whenComplete(() => _more = null);
  }

  Map<String, DateTime> _local() {
    final identity = _identity;
    if (identity == null) return const {};
    final local = {..._stored};
    ref.read(livePlaysProvider).of(identity).forEach((id, at) {
      final known = local[id];
      if (known == null || at.isAfter(known)) local[id] = at;
    });
    return local;
  }

  List<String> _merged() => mergeHistory(
    local: _local(),
    server: _server,
    serverOpen: !_serverDone && _error == null,
  );

  Future<void> _publish(int gen) async {
    // Before the first answer the order is not known yet.
    if (_initial) return;
    final wanted = [
      for (final id in _merged().take(_window))
        if (!_tracks.containsKey(id) && !_missing.contains(id)) id,
    ];
    if (wanted.isEmpty) {
      _tracksError = null;
    } else {
      await _hydrate(wanted, gen);
      if (!_current(gen)) return;
    }
    _publishState();
  }

  Future<void> _hydrate(List<String> wanted, int gen) async {
    try {
      final found = await ref
          .read(soundcloudApiProvider)
          .allTracksByIds(wanted);
      if (!_current(gen)) return;
      for (final track in found) {
        _tracks[track.id] = track;
      }
      _missing.addAll(wanted.where((id) => !_tracks.containsKey(id)));
      _tracksError = null;
    } catch (e) {
      if (_current(gen)) _tracksError = e;
    }
  }

  void _publishState({bool loading = false}) {
    final merged = _merged();
    _total = merged.length;
    state = HistoryState(
      tracks: loading
          ? state.tracks
          : [for (final id in merged.take(_window)) ?_tracks[id]],
      isInitial: _initial,
      isLoadingMore: loading,
      // No paging on while titles fail: each page would ask in vain.
      hasMore:
          _tracksError == null &&
          (merged.length > _window || (!_serverDone && _error == null)),
      error: _error ?? _tracksError,
    );
  }
}

final historyProvider = NotifierProvider<HistoryController, HistoryState>(
  HistoryController.new,
);
