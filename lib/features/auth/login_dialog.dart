import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_type.dart';
import '../../core/api/oauth_token.dart';
import '../../core/api/providers.dart';
import '../../core/api/soundcloud_auth.dart';
import '../../core/api/token_verifier.dart';
import '../../core/api/webview_login.dart';
import '../../core/log/talker.dart';
import '../../shared/ui/ui.dart';
import '../../shared/url_share.dart';

/// Whether this computer can show the sign-in window.
final webviewAvailableProvider = Provider((_) => WebviewLogin.available);

/// Opens the sign-in window and waits for its outcome.
final webviewSignInProvider = Provider((_) => WebviewLogin.signIn);

final _signInWindowProvider = Provider(_SignInWindow.new);

/// The one sign-in window. It outlives the dialog: signing in there counts
/// even when the dialog is closed, and a new dialog joins the open window
/// instead of opening another, which would sign in twice.
class _SignInWindow {
  _SignInWindow(this._ref);

  final Ref _ref;

  /// Whether the open window ended in a sign-in; null when none is open.
  Future<bool>? get outcome => _outcome;
  Future<bool>? _outcome;

  Future<bool> signIn() =>
      _outcome ??= _run().whenComplete(() => _outcome = null);

  Future<bool> _run() async {
    final auth = _ref.read(authControllerProvider.notifier);
    final log = _ref.read(talkerProvider);
    try {
      final found = await _ref.read(webviewSignInProvider)(
        check: _ref.read(tokenVerifierProvider).check,
        onCounts: (cookies, candidates) => log.info(
          'login: $cookies cookie(s), $candidates token candidate(s)',
        ),
      );
      if (found == null) return false;
      unawaited(auth.signIn(found.token, userId: found.userId));
      return true;
    } catch (e) {
      // The type alone: a message could carry a part of the session.
      log.warning('login: window failed (${e.runtimeType})');
      rethrow;
    }
  }
}

Future<void> showLoginDialog(BuildContext context) => showWaveDialog<void>(
  context,
  title: 'Sign in',
  message: 'Use your SoundCloud account. A free one is enough.',
  content: (_) => const _LoginDialog(),
);

class _LoginDialog extends ConsumerStatefulWidget {
  const _LoginDialog();

  @override
  ConsumerState<_LoginDialog> createState() => _LoginDialogState();
}

class _LoginDialogState extends ConsumerState<_LoginDialog> {
  final _token = TextEditingController();
  bool _busy = false;
  bool _showHelp = false;
  String? _hint;

  @override
  void initState() {
    super.initState();
    _token.addListener(() => setState(() {}));
    unawaited(_closeWithWindow());
  }

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  void _done(String token, String userId) {
    ref.read(authControllerProvider.notifier).signIn(token, userId: userId);
    _close();
  }

  /// Does nothing when the dialog is already closing: a second pop would take
  /// the page below with it.
  void _close() {
    if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.of(context).pop();
  }

  /// A pasted value is checked with `/me` before anything is stored.
  Future<void> _save() async {
    if (_busy) return;
    final token = OauthToken.normalizePasted(_token.text);
    if (!OauthToken.looksPasteable(token)) {
      setState(() => _hint = 'not a token — it starts with 2- or eyJ');
      return;
    }
    setState(() {
      _busy = true;
      _hint = null;
    });
    final result = await ref.read(tokenVerifierProvider).check(token);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (result) {
      case TokenValid(:final userId):
        _done(token, userId);
      case TokenRejected():
        setState(() => _hint = "SoundCloud didn't accept this token");
      case TokenUnreachable():
        setState(() => _hint = "couldn't reach SoundCloud — try again");
    }
  }

  /// A window left open by an earlier dialog may sign in while this one is up.
  /// Pasting stays possible meanwhile.
  Future<void> _closeWithWindow() async {
    try {
      final signedIn = await ref.read(_signInWindowProvider).outcome;
      if (mounted && (signedIn ?? false)) _close();
    } catch (_) {
      // Logged by the window; the earlier dialog was the one waiting for it.
    }
  }

  Future<void> _webviewLogin() async {
    final window = ref.read(_signInWindowProvider);
    setState(() {
      _busy = true;
      _hint = null;
    });
    try {
      final available = await ref.read(webviewAvailableProvider)();
      if (!mounted) return;
      if (!available) {
        setState(() => _hint = 'webview unavailable — paste token below');
        return;
      }
      // A dead web session would only bounce back with the same old cookie.
      // Not under an open window: that would undo the sign-in going on there.
      if (window.outcome == null &&
          ref.read(authControllerProvider).sessionExpired) {
        await ref.read(webviewSessionClearerProvider)();
        if (!mounted) return;
      }
      final signedIn = await window.signIn();
      if (!mounted) return;
      if (signedIn) {
        _close();
        return;
      }
      setState(() => _hint = "couldn't read token — paste it below");
    } catch (e) {
      if (!mounted) return;
      setState(() => _hint = 'login failed — paste token below');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final hint = _hint;
    final pastedJwt = OauthToken.parse(
      OauthToken.normalizePasted(_token.text),
    ).isJwt;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WaveButton(
          label: _busy ? 'Waiting for sign-in…' : 'Continue with SoundCloud',
          kind: WaveButtonKind.primary,
          height: 44,
          loading: _busy,
          onTap: _busy ? null : _webviewLogin,
        ),
        if (hint != null) ...[const SizedBox(height: 12), _Problem(hint)],
        const SizedBox(height: 24),
        Text('Or paste an OAuth token', style: type.bodyStrong),
        const SizedBox(height: 8),
        WaveField(controller: _token, hint: '2-… or eyJ…'),
        if (pastedJwt) ...[
          const SizedBox(height: 8),
          Text(
            'This token expires, and a pasted one can’t be renewed. Sign in '
            'with the button above to stay signed in.',
            style: type.small,
          ),
        ],
        const SizedBox(height: 8),
        // On Windows the sign-in window may lag, so pasting is the main way in.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          children: [
            WaveButton(
              label: 'Open soundcloud.com',
              icon: WaveIcons.external,
              kind: WaveButtonKind.quiet,
              onTap: () => openExternalUrl('https://soundcloud.com'),
            ),
            WaveButton(
              label: _showHelp ? 'Hide help' : 'Token help',
              kind: WaveButtonKind.quiet,
              onTap: () => setState(() => _showHelp = !_showHelp),
            ),
          ],
        ),
        if (_showHelp) ...[const SizedBox(height: 8), const _TokenHelp()],
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          spacing: 8,
          children: [
            WaveButton(
              label: 'Cancel',
              onTap: () => Navigator.of(context).pop(),
            ),
            WaveButton(
              label: 'Save',
              onTap: _busy || _token.text.trim().isEmpty ? null : _save,
            ),
          ],
        ),
      ],
    );
  }
}

/// Why the last attempt did not work.
class _Problem extends StatelessWidget {
  const _Problem(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Icon(WaveIcons.warning, size: 18, color: context.colors.textHi),
        Expanded(
          child: Text(
            '${text[0].toUpperCase()}${text.substring(1)}',
            style: context.type.body,
          ),
        ),
      ],
    ),
  );
}

class _TokenHelp extends StatelessWidget {
  const _TokenHelp();

  static const _steps = [
    'Open soundcloud.com and sign in.',
    'Open the developer tools: F12 on Windows, ⌥⌘I on a Mac.',
    'Go to Application, Cookies, soundcloud.com.',
    'Copy the value of oauth_token.',
    'Paste it above and press Save.',
  ];

  @override
  Widget build(BuildContext context) {
    final style = context.type.small;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        for (final (i, step) in _steps.indexed)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 20, child: Text('${i + 1}.', style: style)),
              Expanded(child: Text(step, style: style)),
            ],
          ),
      ],
    );
  }
}
