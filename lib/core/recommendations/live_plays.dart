import 'package:flutter/foundation.dart';

typedef LivePlay = ({String identity, String trackId, DateTime startedAt});

/// The plays of this run that count for the history, the running one included.
/// The store gets a play only when it ends, and tells no one.
class LivePlays extends ChangeNotifier {
  final _plays = <String, LivePlay>{};

  /// The newest start of every track [identity] has played.
  Map<String, DateTime> of(String identity) {
    final latest = <String, DateTime>{};
    for (final play in _plays.values) {
      if (play.identity != identity) continue;
      final known = latest[play.trackId];
      if (known == null || play.startedAt.isAfter(known)) {
        latest[play.trackId] = play.startedAt;
      }
    }
    return latest;
  }

  void add({
    required String sessionId,
    required String identity,
    required String trackId,
    required DateTime startedAt,
  }) {
    _plays[sessionId] = (
      identity: identity,
      trackId: trackId,
      startedAt: startedAt,
    );
    notifyListeners();
  }

  void remove(String sessionId) {
    if (_plays.remove(sessionId) != null) notifyListeners();
  }
}
