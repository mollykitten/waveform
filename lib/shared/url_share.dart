import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/deeplinks/clipboard_watcher.dart';
import 'widgets/toast.dart';

/// Открывает URL в системном браузере без `url_launcher` (нативные shell-команды
/// на каждой ОС). Best-effort — тихо проглатывает ошибки.
Future<void> openExternalUrl(String url) async {
  try {
    if (Platform.isMacOS) {
      await Process.run('open', [url]);
    } else if (Platform.isWindows) {
      await Process.run('cmd', ['/c', 'start', '', url]);
    } else if (Platform.isLinux) {
      await Process.run('xdg-open', [url]);
    }
  } catch (_) {
    /* ignore — пользователь увидит тихий no-op */
  }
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
