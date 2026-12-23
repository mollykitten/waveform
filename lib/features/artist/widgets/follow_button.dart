import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/followed_users.dart';
import '../../../core/api/soundcloud_auth.dart';
import '../../../shared/action_feedback.dart';
import '../../../shared/models/artist.dart';
import '../../../shared/ui/ui.dart';
import '../../auth/login_dialog.dart';

/// Whether the user is signed in; offers to sign in when not.
bool signedInOrAsk(BuildContext context, WidgetRef ref) {
  if (ref.read(authControllerProvider).isAuthenticated) return true;
  showLoginDialog(context);
  return false;
}

/// Follows [artist] or stops. Nothing on the user's own page.
class FollowButton extends ConsumerWidget {
  const FollowButton({
    super.key,
    required this.artist,
    this.kind = WaveButtonKind.primary,
    this.height = 36,
  });

  final Artist artist;

  /// The look while not following; a followed artist is always quieter.
  final WaveButtonKind kind;
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final own = ref.watch(
      authControllerProvider.select((auth) => auth.userId == artist.id),
    );
    if (own) return const SizedBox.shrink();
    final following = ref.watch(
      followedUsersProvider.select((ids) => ids.contains(artist.id)),
    );
    return WaveButton(
      label: following ? 'Following' : 'Follow',
      kind: following && kind == WaveButtonKind.primary
          ? WaveButtonKind.secondary
          : kind,
      height: height,
      onTap: () => _toggle(context, ref),
    );
  }

  Future<void> _toggle(BuildContext context, WidgetRef ref) async {
    if (!signedInOrAsk(context, ref)) return;
    final outcome = await ref
        .read(followedUsersProvider.notifier)
        .toggle(artist.id);
    if (context.mounted) showWriteOutcome(context, outcome, verb: 'follow');
  }
}
