import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/app/theme/theme_mode_provider.dart';
import 'package:waveform_app/core/api/feeds.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/core/log/talker.dart';
import 'package:waveform_app/features/auth/login_dialog.dart';
import 'package:waveform_app/features/debug/logs_screen.dart';
import 'package:waveform_app/features/omnibox/omnibox_dropdown.dart';
import 'package:waveform_app/features/omnibox/omnibox_providers.dart';
import 'package:waveform_app/features/onboarding/onboarding_screen.dart';
import 'package:waveform_app/features/settings/settings_screen.dart';
import 'package:waveform_app/features/shortcuts/shortcuts_overlay.dart';
import 'package:waveform_app/shared/models/artist.dart';
import 'package:waveform_app/shared/models/track.dart';

import '../recommendations/visual_test_fonts.dart';
import '../support/fake_audio_engine.dart';

/// Pictures of settings, the palette, the overlay, sign-in, logs and the
/// welcome tour without the window around them. Write a comma separated list
/// of names (or `all`) into this ignored marker to take them.
final _marker = File('build/visual-review/.capture-part10');

const _me = Artist(id: '1', handle: 'katya', name: 'Катя Лунь', followers: 0);

void main() {
  final enabled = _marker.existsSync();
  final wanted = enabled
      ? _marker.readAsStringSync().trim().split(',').toSet()
      : <String>{};

  setUpAll(() async {
    if (enabled) await installVisualTestFonts();
  });

  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    for (final window in const [Size(1440, 900), Size(960, 640)]) {
      final suffix = '${window.width.toInt()}x${window.height.toInt()}';

      Future<ProviderContainer> show(
        WidgetTester tester,
        Widget page, {
        bool whole = false,
        double? height,
      }) async {
        // The side column and the top bar take the rest of the window.
        tester.view.physicalSize = whole
            ? window
            : Size(window.width - 256, height ?? window.height - 52);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final talker = Talker()
          ..info('GET /me')
          ..warning('Slow answer')
          ..error('Stream not found');
        final container = ProviderContainer(
          overrides: [
            initialThemeModeProvider.overrideWithValue(mode),
            soundcloudApiProvider.overrideWithValue(const MockSoundcloudApi()),
            audioEngineProvider.overrideWithValue(FakeAudioEngine()),
            talkerProvider.overrideWithValue(talker),
            railProvider.overrideWith(
              (_) => (me: _me, likes: <Track>[], history: <Track>[]),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.read(authControllerProvider.notifier).signIn('2-test-token');
        final router = GoRouter(
          routes: [GoRoute(path: '/', builder: (_, _) => page)],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('capture'),
            child: UncontrolledProviderScope(
              container: container,
              child: MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.light,
                darkTheme: AppTheme.dark,
                themeMode: mode,
                routerConfig: router,
              ),
            ),
          ),
        );
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        return container;
      }

      Future<void> shoot(WidgetTester tester, String name) => tester.runAsync(
        () async {
          final image = await tester
              .renderObject<RenderRepaintBoundary>(
                find.byKey(const ValueKey('capture')),
              )
              .toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File(
            'build/visual-review/part10/${mode.name}/$name-$suffix.png',
          );
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        },
      );

      void capture(String name, Future<void> Function(WidgetTester) body) =>
          testWidgets(
            '${mode.name} $name $suffix',
            (tester) async {
              debugDisableShadows = false;
              try {
                await body(tester);
              } finally {
                debugDisableShadows = true;
              }
            },
            skip: !wanted.contains(name) && !wanted.contains('all'),
          );

      capture('settings', (tester) async {
        const page = Scaffold(body: SettingsScreen());
        await show(tester, page);
        await shoot(tester, 'settings');
        await tester.tap(find.text('Storage').first);
        await tester.pumpAndSettle();
        await shoot(tester, 'settings2');
        await show(tester, page, height: 1900);
        await shoot(tester, 'settings-whole');
      });

      capture('palette', (tester) async {
        final page = Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: EdgeInsets.only(top: window.height * 0.14),
              child: const SizedBox(width: 640, child: OmniboxDropdown()),
            ),
          ),
        );
        final container = await show(tester, page, whole: true);
        await shoot(tester, 'palette-empty');
        container.read(omniboxControllerProvider).text = 'e';
        container.read(omniboxQueryProvider.notifier).set('e');
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        await shoot(tester, 'palette');
      });

      capture('shortcuts', (tester) async {
        await show(
          tester,
          const Scaffold(body: ShortcutsOverlay()),
          whole: true,
        );
        await shoot(tester, 'shortcuts');
      });

      capture('logs', (tester) async {
        await show(tester, const LogsScreen(), whole: true);
        await shoot(tester, 'logs');
      });

      capture('sign-in', (tester) async {
        await show(
          tester,
          const Scaffold(body: SizedBox.expand()),
          whole: true,
        );
        final context = tester.element(find.byType(SizedBox).last);
        unawaited(showLoginDialog(context));
        await tester.pumpAndSettle();
        await shoot(tester, 'sign-in');
        await tester.enterText(find.byType(TextField), 'hello');
        await tester.pump();
        await tester.tap(find.text('Save'));
        await tester.pump();
        await tester.tap(find.text('Token help'));
        await tester.pumpAndSettle();
        await shoot(tester, 'sign-in-help');
      });

      capture('onboarding', (tester) async {
        await show(tester, const OnboardingScreen(), whole: true);
        for (var step = 1; step <= 5; step++) {
          await shoot(tester, 'onb$step');
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          if (step == 5) break;
          await tester.pump();
          await tester.pump(const Duration(seconds: 3));
        }
      });
    }
  }
}
