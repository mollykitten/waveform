import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/core/log/talker.dart';
import 'package:waveform_app/features/omnibox/omnibox_providers.dart';
import 'package:waveform_app/features/player/widgets/volume_button.dart';
import 'package:waveform_app/shared/ui/ui.dart';
import 'package:waveform_app/shared/widgets/top_bar.dart';
import 'package:waveform_app/shared/widgets/window_controls.dart';

import '../support/fake_audio_engine.dart';
import '../support/kit_finders.dart';

void main() {
  testWidgets('top bar keeps account at the right edge across window widths', (
    tester,
  ) async {
    final engine = FakeAudioEngine();
    addTearDown(engine.dispose);
    tester.view.physicalSize = const Size(960, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          audioEngineProvider.overrideWithValue(engine),
          soundcloudApiProvider.overrideWithValue(const MockSoundcloudApi()),
          talkerProvider.overrideWithValue(Talker()),
        ],
        child: const MaterialApp(
          home: Scaffold(body: TopBar(location: '/')),
        ),
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(TopBar)),
    );

    final account = find.widgetWithText(WaveButton, 'Sign in');
    final reserved = needsWindowControls ? windowControlsWidth + 12 : 24.0;
    for (final width in [704.0, 960.0, 1280.0, 1600.0]) {
      tester.view.physicalSize = Size(width, 720);
      await tester.pump();

      for (final label in ['Back', 'Forward', 'Settings']) {
        expect(iconButton(label), findsOneWidget);
      }
      expect(find.byType(VolumeButton), findsOneWidget);
      expect(tester.getRect(find.text('Search')).width, greaterThan(0));
      expect(tester.getRect(account).right, closeTo(width - reserved, 0.5));
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.text('Search'));
    await tester.pump();
    expect(container.read(omniboxOpenProvider), isTrue);
  });
}
