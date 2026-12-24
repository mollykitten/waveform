import 'package:desktop_webview_window/desktop_webview_window.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/lyrics/lyrics_provider.dart';
import '../../core/lyrics/lyrics_query.dart';
import '../../core/log/talker.dart';
import '../../shared/models/track.dart';
import '../../shared/url_share.dart';

/// The Genius search for [track], without the noise of its SoundCloud name.
String geniusSearchUrl(Track track) => Uri.https('genius.com', '/search', {
  'q': searchWords(parseTrackName(track.title, track.artist)).first,
}).toString();

/// Shows a page of Genius. Replaced in tests, which have no windows.
final geniusWindowProvider = Provider<Future<void> Function(Uri page)>((ref) {
  final talker = ref.watch(talkerProvider);
  return (page) async {
    try {
      if (await WebviewWindow.isWebviewAvailable()) {
        final window = await WebviewWindow.create(
          configuration: const CreateConfiguration(
            title: 'Genius',
            windowWidth: 980,
            windowHeight: 760,
          ),
        );
        window.launch('$page', triggerOnUrlRequestEvent: false);
        return;
      }
    } catch (error, stack) {
      talker.warning('genius window failed', error, stack);
    }
    await openExternalUrl('$page');
  };
});

/// Opens the page of [track], or the search in the browser when it is unknown.
Future<void> openGenius(WidgetRef ref, Track track) async {
  final show = ref.read(geniusWindowProvider);
  Uri? page;
  try {
    page = await ref.read(geniusPageProvider(LyricsKey.of(track)).future);
  } catch (_) {
    // Logged by the provider; the search still helps.
  }
  await (page == null ? openExternalUrl(geniusSearchUrl(track)) : show(page));
}
