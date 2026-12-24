import 'dart:async';
import 'dart:io';

import 'package:desktop_webview_window/desktop_webview_window.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:talker_flutter/talker_flutter.dart';
import 'package:talker_riverpod_logger/talker_riverpod_logger.dart';
import 'package:window_manager/window_manager.dart';

import 'app/app.dart';
import 'app/theme/appearance_prefs.dart';
import 'app/theme/font_license.dart';
import 'app/theme/theme_mode_provider.dart';
import 'app/wave_binding.dart';
import 'core/audio/media_controls.dart';
import 'core/audio/media_kit_platform.dart';
import 'core/audio/soundcloud_web_player.dart';
import 'core/audio/waveform_audio_handler.dart';
import 'core/cover/cover_providers.dart';
import 'core/log/talker.dart';
import 'core/storage/prefs_store.dart';
import 'core/update/update_controller.dart';
import 'features/onboarding/onboarding_gate.dart';
import 'shared/widgets/cover_tone.dart' show coverToneUrlProvider;

/// These carry the full artwork url, which must stay out of /logs.
bool isLoggedProvider(ProviderBase<Object?> provider) =>
    provider.from != coverSeedProvider && provider != coverToneUrlProvider;

Future<void> main(List<String> args) async {
  WaveBinding.ensureInitialized();

  // WebView titlebars run this entrypoint in a secondary Flutter engine
  // without the primary window/audio plugins. Do not bootstrap the app there.
  if (runWebViewTitleBarWidget(args)) return;

  enableWebPlayerAutoplay();
  registerFontLicenses();

  // just_audio has no native Windows/Linux implementation (the channel call
  // throws MissingPluginException and every track ends up "unavailable"), so
  // route those platforms through the media_kit (libmpv) backend. macOS keeps
  // the vendored darwin plugin.
  if (Platform.isWindows || Platform.isLinux) {
    MediaKitAudioPlatform.ensureInitialized();
  }

  // Window manager — для динамического title и базового sizing на desktop.
  if (Platform.isMacOS || Platform.isWindows || Platform.isLinux) {
    await windowManager.ensureInitialized();
    const opts = WindowOptions(
      title: 'Waveform',
      minimumSize: Size(960, 640),
      titleBarStyle: TitleBarStyle.hidden,
    );
    // waitUntilReadyToShow гарантирует, что окно создано до setTitle.
    await windowManager.waitUntilReadyToShow(opts, () async {
      await windowManager.setTitle('Waveform');
      await windowManager.show();
      await windowManager.focus();
    });
  }

  // Единый Talker: им же логируются Dio-запросы и Riverpod-события.
  final talker = TalkerFlutter.init(
    settings: TalkerSettings(maxHistoryItems: 1000),
  );

  // 1) Медиа-контролы ОС. Handler создаётся ДО ProviderContainer'а —
  //    у него ещё нет ссылки на container; назначим её ниже. Методы handler'а
  //    (play/pause/...) дёргаются только когда пользователь жмёт media-keys —
  //    к тому моменту container уже привязан.
  final handler = await initMediaControls(talker);
  setAudioHandlerSingleton(handler);

  // Внешний вид читаем до первого кадра, чтобы не мигала чужая тема.
  const prefs = PrefsStore();
  final themeMode = await readThemeMode(prefs);
  final coverColor = await readCoverColor(prefs);
  final reduceMotion = await readReduceMotion(prefs);

  // 2) Создаём ProviderContainer с overrides — отсюда же его поднимет
  //    UncontrolledProviderScope.
  final container = ProviderContainer(
    observers: [
      TalkerRiverpodObserver(
        talker: talker,
        settings: const TalkerRiverpodLoggerSettings(
          printProviderAdded: true,
          printProviderUpdated: false, // плеер тикает позицией — был бы флуд
          printProviderDisposed: false,
          printProviderFailed: true,
          providerFilter: isLoggedProvider,
        ),
      ),
    ],
    overrides: [
      talkerProvider.overrideWithValue(talker),
      initialThemeModeProvider.overrideWithValue(themeMode),
      initialCoverColorProvider.overrideWithValue(coverColor),
      initialReduceMotionProvider.overrideWithValue(reduceMotion),
    ],
  );
  handler.container = container;

  // Флаг онбординга читаем до первого кадра, чтобы роутер сразу знал стартовый
  // экран (первый запуск → /welcome).
  await onboardingGate.restore();

  runApp(
    UncontrolledProviderScope(container: container, child: const WaveformApp()),
  );

  // Раз в сутки, не дожидаясь онбординга и AppShell; в тестах и под MOCK —
  // no-op.
  unawaited(container.read(updateControllerProvider.notifier).autoCheck());
}
