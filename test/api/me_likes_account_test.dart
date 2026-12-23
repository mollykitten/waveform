import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/liked_tracks.dart';
import 'package:waveform_app/core/api/me_likes.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/shared/models/track.dart';

Track _t(String id) => Track(
  id: id,
  title: id,
  artist: 'artist',
  durationMs: 1000,
  likes: 0,
  reposts: 0,
  plays: 0,
  waveform: const [0.5],
);

/// [pages] pages of two likes each, named after the account.
class _Api extends MockSoundcloudApi {
  _Api(this.account, {this.pages = 1});

  final String account;
  final int pages;

  /// Holds back every page asked for from now on.
  Completer<void>? gate;

  /// Holds back the answer to a like.
  Completer<void>? write;
  LikeOutcome outcome = LikeOutcome.ok;

  @override
  Future<({List<Track> tracks, String? nextHref})> likesPage({
    String? nextHref,
    int limit = 50,
  }) async {
    await gate?.future;
    final page = int.parse(nextHref ?? '0');
    return (
      tracks: [_t('$account-$page-a'), _t('$account-$page-b')],
      nextHref: page + 1 < pages ? '${page + 1}' : null,
    );
  }

  @override
  Future<LikeOutcome> setLiked(String trackId, bool liked) async {
    await write?.future;
    return outcome;
  }
}

class _Auth extends AuthController {
  @override
  SoundcloudAuth build() =>
      const SoundcloudAuth(clientId: 'cid', userToken: 'one');

  void signInAs(String? token) =>
      state = SoundcloudAuth(clientId: 'cid', userToken: token);
}

void main() {
  late _Api one;
  late _Api two;
  late ProviderContainer container;

  void start({int pages = 1}) {
    one = _Api('one', pages: pages);
    two = _Api('two');
    container = ProviderContainer(
      overrides: [
        authControllerProvider.overrideWith(_Auth.new),
        soundcloudApiProvider.overrideWith((ref) {
          final account = ref.watch(
            authControllerProvider.select((auth) => auth.accountKey),
          );
          return account == 'two' ? two : one;
        }),
      ],
    );
    addTearDown(container.dispose);
    container.listen(meLikesPagedProvider, (_, _) {});
  }

  LikesPageState likes() => container.read(meLikesPagedProvider);
  List<String> ids() => [for (final track in likes().tracks) track.id];
  void signInAs(String? account) =>
      (container.read(authControllerProvider.notifier) as _Auth).signInAs(
        account,
      );

  test('another account starts with its own likes', () async {
    start();
    await pumpEventQueue();
    expect(ids(), ['one-0-a', 'one-0-b']);

    signInAs('two');
    expect(ids(), isEmpty);
    await pumpEventQueue();

    expect(ids(), ['two-0-a', 'two-0-b']);
  });

  test('a page of the last account that comes late is dropped', () async {
    start();
    final late = one.gate = Completer();
    await pumpEventQueue();

    signInAs('two');
    await pumpEventQueue();
    late.complete();
    await pumpEventQueue();

    expect(ids(), ['two-0-a', 'two-0-b']);
    expect(likes().isLoadingMore, isFalse);
  });

  test('nor is one that comes in the moment of the change', () async {
    start();
    final late = one.gate = Completer();
    await pumpEventQueue();

    signInAs('two');
    late.complete();
    await pumpEventQueue();

    expect(ids(), ['two-0-a', 'two-0-b']);
  });

  test('a refused unlike of the last account likes nothing here', () async {
    start();
    container.listen(likedTracksProvider, (_, _) {});
    await pumpEventQueue();
    final write = one.write = Completer();
    one.outcome = LikeOutcome.failed;
    final toggled = container
        .read(likedTracksProvider.notifier)
        .toggle('one-0-a');

    signInAs('two');
    write.complete();
    await toggled;
    await pumpEventQueue();

    expect(container.read(likedTracksProvider), {'two-0-a', 'two-0-b'});
  });

  test('a like that the last account confirmed late is not listed', () async {
    start();
    container.listen(likedTracksProvider, (_, _) {});
    await pumpEventQueue();
    final write = one.write = Completer();
    final toggled = container
        .read(likedTracksProvider.notifier)
        .toggle('x', track: _t('x'));

    signInAs('two');
    await pumpEventQueue();
    write.complete();
    await toggled;

    expect(ids(), ['two-0-a', 'two-0-b']);
  });

  test('loadAll stops when the account changes', () async {
    start(pages: 3);
    await pumpEventQueue();
    final gate = one.gate = Completer();
    var done = false;
    container
        .read(meLikesPagedProvider.notifier)
        .loadAll()
        .then((_) => done = true);
    two = _Api('two', pages: 3);
    signInAs('two');
    await pumpEventQueue();
    gate.complete();
    await pumpEventQueue();

    expect(done, isTrue);
    expect(ids(), ['two-0-a', 'two-0-b']);
  });

  test('loadAll waits for the page that is on its way', () async {
    start(pages: 3);
    final gate = one.gate = Completer();
    await pumpEventQueue();
    expect(likes().isLoadingMore, isTrue);

    final all = container.read(meLikesPagedProvider.notifier).loadAll();
    await pumpEventQueue();
    gate.complete();
    await all;

    expect(ids(), hasLength(6));
    expect(likes().hasMore, isFalse);
  });

  test('a second loadAll ends with the first, not before it', () async {
    start(pages: 3);
    await pumpEventQueue();
    final notifier = container.read(meLikesPagedProvider.notifier);
    final gate = one.gate = Completer();
    unawaited(notifier.loadAll());

    final second = notifier.loadAll();
    await pumpEventQueue();
    gate.complete();
    await second;

    expect(ids(), hasLength(6));
  });
}
