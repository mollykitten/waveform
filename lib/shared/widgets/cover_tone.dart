import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_theme.dart';
import '../../app/theme/appearance_prefs.dart';
import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_motion.dart';
import '../../core/cover/cover_palette.dart';
import '../../core/cover/cover_providers.dart';
import '../../core/cover/cover_seed.dart';
import '../../features/player/player_controller.dart';
import '../ui/ui.dart';

export '../../app/theme/appearance_prefs.dart' show coverColorProvider;

/// The cover whose colour tints [CoverTone].
final coverToneUrlProvider = Provider<String?>(
  (ref) => ref.watch(
    playerControllerProvider.select((state) => state.track?.coverUrl),
  ),
);

/// Waits between attempts at a cover that could not be read, so that a colour
/// missed while offline still arrives. The last delay repeats.
const _retryDelays = [
  Duration(seconds: 5),
  Duration(seconds: 15),
  Duration(seconds: 45),
  Duration(minutes: 2),
  Duration(minutes: 5),
];

/// Repaints its subtree in the colours of the playing cover: [WaveColors] and
/// the default text and icon colours are replaced. It paints no background.
///
/// Without a cover, or with the setting off, the subtree sits on `surface`.
///
/// Not [active], it leaves the colours alone. For a part of the window that
/// follows the cover on some pages only: it turns as fast as the page does.
class CoverTone extends ConsumerWidget {
  const CoverTone({super.key, this.active = true, required this.child});

  final bool active;

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(coverColorProvider);
    final url = enabled ? ref.watch(coverToneUrlProvider) : null;
    return _SeedResolver(url: url, active: active, child: child);
  }
}

/// Turns a url into a seed, keeping the previous one while the next is read.
class _SeedResolver extends ConsumerStatefulWidget {
  const _SeedResolver({
    required this.url,
    required this.active,
    required this.child,
  });

  final String? url;
  final bool active;
  final Widget child;

  @override
  ConsumerState<_SeedResolver> createState() => _SeedResolverState();
}

class _SeedResolverState extends ConsumerState<_SeedResolver> {
  CoverSeed? _seed;
  Timer? _retry;
  int _attempt = 0;

  @override
  void didUpdateWidget(_SeedResolver old) {
    super.didUpdateWidget(old);
    if (old.url == widget.url) return;
    _stopRetrying();
    _attempt = 0;
  }

  @override
  void dispose() {
    _stopRetrying();
    super.dispose();
  }

  void _stopRetrying() {
    _retry?.cancel();
    _retry = null;
  }

  void _scheduleRetry(String url) {
    if (_retry != null) return;
    final delay = _retryDelays[_attempt.clamp(0, _retryDelays.length - 1)];
    _retry = Timer(delay, () {
      _retry = null;
      _attempt++;
      ref.invalidate(coverSeedProvider(url));
    });
  }

  CoverSeed? _resolve() {
    final url = widget.url;
    if (url == null) return null;
    final seed = ref.watch(coverSeedProvider(url));
    if (seed.isLoading) return _seed;
    final value = seed.value;
    if (value == null) _scheduleRetry(url);
    return value;
  }

  @override
  Widget build(BuildContext context) {
    _seed = _resolve();
    return _Tint(seed: _seed, active: widget.active, child: widget.child);
  }
}

/// Moves from the colours on screen to those of a new [seed].
class _Tint extends StatefulWidget {
  const _Tint({required this.seed, required this.active, required this.child});

  final CoverSeed? seed;
  final bool active;
  final Widget child;

  @override
  State<_Tint> createState() => _TintState();
}

class _TintState extends State<_Tint> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: 1,
  );
  late Curve _curve;
  late WaveColors _from;
  late WaveColors _shown;
  Brightness? _brightness;
  ThemeData? _theme;

  /// The palette flips with the theme's brightness in one step, unlike the
  /// theme's own colours, so it gets the same transition as a new cover.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final brightness = Theme.of(context).brightness;
    final flipped = _brightness != null && _brightness != brightness;
    _brightness = brightness;
    if (flipped && widget.active && widget.seed != null) _moveFromShown();
  }

  @override
  void didUpdateWidget(_Tint old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) {
      _moveFromShown(
        WaveInput.keyboard ? Duration.zero : WaveMotion.page,
        WaveMotion.easeOut,
      );
    } else if (widget.active && old.seed != widget.seed) {
      _moveFromShown();
    }
  }

  void _moveFromShown([
    Duration full = WaveMotion.color,
    Curve curve = WaveMotion.easeInOut,
  ]) {
    final duration = WaveMotion.move(context, full);
    if (duration == Duration.zero) {
      _controller.value = 1;
      return;
    }
    _from = _shown;
    _curve = curve;
    _controller
      ..duration = duration
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Kept while the colours stay the same: an equal but new theme would rebuild
  /// everything below.
  ThemeData _themeOf(WaveColors colors, Brightness brightness) {
    final last = _theme;
    if (last != null &&
        last.brightness == brightness &&
        last.extension<WaveColors>() == colors) {
      return last;
    }
    return _theme = AppTheme.of(colors, brightness);
  }

  /// Recomputed on every build, so a theme change passes straight through.
  WaveColors _target(ThemeData theme) {
    final base = context.colors;
    if (!widget.active) return base;
    final seed = widget.seed;
    if (seed == null) {
      return base.copyWith(
        bg: base.surface,
        surface: base.surface2,
        surface2: base.surface2,
      );
    }
    final palette = coverPalette(seed, theme.brightness);
    return WaveColors(
      bg: palette.cover,
      surface: palette.coverSurface,
      surface2: palette.coverLine,
      line: palette.coverLine,
      waveLow: palette.coverLine,
      textHi: palette.coverHi,
      accent: palette.coverHi,
      textMid: palette.coverMid,
      wave: palette.coverWave,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final target = _target(theme);
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final colors = _shown = _controller.isCompleted
            ? target
            : _from.lerp(target, _curve.transform(_controller.value));
        return Theme(
          data: _themeOf(colors, theme.brightness),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: colors.textHi),
            child: IconTheme.merge(
              data: IconThemeData(color: colors.textMid),
              child: child!,
            ),
          ),
        );
      },
    );
  }
}
