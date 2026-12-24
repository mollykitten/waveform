import 'package:flutter/foundation.dart';

import '../../shared/models/track.dart';

/// What a lyrics lookup depends on. [Track] has no value equality.
@immutable
class LyricsKey {
  const LyricsKey({
    required this.id,
    required this.title,
    required this.artist,
    required this.durationMs,
  });

  factory LyricsKey.of(Track track) => LyricsKey(
    id: track.id,
    title: track.title,
    artist: track.artist,
    durationMs: track.durationMs,
  );

  final String id;
  final String title;

  /// The uploader's name.
  final String artist;
  final int durationMs;

  @override
  bool operator ==(Object other) =>
      other is LyricsKey &&
      other.id == id &&
      other.title == title &&
      other.artist == artist &&
      other.durationMs == durationMs;

  @override
  int get hashCode => Object.hash(id, title, artist, durationMs);
}
