import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:talker_flutter/talker_flutter.dart';
import 'package:waveform_app/app/theme/app_theme.dart';
import 'package:waveform_app/core/api/mock_soundcloud_api.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/audio/audio_engine.dart';
import 'package:waveform_app/core/log/talker.dart';
import 'package:waveform_app/features/omnibox/omnibox_dropdown.dart';
import 'package:waveform_app/features/omnibox/omnibox_providers.dart';
import 'package:waveform_app/features/omnibox/recent_queries.dart';
import 'package:waveform_app/shared/ui/ui.dart';

import '../support/fake_audio_engine.dart';
import '../support/package_fonts.dart';

class _Api extends MockSoundcloudApi {
  const _Api();

  @override
  Future<String?> resolveUrl(String url) async => '/track/42';
}

void main() {
  late GoRouter router;

  setUpAll(loadGeologica);

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    Size size = const Size(960, 640),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        audioEngineProvider.overrideWithValue(FakeAudioEngine()),
        soundcloudApiProvider.overrideWithValue(const _Api()),
        talkerProvider.overrideWithValue(Talker()),
      ],
    );
    addTearDown(container.dispose);
    router = GoRouter(
      routes: [
        ShellRoute(
          builder: (_, _, child) => Scaffold(
            body: Stack(
              children: [
                child,
                Consumer(
                  builder: (_, ref, _) => ref.watch(omniboxOpenProvider)
                      ? const Align(
                          alignment: Alignment.topCenter,
                          child: SizedBox(width: 640, child: OmniboxDropdown()),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
          routes: [
            for (final path in [
              '/',
              '/settings',
              '/logs',
              '/search',
              '/track/:id',
            ])
              GoRoute(path: path, builder: (_, _) => const SizedBox.expand()),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    container.read(omniboxOpenProvider.notifier).open();
    await tester.pump();
    return container;
  }

  String location() => router.state.uri.toString();

  Finder selected(String text) => find.descendant(
    of: find.byWidgetPredicate((w) => w is WavePressable && w.selected == true),
    matching: find.textContaining(text, findRichText: true),
  );

  Future<void> search(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump(const Duration(milliseconds: 300));
    // The answer of the mock takes a moment and schedules no frame.
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
  }

  testWidgets('opens and closes in one frame', (tester) async {
    final container = await pump(tester);
    expect(find.byType(OmniboxDropdown), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byType(OmniboxDropdown), findsNothing);
    expect(container.read(omniboxOpenProvider), isFalse);
  });

  testWidgets('the text survives and is selected on the next opening', (
    tester,
  ) async {
    final container = await pump(tester);
    await search(tester, 'ice');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    container.read(omniboxOpenProvider.notifier).open();
    await tester.pump();
    await tester.pump();
    final controller = container.read(omniboxControllerProvider);
    expect(controller.text, 'ice');
    expect(controller.selection.textInside('ice'), 'ice');
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
  });

  testWidgets('arrows stop at the ends and Enter opens the choice', (
    tester,
  ) async {
    await pump(tester);
    await search(tester, 'log');
    expect(selected('Open logs'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(selected('Open logs'), findsOneWidget);
    for (var i = 0; i < 20; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    }
    await tester.pumpAndSettle();
    expect(selected('Search SoundCloud for “log”'), findsOneWidget);
    expect(selected('Search SoundCloud for “log”').hitTestable(), findsOne);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(location(), '/search?q=log');
    expect(find.byType(OmniboxDropdown), findsNothing);
  });

  testWidgets('Enter right after typing uses what is in the field', (
    tester,
  ) async {
    final container = await pump(tester);
    container.read(recentQueriesProvider.notifier).add('old');
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'logs');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(location(), '/logs');
  });

  testWidgets('a pasted link opens inside the app', (tester) async {
    await pump(tester);
    await search(tester, 'https://soundcloud.com/a/b');
    expect(selected('Open this SoundCloud link'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(location(), '/track/42');
  });

  testWidgets('the pointer moves the choice, new results under it do not', (
    tester,
  ) async {
    await pump(tester);
    await search(tester, 'log');
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    final row = find.textContaining('Search SoundCloud', findRichText: true);
    await tester.ensureVisible(row);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(row));
    await tester.pump();
    expect(selected('Search SoundCloud'), findsOneWidget);
    await search(tester, 'logs');
    expect(selected('Open logs'), findsOneWidget);
  });

  testWidgets('recent queries come back', (tester) async {
    final container = await pump(tester);
    expect(find.textContaining('type "settings"'), findsOneWidget);
    container.read(recentQueriesProvider.notifier).add('тёплый ток');
    await tester.pump();
    await tester.tap(find.text('тёплый ток'));
    await tester.pumpAndSettle();
    expect(Uri.parse(location()).queryParameters['q'], 'тёплый ток');
  });

  testWidgets('Tab stays inside the palette', (tester) async {
    await pump(tester);
    for (var i = 0; i < 6; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focus = FocusManager.instance.primaryFocus!.context!;
      expect(focus.findAncestorWidgetOfExactType<OmniboxDropdown>(), isNotNull);
    }
  });
}
