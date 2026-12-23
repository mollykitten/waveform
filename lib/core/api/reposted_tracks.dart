import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';
import 'soundcloud_api.dart';
import 'soundcloud_auth.dart';

/// Множество ID треков, репостнутых текущим пользователем. Зеркало
/// `likedTracksProvider`: подгружается из `/users/{id}/track_reposts`,
/// оптимистичный toggle с откатом при провале.
///
/// The list is read once, so what the user does here is always newer: it is
/// kept in [_edits] and laid over the list whenever that comes.
class RepostedTracksController extends Notifier<Set<String>> {
  /// Grows with every change of account; late answers for the last one are
  /// dropped.
  int _epoch = 0;
  Set<String> _loaded = const {};
  final _edits = <String, bool>{};

  /// What SoundCloud accepted, and how many writes each track has had.
  final _saved = <String, bool>{};
  final _writes = <String, int>{};

  @override
  Set<String> build() {
    ref.watch(
      authControllerProvider.select((a) => a.accountKey),
    ); // перезагрузка при login/logout
    _epoch++;
    _loaded = const {};
    _edits.clear();
    _saved.clear();
    _writes.clear();
    _load();
    return const {};
  }

  Future<void> _load() async {
    final epoch = _epoch;
    final ids = await ref.read(soundcloudApiProvider).repostedTrackIds();
    if (!ref.mounted || epoch != _epoch) return;
    _loaded = ids;
    _publish();
  }

  void _publish() {
    final ids = {..._loaded};
    _edits.forEach((id, on) => on ? ids.add(id) : ids.remove(id));
    state = ids;
  }

  bool isReposted(String id) => state.contains(id);

  Future<LikeOutcome> toggle(String trackId) async {
    final repost = !state.contains(trackId);
    final epoch = _epoch;
    final write = _writes[trackId] = (_writes[trackId] ?? 0) + 1;
    _edits[trackId] = repost;
    _publish();
    final outcome = await ref
        .read(soundcloudApiProvider)
        .setReposted(trackId, repost);
    if (!ref.mounted || epoch != _epoch) return outcome;
    if (outcome == LikeOutcome.ok) {
      _saved[trackId] = repost;
      _edits.putIfAbsent(trackId, () => repost);
      _publish();
    } else if (write == _writes[trackId]) {
      // Back to what SoundCloud last accepted, not to another refused change.
      final saved = _saved[trackId];
      saved == null ? _edits.remove(trackId) : _edits[trackId] = saved;
      _publish();
    }
    return outcome;
  }
}

final repostedTracksProvider =
    NotifierProvider<RepostedTracksController, Set<String>>(
      RepostedTracksController.new,
    );
