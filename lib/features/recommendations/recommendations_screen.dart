import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/shell/page_frame.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_type.dart';
import '../../core/api/soundcloud_auth.dart';
import '../../core/recommendations/co_likers_job.dart';
import '../../core/recommendations/models.dart';
import '../../core/recommendations/providers.dart';
import '../../shared/models/track.dart';
import '../../shared/ui/ui.dart';
import '../../shared/widgets/cover_tone.dart';
import '../auth/login_dialog.dart';
import '../player/player_controller.dart';
import 'wave_controller.dart';
import 'widgets/wave_footer.dart';
import 'widgets/wave_ribbon.dart';

/// "My wave": one button in the middle of the wave and the track under it, all
/// in the colours of the cover.
class RecommendationsScreen extends ConsumerStatefulWidget {
  const RecommendationsScreen({super.key});

  @override
  ConsumerState<RecommendationsScreen> createState() =>
      _RecommendationsScreenState();
}

class _RecommendationsScreenState extends ConsumerState<RecommendationsScreen> {
  bool _starting = false;
  int _epoch = 0;

  @override
  void initState() {
    super.initState();
    ref.read(coLikersJobProvider).start();
  }

  @override
  void dispose() {
    _epoch++;
    super.dispose();
  }

  Future<void> _start() async {
    if (_starting ||
        ref.read(waveControllerProvider).discovering ||
        ref.read(recommendationsProvider).busy) {
      return;
    }
    if (!ref.read(authControllerProvider).isAuthenticated) return;
    final epoch = ++_epoch;
    setState(() => _starting = true);
    try {
      await ref.read(waveControllerProvider.notifier).start();
    } finally {
      if (mounted && epoch == _epoch) setState(() => _starting = false);
    }
  }

  void _cancel() {
    _epoch++;
    ref.read(waveControllerProvider.notifier).cancel();
    setState(() => _starting = false);
  }

  _WaveView _view() {
    final result = ref.watch(recommendationsProvider);
    final wave = ref.watch(waveControllerProvider);
    final authed = ref.watch(
      authControllerProvider.select((auth) => auth.isAuthenticated),
    );
    final (track, playing) = ref.watch(
      playerControllerProvider.select((p) => (p.track, p.isPlaying)),
    );
    final item = result.items
        .where((item) => item.track.id == track?.id)
        .firstOrNull;
    // A wave that ran out of candidates is over, but its track plays on.
    if (track != null &&
        item != null &&
        (wave.active || result.error != null)) {
      return _OnAir(
        track: track,
        playing: playing,
        source: item.source,
        failure: wave.discovering ? null : result.error,
      );
    }
    if (_starting || wave.discovering || result.busy) return const _Searching();
    if (!authed) return const _SignedOut();
    if (result.error case final failure?) return _Failed(failure);
    return const _Ready();
  }

  @override
  Widget build(BuildContext context) {
    final view = _view();
    return PageFrame(
      child: CoverTone(
        child: _WaveStage(
          view: view,
          onPlay: switch (view) {
            _OnAir() => ref.read(playerControllerProvider.notifier).toggle,
            // While searching a press changes nothing, yet the button stays lit.
            _Ready() || _Failed() || _Searching() => _start,
            _SignedOut() => null,
          },
          onRetry: _start,
          onCancel: _cancel,
        ),
      ),
    );
  }
}

/// What the screen is showing.
sealed class _WaveView {
  const _WaveView();
}

class _Ready extends _WaveView {
  const _Ready();
}

class _Searching extends _WaveView {
  const _Searching();
}

class _SignedOut extends _WaveView {
  const _SignedOut();
}

class _Failed extends _WaveView {
  const _Failed(this.failure);
  final WaveFailure failure;
}

/// A track of the wave is in the player.
class _OnAir extends _WaveView {
  const _OnAir({
    required this.track,
    required this.playing,
    required this.source,
    this.failure,
  });

  final Track track;
  final bool playing;
  final WaveSource source;

  /// Set once the wave found nothing to go on with.
  final WaveFailure? failure;
}

class _WaveStage extends StatelessWidget {
  const _WaveStage({
    required this.view,
    required this.onPlay,
    required this.onRetry,
    required this.onCancel,
  });

  static const _button = 92.0;

  /// Space under the track, as a share of the height.
  static const _margin = 0.07;

  final _WaveView view;
  final VoidCallback? onPlay;
  final VoidCallback onRetry;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final view = this.view;
    final playing = view is _OnAir && view.playing;
    return ColoredBox(
      color: context.colors.bg,
      child: Padding(
        // Both are zero once the bars stop covering the page.
        padding: const EdgeInsets.only(
          top: AppTheme.topBarHeight,
          bottom: AppTheme.playerHeight,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final height = constraints.maxHeight;
            return Stack(
              children: [
                Positioned.fill(
                  child: WaveRibbon(
                    open: view is _OnAir || view is _Searching,
                    playing: playing,
                  ),
                ),
                Positioned(
                  top: height * ribbonCentre - _button / 2,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: WavePlayButton(
                      key: const ValueKey('wave-primary'),
                      playing: playing,
                      loading: view is _Searching,
                      size: _button,
                      label: playing ? 'Pause My wave' : 'Play My wave',
                      onTap: onPlay,
                    ),
                  ),
                ),
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: height * _margin,
                  child: _Footer(
                    view: view,
                    onRetry: onRetry,
                    onCancel: onCancel,
                  ),
                ),
                // Below the track, so that it never lifts the title.
                Positioned(
                  left: 24,
                  right: 24,
                  top: height * (1 - _margin) + 4,
                  child: Center(
                    child: _Reason(view: view, onRetry: onRetry),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.view,
    required this.onRetry,
    required this.onCancel,
  });

  /// Height of the track, kept by every state so that the title stays put.
  static const _row = 49.0;

  final _WaveView view;
  final VoidCallback onRetry;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 18,
    children: [
      Semantics(
        header: true,
        child: Text('My wave', style: context.type.display),
      ),
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _row),
        child: Center(
          heightFactor: 1,
          child: WaveSwap(
            id: view.runtimeType,
            alignment: Alignment.center,
            child: switch (view) {
              _OnAir(:final track) => WaveNowPlaying(track: track),
              _Ready() => const WaveNotice(
                text: 'Starts from your likes and recent plays',
              ),
              _Searching() => WaveNotice(
                text: 'Finding your next tracks…',
                action: WaveButton(label: 'Cancel', onTap: onCancel),
              ),
              _SignedOut() => WaveNotice(
                text: 'Sign in to build your wave from your likes',
                action: WaveButton(
                  label: 'Sign in',
                  kind: WaveButtonKind.primary,
                  onTap: () => showLoginDialog(context),
                ),
              ),
              _Failed(:final failure) => WaveNotice(
                text: waveFailureText(failure),
                action: WaveButton(
                  label: 'Try again',
                  icon: WaveIcons.refresh,
                  onTap: onRetry,
                ),
              ),
            },
          ),
        ),
      ),
    ],
  );
}

/// Why this track, or that the wave has nothing after it.
class _Reason extends StatelessWidget {
  const _Reason({required this.view, required this.onRetry});

  final _WaveView view;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final view = this.view;
    if (view is! _OnAir) return const SizedBox.shrink();
    final failure = view.failure;
    final type = context.type;
    return WaveSwap(
      id: failure ?? view.source,
      alignment: Alignment.topCenter,
      child: failure == null
          ? Text(
              waveReason(view.source),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: type.small,
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                Flexible(
                  child: Text(
                    waveFailureText(failure),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.small,
                  ),
                ),
                WavePressable(
                  label: 'Try again',
                  onTap: onRetry,
                  builder: (context, states) => Text(
                    'Try again',
                    style: type.small.copyWith(color: context.colors.textHi),
                  ),
                ),
              ],
            ),
    );
  }
}
