import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/feeds.dart';
import '../../core/api/liked_tracks.dart';
import '../../core/api/reposted_tracks.dart';

/// What the user did to the counts of the loaded feed, by track.
///
/// It follows [source], not the buttons, so a like from a menu or from another
/// post of the same track counts too, and a refused one is taken back. A fresh
/// feed brings counts that already include all of it.
class CountChanges extends Notifier<Map<String, int>> {
  CountChanges(this.source);

  /// The tracks the user liked or reposted.
  final NotifierProvider<Notifier<Set<String>>, Set<String>> source;

  @override
  Map<String, int> build() {
    ref.watch(feedProvider.select((feed) => feed.value));
    ref.listen(source, _follow);
    return const {};
  }

  void _follow(Set<String>? before, Set<String> after) {
    if (before == null) return;
    final added = after.difference(before);
    final removed = before.difference(after);
    // A press changes one track. More at once is the list being loaded, and
    // the counts of SoundCloud have those.
    if (added.length + removed.length != 1) return;
    final id = added.isEmpty ? removed.single : added.single;
    final step = added.isEmpty ? -1 : 1;
    state = {...state, id: (state[id] ?? 0) + step};
  }
}

final feedLikeChangesProvider =
    NotifierProvider<CountChanges, Map<String, int>>(
      () => CountChanges(likedTracksProvider),
    );

final feedRepostChangesProvider =
    NotifierProvider<CountChanges, Map<String, int>>(
      () => CountChanges(repostedTracksProvider),
    );
