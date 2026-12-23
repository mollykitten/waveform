import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/providers.dart';
import 'models/collection.dart';
import 'start_station.dart';

/// Plays what a tile stands for without opening it: a playlist or a station
/// from the top, or a single track. An artist has nothing to play here.
Future<void> playCollection(BuildContext context, Collection item) {
  final api = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(soundcloudApiProvider);
  return playLoaded(
    context,
    name: 'collection ${item.id}',
    failed: "Couldn't play ${item.title}",
    load: () => switch (item.target) {
      CollectionTarget.track => api.tracksByIds([item.id]),
      CollectionTarget.playlist => api.allPlaylistTracks(item.id),
      CollectionTarget.artist => Future.value(const []),
    },
  );
}
