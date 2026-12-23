import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/models/artist.dart';
import '../../shared/models/feed_post.dart';
import '../../shared/models/track.dart';
import 'providers.dart';
import 'soundcloud_api.dart';

/// Провайдеры данных под экраны. Каждый — один `AsyncValue`
/// (loading / error / data). Источник (mock/http) скрыт за soundcloudApiProvider.

final homeProvider = FutureProvider<HomeData>(
  (ref) => ref.watch(soundcloudApiProvider).home(),
);

/// Neither this nor the feed retries by itself: the screens show a skeleton
/// for as long as that takes, and have a button for it.
final libraryProvider = FutureProvider<LibraryData>(
  (ref) => ref.watch(soundcloudApiProvider).library(),
  retry: (_, _) => null,
);

final feedProvider = FutureProvider<List<FeedPost>>(
  (ref) => ref.watch(soundcloudApiProvider).feed(),
  retry: (_, _) => null,
);

final trackDetailProvider = FutureProvider.family<TrackDetail, String>(
  (ref, id) => ref.watch(soundcloudApiProvider).trackDetail(id),
);

final artistProfileProvider = FutureProvider.family<ArtistProfile, String>(
  (ref, handle) => ref.watch(soundcloudApiProvider).artistProfile(handle),
);

/// The author of a track, for pages that need no more of the profile.
final artistProvider = FutureProvider.family<Artist, String>(
  (ref, handle) => ref.watch(soundcloudApiProvider).artistByHandle(handle),
);

final artistTracksProvider = FutureProvider.family<List<Track>, String>((
  ref,
  handle,
) async {
  final artist = await ref.watch(artistProvider(handle).future);
  return ref.watch(soundcloudApiProvider).artistTracks(artist.id);
});

final railProvider = FutureProvider<RailData>(
  (ref) => ref.watch(soundcloudApiProvider).rail(),
);

final searchProvider = FutureProvider.family<SearchResults, String>(
  (ref, query) => ref.watch(soundcloudApiProvider).search(query),
);

final playlistProvider = FutureProvider.family<PlaylistDetail, String>(
  (ref, id) => ref.watch(soundcloudApiProvider).playlist(id),
);
