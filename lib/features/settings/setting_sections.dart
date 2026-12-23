import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/appearance_prefs.dart';
import '../../app/theme/wave_type.dart';
import '../../core/api/feeds.dart';
import '../../core/api/soundcloud_auth.dart';
import '../../core/audio/playback_prefs.dart';
import '../../core/cache/image_cache.dart';
import '../../core/deeplinks/clipboard_watcher.dart';
import '../../core/update/app_version.dart';
import '../../core/update/update_backend.dart';
import '../../core/update/update_controller.dart';
import '../../shared/ui/ui.dart';
import '../../shared/url_share.dart';
import '../../shared/view_mode.dart';
import '../auth/login_dialog.dart';
import '../onboarding/onboarding_gate.dart';
import '../shortcuts/shortcut_list.dart';
import 'setting_row.dart';
import 'theme_picker.dart';

const _repo = 'github.com/mollykitten/waveform';

class AccountSettings extends ConsumerWidget {
  const AccountSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(authControllerProvider).isAuthenticated) {
      return SettingRow(
        title: 'Not signed in',
        caption: 'Your stream, likes and playlists appear after you sign in.',
        trailing: WaveButton(
          label: 'Sign in',
          kind: WaveButtonKind.primary,
          onTap: () => showLoginDialog(context),
        ),
      );
    }
    final me = ref.watch(railProvider).asData?.value.me;
    final avatar = me?.avatarUrl;
    return SettingRow(
      leading: WaveAvatar(
        name: me?.name ?? 'You',
        size: 56,
        image: avatar == null || avatar.isEmpty
            ? null
            : CachedNetworkImageProvider(
                avatar,
                cacheManager: waveformImageCache,
              ),
      ),
      title: me?.name ?? 'Your account',
      caption: me == null
          ? 'Signed in with SoundCloud'
          : 'Signed in as @${me.handle}',
      trailing: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (me != null)
            WaveButton(
              label: 'Open profile',
              onTap: () =>
                  context.push('/artist/${Uri.encodeComponent(me.handle)}'),
            ),
          WaveButton(
            label: 'Sign out',
            onTap: () => ref.read(authControllerProvider.notifier).signOut(),
          ),
        ],
      ),
    );
  }
}

class AppearanceSettings extends ConsumerWidget {
  const AppearanceSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Padding(
        padding: EdgeInsets.only(top: 4, bottom: 18),
        child: ThemePicker(),
      ),
      SettingRow(
        title: 'Color from the cover',
        caption:
            'The side column takes its color from the track that is playing.',
        trailing: WaveSwitch(
          label: 'Color from the cover',
          value: ref.watch(coverColorProvider),
          onChanged: ref.read(coverColorProvider.notifier).set,
        ),
      ),
      SettingRow(
        title: 'Library and search layout',
        trailing: WaveChoice(
          label: 'Library and search layout',
          options: const ['Tiles', 'List'],
          selected: ref.watch(viewModeProvider) == ViewMode.tiles ? 0 : 1,
          onSelect: (i) => ref
              .read(viewModeProvider.notifier)
              .set(i == 0 ? ViewMode.tiles : ViewMode.list),
        ),
      ),
      SettingRow(
        title: 'Reduce motion',
        caption: 'Follows the system setting when off.',
        trailing: WaveSwitch(
          label: 'Reduce motion',
          value: ref.watch(reduceMotionProvider),
          onChanged: ref.read(reduceMotionProvider.notifier).set,
        ),
      ),
    ],
  );
}

/// `4 s`, `3.5 s` or `Gapless`.
String crossfadeLabel(double ms) {
  if (ms == 0) return 'Gapless';
  final seconds = ms / 1000;
  return '${seconds.toStringAsFixed(seconds % 1 == 0 ? 0 : 1)} s';
}

class PlaybackSettings extends ConsumerWidget {
  const PlaybackSettings({super.key});

  static const _step = 500.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ms = ref.watch(playbackPrefsProvider).crossfadeMs.toDouble();
    return SettingRow(
      title: 'Crossfade between tracks',
      caption: 'At 0 seconds tracks play gapless.',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 14,
        children: [
          SizedBox(
            width: 190,
            child: WaveSlider(
              label: 'Crossfade between tracks',
              value: ms,
              max: 6000,
              step: _step,
              format: crossfadeLabel,
              onChanged: (v) => ref
                  .read(playbackPrefsProvider.notifier)
                  .setCrossfadeMs((v / _step).round() * _step.toInt()),
            ),
          ),
          SizedBox(
            width: 56,
            child: ExcludeSemantics(
              child: Text(crossfadeLabel(ms), style: context.type.body),
            ),
          ),
        ],
      ),
    );
  }
}

class LinkSettings extends ConsumerWidget {
  const LinkSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SettingRow(
    title: 'Offer to open copied links',
    caption:
        'When you copy a soundcloud.com link, Waveform asks whether to open '
        'it here.',
    trailing: WaveSwitch(
      label: 'Offer to open copied links',
      value: ref.watch(clipboardWatchEnabledProvider),
      onChanged: (_) =>
          ref.read(clipboardWatchEnabledProvider.notifier).toggle(),
    ),
  );
}

class StorageSettings extends StatefulWidget {
  const StorageSettings({super.key});

  @override
  State<StorageSettings> createState() => _StorageSettingsState();
}

class _StorageSettingsState extends State<StorageSettings> {
  bool _busy = false;

  Future<void> _clear() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await waveformImageCache.emptyCache();
      if (mounted) showToast(context, 'Downloaded covers cleared');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SettingRow(
    title: 'Downloaded covers',
    caption: 'Covers are kept so lists open faster.',
    trailing: WaveButton(label: 'Clear', loading: _busy, onTap: _clear),
  );
}

class ShortcutSettings extends StatelessWidget {
  const ShortcutSettings({super.key});

  @override
  Widget build(BuildContext context) => ShortcutList(isMac: Platform.isMacOS);
}

String updateCaption(UpdateState state, DateTime now) {
  if (state.checking) return 'Checking…';
  final available = state.available;
  if (available != null) return 'Waveform $available is available.';
  final at = state.lastCheck?.toLocal();
  if (at == null) return 'Never checked.';
  String two(int n) => n.toString().padLeft(2, '0');
  final days = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(at.year, at.month, at.day)).inDays;
  final day = switch (days) {
    0 => 'today',
    1 => 'yesterday',
    _ => 'on ${at.year}-${two(at.month)}-${two(at.day)}',
  };
  return 'Checked $day at ${two(at.hour)}:${two(at.minute)}.';
}

class UpdateSettings extends ConsumerWidget {
  const UpdateSettings({super.key});

  Future<void> _install(
    BuildContext context,
    UpdateController controller,
  ) async {
    final result = await controller.installAvailable();
    if (!context.mounted || result == null) return;
    showToast(
      context,
      result == UpdateInstall.started
          ? 'Updating in the background. Restart Waveform when it finishes.'
          : 'Opened the release page',
    );
  }

  Future<void> _check(BuildContext context, UpdateController controller) async {
    final outcome = await controller.checkNow();
    if (!context.mounted || outcome != UpdateOutcome.failed) return;
    showToast(context, "Couldn't check for updates");
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const title = 'Waveform $kAppVersion';
    if (ref.watch(updateBackendProvider) is NoopUpdateBackend) {
      return const SettingRow(title: title);
    }
    final state = ref.watch(updateControllerProvider);
    final controller = ref.read(updateControllerProvider.notifier);
    final canInstall = state.available != null;
    return SettingRow(
      title: title,
      caption: updateCaption(state, DateTime.now()),
      trailing: WaveButton(
        label: canInstall ? 'Update' : 'Check for updates',
        loading: state.checking,
        onTap: () => canInstall
            ? _install(context, controller)
            : _check(context, controller),
      ),
    );
  }
}

class AboutSettings extends ConsumerWidget {
  const AboutSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SettingRow(
        title: 'Source code',
        caption: _repo,
        trailing: WaveButton(
          label: 'Open',
          onTap: () => openExternalUrl('https://$_repo'),
        ),
      ),
      SettingRow(
        title: 'Logs',
        caption: 'What the app has been doing, for bug reports.',
        trailing: WaveButton(
          label: 'Open logs',
          onTap: () => context.push('/logs'),
        ),
      ),
      SettingRow(
        title: 'Welcome tour',
        caption: 'The five steps shown on the first launch.',
        trailing: WaveButton(
          label: 'Show again',
          onTap: () {
            ref.read(onboardingGateProvider).reset();
            context.go('/welcome');
          },
        ),
      ),
    ],
  );
}
