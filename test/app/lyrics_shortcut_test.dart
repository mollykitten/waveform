import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/app/app.dart';
import 'package:waveform_app/app/router.dart';
import 'package:waveform_app/core/api/liked_tracks.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/core/log/talker.dart';
import 'package:waveform_app/core/lyrics/lyrics_provider.dart';
import 'package:waveform_app/core/lyrics/mock_lyrics.dart';
import 'package:waveform_app/features/lyrics/lyrics_screen.dart';
import 'package:waveform_app/features/player/player_controller.dart';
import 'package:waveform_app/shared/ui/ui.dart';

import '../shared/widgets/support.dart' show sample;
import '../support/fake_audio_engine.dart';
import '../support/stub_liked_tracks.dart';

void main() {
  testWidgets('T, Esc and the button open and close the lyrics', (
    tester,
  ) async {
    final engine = FakeAudioEngine();
    addTearDown(engine.dispose);
    tester.view.physicalSize = const Size(1280, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          soundcloudApiProvider.overrideWithValue(const MockSoundcloudApi()),
          audioEngineProvider.overrideWithValue(engine),
          likedTracksProvider.overrideWith(StubLikedTracks.new),
          lyricsSourceProvider.overrideWithValue(const MockLyrics()),
          talkerProvider.overrideWithValue(Talker()),
        ],
        child: const WaveformApp(),
      ),
    );
    appRouter.go('/');
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    Finder button(String label) => find.byWidgetPredicate(
      (widget) => widget is WaveIconButton && widget.label == label,
    );
    expect(button('Lyrics'), findsNothing);
    ProviderScope.containerOf(
      tester.element(find.byType(WaveformApp)),
    ).read(playerControllerProvider.notifier).play(sample('one'));
    await settle();

    final page = find.byType(LyricsScreen);
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await settle();
    }

    await press(LogicalKeyboardKey.keyT);
    expect(page, findsOneWidget);
    await press(LogicalKeyboardKey.keyT);
    expect(page, findsNothing);

    await press(LogicalKeyboardKey.keyT);
    await press(LogicalKeyboardKey.escape);
    expect(page, findsNothing);

    await tester.tap(button('Lyrics'));
    await settle();
    expect(page, findsOneWidget);
    await tester.tap(button('Close lyrics'));
    await settle();
    expect(page, findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
