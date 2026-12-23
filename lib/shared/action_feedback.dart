import 'package:flutter/material.dart';

import '../core/api/soundcloud_api.dart';
import '../core/api/webview_login.dart';
import '../features/auth/login_dialog.dart';
import 'widgets/toast.dart';

/// Реакция UI на исход API-write (лайк/репост). Тихо при [LikeOutcome.ok]; при
/// `blocked` — предложение пройти верификацию в браузере (капча/анти-абуз,
/// частый под VPN); при `failed` — короткое уведомление с указанием действия.
void showWriteOutcome(
  BuildContext context,
  LikeOutcome outcome, {
  String verb = 'like',
}) {
  if (outcome == LikeOutcome.ok) return;
  if (outcome == LikeOutcome.expired) {
    showToast(
      context,
      'Your session has expired',
      duration: const Duration(seconds: 6),
      action: (
        label: 'Sign in',
        onTap: () {
          if (context.mounted) showLoginDialog(context);
        },
      ),
    );
    return;
  }
  final blocked = outcome == LikeOutcome.blocked;
  showToast(
    context,
    blocked
        ? 'SoundCloud wants to check that you are human'
        : "Couldn't save your $verb",
    duration: Duration(seconds: blocked ? 6 : 3),
    action: blocked
        ? (label: 'Verify', onTap: WebviewLogin.openVerification)
        : null,
  );
}

/// Старая точка входа — оставлена для уже-существующих call-сайтов (TrackRow,
/// bottom_player); делегирует в обобщённый [showWriteOutcome].
void showLikeOutcome(BuildContext context, LikeOutcome outcome) =>
    showWriteOutcome(context, outcome, verb: 'like');
