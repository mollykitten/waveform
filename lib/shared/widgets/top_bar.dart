import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:window_manager/window_manager.dart';

import '../../app/shell/nav_history.dart';
import '../../app/shell/shell_layout.dart';
import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import '../../core/api/feeds.dart';
import '../../core/api/soundcloud_auth.dart';
import '../../core/cache/image_cache.dart';
import '../../features/auth/login_dialog.dart';
import '../../features/lyrics/open_lyrics.dart';
import '../../features/omnibox/omnibox_providers.dart';
import '../../features/player/player_controller.dart';
import '../../features/player/widgets/volume_button.dart';
import '../ui/ui.dart';
import 'window_controls.dart';

/// Back and forward, search, volume, settings and the account. The window is
/// dragged by whatever is left empty.
class TopBar extends StatelessWidget {
  const TopBar({super.key, required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    final controls = needsWindowControls;
    return SizedBox(
      height: ShellLayout.barHeight,
      child: Stack(
        children: [
          // Under the buttons, so that a double click on one is not taken for
          // a double click on the title bar.
          const Positioned.fill(
            child: DragToMoveArea(child: SizedBox.expand()),
          ),
          Padding(
            padding: EdgeInsets.only(
              left: 18,
              right: controls ? windowControlsWidth + 12 : 24,
            ),
            child: Row(
              children: [
                const _HistoryButtons(),
                const SizedBox(width: 6),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: const _SearchTrigger(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                _LyricsButton(location: location),
                const VolumeButton(),
                const SizedBox(width: 6),
                WaveIconButton(
                  icon: WaveIcons.settings,
                  label: 'Settings',
                  size: 18,
                  box: 34,
                  selected: location == '/settings',
                  onTap: () {
                    if (location != '/settings') context.push('/settings');
                  },
                ),
                const SizedBox(width: 18),
                const _Account(),
              ],
            ),
          ),
          if (controls)
            const Positioned(top: 0, right: 0, child: WindowControls()),
        ],
      ),
    );
  }
}

/// Leaves the page: closes it if it lies on another one, otherwise returns to
/// the place visited before.
void goBack(BuildContext context, WidgetRef ref) {
  if (context.canPop()) {
    ref.read(navHistoryProvider.notifier).stepping(-1);
    context.pop();
    return;
  }
  final previous = ref.read(navHistoryProvider).previous;
  if (previous == null) return;
  ref.read(navHistoryProvider.notifier).stepping(-1);
  context.go(previous);
}

void goForward(BuildContext context, WidgetRef ref) {
  final next = ref.read(navHistoryProvider).next;
  if (next == null) return;
  ref.read(navHistoryProvider.notifier).stepping(1);
  context.go(next);
}

class _HistoryButtons extends ConsumerWidget {
  const _HistoryButtons();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(navHistoryProvider);
    return Row(
      spacing: 6,
      children: [
        WaveIconButton(
          icon: WaveIcons.back,
          label: 'Back',
          size: 18,
          box: 32,
          onTap: history.previous == null ? null : () => goBack(context, ref),
        ),
        WaveIconButton(
          icon: WaveIcons.forward,
          label: 'Forward',
          size: 18,
          box: 32,
          onTap: history.next == null ? null : () => goForward(context, ref),
        ),
      ],
    );
  }
}

/// There while a track is in the player.
class _LyricsButton extends ConsumerWidget {
  const _LyricsButton({required this.location});

  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = location == lyricsPath;
    final playing = ref.watch(
      playerControllerProvider.select((player) => player.track != null),
    );
    if (!playing && !open) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: WaveIconButton(
        icon: WaveIcons.lyrics,
        label: open ? 'Close lyrics' : 'Lyrics',
        size: 18,
        box: 34,
        selected: open,
        onTap: () => toggleLyrics(context, ref, location),
      ),
    );
  }
}

/// Looks like a field, opens the ⌘K palette. Shows the query left in it.
class _SearchTrigger extends ConsumerWidget {
  const _SearchTrigger();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final mac = Theme.of(context).platform == TargetPlatform.macOS;
    return WavePressable(
      onTap: ref.read(omniboxOpenProvider.notifier).open,
      label: 'Search',
      scale: 1,
      builder: (context, states) => AnimatedContainer(
        duration: WaveMotion.fade(context, WaveMotion.hover),
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: states.hovered ? colors.surface2 : colors.surface,
          borderRadius: BorderRadius.circular(WaveShape.radiusControl),
        ),
        child: Row(
          spacing: 10,
          children: [
            Icon(WaveIcons.search, size: 17, color: colors.textMid),
            Expanded(
              child: ValueListenableBuilder(
                valueListenable: ref.watch(omniboxControllerProvider),
                builder: (context, value, _) => Text(
                  value.text.isEmpty ? 'Search' : value.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.body.copyWith(
                    color: value.text.isEmpty ? colors.textMid : null,
                  ),
                ),
              ),
            ),
            Text(mac ? '⌘K' : 'Ctrl K', style: context.type.small),
          ],
        ),
      ),
    );
  }
}

enum _AccountAction { profile, signOut }

/// Signed out: a button. Signed in: the avatar with its menu.
class _Account extends ConsumerWidget {
  const _Account();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    if (!auth.isAuthenticated) return const _SignIn('Sign in');
    if (!auth.sessionExpired) return const _Avatar();
    return const Row(
      spacing: 8,
      children: [
        WaveTooltip(
          message: 'Your session has expired',
          child: _SignIn('Sign in again'),
        ),
        _Avatar(),
      ],
    );
  }
}

class _SignIn extends StatelessWidget {
  const _SignIn(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => WaveButton(
    label: label,
    kind: WaveButtonKind.primary,
    height: 34,
    onTap: () => showLoginDialog(context),
  );
}

class _Avatar extends ConsumerWidget {
  const _Avatar();

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final handle = ref.read(railProvider).asData?.value.me?.handle;
    // The avatar may be rebuilt under the open menu.
    final auth = ref.read(authControllerProvider.notifier);
    final router = GoRouter.of(context);
    final action = await showWaveMenu<_AccountAction>(
      context,
      entries: [
        if (handle != null)
          const WaveMenuItem(
            value: _AccountAction.profile,
            label: 'Your profile',
            icon: WaveIcons.user,
          ),
        const WaveMenuItem(
          value: _AccountAction.signOut,
          label: 'Sign out',
          icon: WaveIcons.logout,
        ),
      ],
    );
    switch (action) {
      case _AccountAction.profile:
        router.go('/artist/${Uri.encodeComponent(handle!)}');
      case _AccountAction.signOut:
        auth.signOut();
      case null:
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(railProvider).asData?.value.me;
    final url = me?.avatarUrl;
    return WaveTooltip(
      message: 'Account',
      child: Builder(
        builder: (context) => WavePressable(
          onTap: () => _open(context, ref),
          label: 'Account',
          radius: 16,
          builder: (context, _) => WaveAvatar(
            name: me?.name ?? '',
            image: url == null || url.isEmpty
                ? null
                : CachedNetworkImageProvider(
                    url,
                    cacheManager: waveformImageCache,
                  ),
          ),
        ),
      ),
    );
  }
}
