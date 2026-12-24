import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/soundcloud_auth.dart';
import '../log/talker.dart';

const quitPolicyChannel = MethodChannel('waveform/app_lifecycle');

/// macOS: a signed-in user's app stays in the menu bar after its window is
/// closed, an anonymous one quits. The runner cannot tell the two apart.
final quitPolicyProvider = Provider<void>((ref) {
  if (!Platform.isMacOS) return;
  final signedIn = ref.watch(
    authControllerProvider.select((a) => a.accountKey != null),
  );
  final log = ref.read(talkerProvider);
  unawaited(() async {
    try {
      await quitPolicyChannel.invokeMethod<void>(
        'keepRunningWithoutWindows',
        signedIn,
      );
    } catch (e) {
      log.warning('quit policy not applied: ${e.runtimeType}');
    }
  }());
});
