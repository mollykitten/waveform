import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_service_platform_interface/audio_service_platform_interface.dart';
import 'package:talker_flutter/talker_flutter.dart';

import 'mpris_platform.dart';
import 'waveform_audio_handler.dart';

const _config = AudioServiceConfig(
  androidNotificationChannelId: 'com.waveform.player',
  androidNotificationChannelName: 'Waveform',
  androidNotificationOngoing: true,
);

/// Connects a new [WaveformAudioHandler] to the OS media controls: now playing
/// on macOS, SMTC on Windows, MPRIS on Linux.
///
/// The controls are optional: when they cannot start (no D-Bus session, old
/// Windows) the failure is logged and the returned handler simply has no OS
/// side. Call from the primary engine only.
Future<WaveformAudioHandler> initMediaControls(
  Talker talker, {
  Future<void> Function(WaveformAudioHandler)? connect,
  Duration timeout = const Duration(seconds: 5),
}) async {
  final handler = WaveformAudioHandler();
  try {
    await (connect ?? _connectAudioService)(handler).timeout(timeout);
  } catch (e, st) {
    talker.handle(e, st, 'media controls are unavailable');
  }
  return handler;
}

Future<void> _connectAudioService(WaveformAudioHandler handler) async {
  // `audio_service_win` registers itself; on Linux our own glue replaces the
  // one `audio_service_mpris` registered.
  if (Platform.isLinux) AudioServicePlatform.instance = MprisPlatform();
  await AudioService.init(builder: () => handler, config: _config);
}
