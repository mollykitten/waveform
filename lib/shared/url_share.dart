import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/deeplinks/clipboard_watcher.dart';
import 'widgets/toast.dart';

/// Opens a web page in the browser of the system. Anything but `http` and
/// `https` is ignored: links come from descriptions and profiles, and another
/// scheme could start a program.
///
/// Best effort, without `url_launcher`: a failure is only silence.
Future<void> openExternalUrl(String url) async {
  final command = openUrlCommand(
    url,
    os: Platform.operatingSystem,
    systemRoot: Platform.environment['SystemRoot'],
  );
  if (command == null) return;
  try {
    final (program, arguments) = command;
    await Process.run(program, arguments);
  } catch (_) {
    /* ignore — пользователь увидит тихий no-op */
  }
}

/// The program that opens [url] on [os], or null when it must not be opened.
///
/// No shell is involved: in `cmd /c start` an `&` in the link would begin
/// another command.
@visibleForTesting
(String, List<String>)? openUrlCommand(
  String url, {
  required String os,
  String? systemRoot,
}) {
  final uri = Uri.tryParse(url.trim());
  if (uri == null || uri.host.isEmpty) return null;
  if (!uri.isScheme('http') && !uri.isScheme('https')) return null;
  // Written out by [Uri], it has no spaces or quotes left.
  final link = uri.toString();
  return switch (os) {
    'macos' => ('open', [link]),
    // By its full path, so that nothing else of that name is run.
    'windows' => (
      '${systemRoot ?? r'C:\Windows'}\\System32\\rundll32.exe',
      ['url.dll,FileProtocolHandler', link],
    ),
    'linux' => ('xdg-open', [link]),
    _ => null,
  };
}

/// Копирует строку в системный clipboard и показывает короткий toast.
/// Если [context] больше не mounted — silent.
///
/// Когда [ref] передан, вызывает [ClipboardWatcher.markSeen] — это
/// предотвращает re-prompt «open in Waveform?» на ссылки, скопированные
/// самим приложением (самокопирование).
Future<void> copyToClipboard(
  BuildContext context,
  String text, {
  String message = 'Link copied',
  WidgetRef? ref,
}) async {
  await Clipboard.setData(ClipboardData(text: text));
  // Самокопирование: помечаем ссылку «уже видели», чтобы clipboard-watcher не
  // показал свой тост «open in Waveform?» на наш же копипаст.
  ref?.read(clipboardWatcherProvider).markSeen(text);
  if (!context.mounted) return;
  showToast(context, message);
}
