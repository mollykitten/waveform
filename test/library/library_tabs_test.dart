import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/liked_tracks.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/features/library/library_screen.dart';
import 'package:waveform_app/shared/mock/mock_data.dart';

import '../support/stub_liked_tracks.dart';

class _SignedIn extends AuthController {
  @override
  SoundcloudAuth build() =>
      const SoundcloudAuth(clientId: 'cid', userToken: 'tok');
}

void main() {
  testWidgets('a saved ?tab=stations link opens playlists', (tester) async {
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          soundcloudApiProvider.overrideWithValue(const MockSoundcloudApi()),
          authControllerProvider.overrideWith(_SignedIn.new),
          likedTracksProvider.overrideWith(() => StubLikedTracks(const {})),
        ],
        child: const MaterialApp(
          home: Scaffold(body: LibraryScreen(initialTab: 'stations')),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('stations'), findsNothing);
    expect(find.text(Mock.playlists.first.title), findsWidgets);
  });
}
