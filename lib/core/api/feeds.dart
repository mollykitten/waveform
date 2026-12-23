import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/models/feed_post.dart';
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

final railProvider = FutureProvider<RailData>(
  (ref) => ref.watch(soundcloudApiProvider).rail(),
);

final searchProvider = FutureProvider.family<SearchResults, String>(
  (ref, query) => ref.watch(soundcloudApiProvider).search(query),
);

final playlistProvider = FutureProvider.family<PlaylistDetail, String>(
  (ref, id) => ref.watch(soundcloudApiProvider).playlist(id),
);
