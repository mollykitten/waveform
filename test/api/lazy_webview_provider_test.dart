import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/core/api/providers.dart';
import 'package:waveform_app/core/api/soundcloud_auth.dart';
import 'package:waveform_app/core/storage/token_store.dart';
import 'package:waveform_app/core/tray/quit_policy.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const webviews = MethodChannel('webview_window');
  late Directory dir;
  late ProviderContainer container;
  late List<String> webviewCalls;
  late List<Object?> keepRunning;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('lazy_webview');
    webviewCalls = [];
    keepRunning = [];
    messenger.setMockMethodCallHandler(webviews, (call) async {
      webviewCalls.add(call.method);
      return null;
    });
    messenger.setMockMethodCallHandler(quitPolicyChannel, (call) async {
      keepRunning.add(call.arguments);
      return null;
    });
    container = ProviderContainer(
      overrides: [
        tokenStoreProvider.overrideWithValue(
          TokenStore(directory: () async => dir),
        ),
        webviewSessionClearerProvider.overrideWithValue(() async {}),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await pumpEventQueue();
    messenger.setMockMethodCallHandler(webviews, null);
    messenger.setMockMethodCallHandler(quitPolicyChannel, null);
    await dir.delete(recursive: true);
  });

  test('signing in alone opens no webview', () async {
    final auth = container.read(authControllerProvider.notifier);
    await auth.signIn('tok', userId: '7');

    final executor = container.read(webviewApiExecutorProvider);
    await pumpEventQueue();

    expect(executor, isNotNull);
    expect(webviewCalls, isEmpty);
  });

  test(
    'the app outlives its window only while signed in',
    () async {
      final auth = container.read(authControllerProvider.notifier);
      container.listen(quitPolicyProvider, (_, _) {});
      await pumpEventQueue();
      await auth.signIn('tok', userId: '7');
      await pumpEventQueue();
      await auth.signOut();
      await pumpEventQueue();

      expect(keepRunning, [false, true, false]);
    },
    skip: Platform.isMacOS ? false : 'macos only',
  );
}
