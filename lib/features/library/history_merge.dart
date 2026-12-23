/// A play from the SoundCloud history.
typedef HistoryPlay = ({String id, DateTime? at});

/// Track ids of both histories, the newest play first, each once.
///
/// While SoundCloud has older pages ([serverOpen]), local plays from before the
/// oldest one read are held back: they would be rows that later pages push
/// others in between.
List<String> mergeHistory({
  required Map<String, DateTime> local,
  required List<HistoryPlay> server,
  required bool serverOpen,
}) {
  final latest = <String, DateTime>{};
  void see(String id, DateTime at) {
    final known = latest[id];
    if (known == null || at.isAfter(known)) latest[id] = at;
  }

  final dated = _dated(server);
  for (final (id, at) in dated) {
    see(id, at);
  }
  final oldest = serverOpen && dated.isNotEmpty ? dated.last.$2 : null;
  local.forEach((id, at) {
    if (oldest == null || !at.isBefore(oldest)) see(id, at);
  });
  // The index keeps the server's order among equal times.
  final entries = latest.entries.indexed.toList()
    ..sort((a, b) {
      final byTime = b.$2.value.compareTo(a.$2.value);
      return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
    });
  return [for (final (_, entry) in entries) entry.key];
}

/// The server lists newest first: a play without a time takes its neighbour's.
List<(String, DateTime)> _dated(List<HistoryPlay> server) {
  DateTime? last;
  for (final play in server) {
    if (play.at != null) {
      last = play.at;
      break;
    }
  }
  return [
    for (final play in server)
      (play.id, last = play.at ?? last ?? DateTime.utc(1970)),
  ];
}
