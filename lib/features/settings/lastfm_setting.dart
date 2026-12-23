import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/lastfm/lastfm_constants.dart';
import '../../core/lastfm/lastfm_session.dart';
import '../../core/log/talker.dart';
import '../../shared/ui/ui.dart';
import '../../shared/url_share.dart';
import 'setting_row.dart';

/// Connects and disconnects Last.fm, or says why this build cannot.
class LastfmSetting extends ConsumerStatefulWidget {
  const LastfmSetting({super.key, required this.configured});

  /// Whether the build carries a Last.fm key.
  final bool configured;

  @override
  ConsumerState<LastfmSetting> createState() => _LastfmSettingState();
}

class _LastfmSettingState extends ConsumerState<LastfmSetting> {
  bool _busy = false;

  Future<void> _connect() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final client = ref.read(lastfmClientProvider);
      final token = await client.getAuthToken();
      if (token == null) throw 'auth.getToken returned null';
      final authUrl =
          'https://www.last.fm/api/auth/'
          '?api_key=$lastfmApiKey&token=$token';
      await openExternalUrl(authUrl);
      if (!mounted) return;
      final ok = await showWaveDialog<bool>(
        context,
        title: 'Connect Last.fm',
        message: 'Allow Waveform in your browser, then press Continue.',
        actions: const [
          WaveDialogAction(label: 'Cancel', value: false),
          WaveDialogAction(
            label: 'Continue',
            value: true,
            kind: WaveButtonKind.primary,
          ),
        ],
      );
      if (ok != true) return;
      final session = await client.getSession(token);
      if (session == null) throw 'auth.getSession returned null';
      ref
          .read(lastfmSessionProvider.notifier)
          .set(LastfmSession(key: session.key, name: session.name));
      if (mounted) showToast(context, 'Connected to Last.fm');
    } catch (e, st) {
      ref.read(talkerProvider).warning('lastfm connect failed', e, st);
      if (mounted) showToast(context, "Couldn't connect to Last.fm");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const title = 'Send plays to Last.fm';
    if (!widget.configured) {
      return const SettingRow(
        title: title,
        caption:
            'This build has no Last.fm key. Pass LASTFM_API_KEY and '
            'LASTFM_SHARED_SECRET through --dart-define to turn it on.',
      );
    }
    final session = ref.watch(lastfmSessionProvider);
    if (session == null) {
      return SettingRow(
        title: title,
        caption: 'Keeps your listening history on your Last.fm profile.',
        trailing: WaveButton(label: 'Connect', loading: _busy, onTap: _connect),
      );
    }
    return SettingRow(
      title: title,
      caption: 'Connected as ${session.name}.',
      trailing: WaveButton(
        label: 'Disconnect',
        onTap: () => ref.read(lastfmSessionProvider.notifier).clear(),
      ),
    );
  }
}
