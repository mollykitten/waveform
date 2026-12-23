import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/reposted_tracks.dart';
import 'package:waveform_app/core/api/soundcloud_api.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';

class _Api extends MockSoundcloudApi {
  final loads = <Completer<Set<String>>>[];
  Completer<LikeOutcome>? write;

  @override
  Future<Set<String>> repostedTrackIds() {
    loads.add(Completer());
    return loads.last.future;
  }

  @override
  Future<LikeOutcome> setReposted(String trackId, bool reposted) async =>
      await write?.future ?? LikeOutcome.ok;
}

class _Auth extends AuthController {
  @override
  SoundcloudAuth build() =>
      const SoundcloudAuth(clientId: 'cid', userToken: 'one');

  void signInAs(String token) =>
      state = SoundcloudAuth(clientId: 'cid', userToken: token);
}

void main() {
  late _Api api;
  late ProviderContainer container;

  setUp(() {
    api = _Api();
    container = ProviderContainer(
      overrides: [
        authControllerProvider.overrideWith(_Auth.new),
        soundcloudApiProvider.overrideWithValue(api),
      ],
    );
    addTearDown(container.dispose);
    container.listen(repostedTracksProvider, (_, _) {});
  });

  Set<String> reposted() => container.read(repostedTracksProvider);
  Future<LikeOutcome> toggle(String id) =>
      container.read(repostedTracksProvider.notifier).toggle(id);

  test('a repost made before the list came stays', () async {
    await toggle('new');
    api.loads.single.complete({'old'});
    await pumpEventQueue();

    expect(reposted(), {'old', 'new'});
  });

  test('so does one whose answer comes after the list', () async {
    api.write = Completer();
    final toggled = toggle('new');
    api.loads.single.complete({'old'});
    await pumpEventQueue();
    expect(reposted(), {'old', 'new'});

    api.write!.complete(LikeOutcome.ok);
    await toggled;
    expect(reposted(), {'old', 'new'});
  });

  test('a refused one leaves what the list says', () async {
    api.write = Completer();
    final toggled = toggle('old');
    api.loads.single.complete({'old'});
    await pumpEventQueue();
    api.write!.complete(LikeOutcome.failed);
    await toggled;

    expect(reposted(), {'old'});
  });

  test('two refused in a row leave nothing behind', () async {
    api.loads.single.complete({});
    await pumpEventQueue();
    api.write = Completer();
    final toggled = [toggle('x'), toggle('x')];
    api.write!.complete(LikeOutcome.failed);
    await Future.wait(toggled);

    expect(reposted(), isEmpty);
  });

  test('another account keeps nothing of the last one', () async {
    api.write = Completer();
    final toggled = toggle('mine');
    (container.read(authControllerProvider.notifier) as _Auth).signInAs('two');
    expect(reposted(), isEmpty);
    api.loads.last.complete({'theirs'});
    await pumpEventQueue();
    api.loads.first.complete({'late'});
    api.write!.complete(LikeOutcome.failed);
    await toggled;
    await pumpEventQueue();

    expect(reposted(), {'theirs'});
  });
}
