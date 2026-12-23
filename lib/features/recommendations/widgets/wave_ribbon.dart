import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../app/theme/app_theme.dart';
import '../../../app/theme/wave_colors.dart';
import '../../../app/theme/wave_motion.dart';

/// Threads of the wave and the straight pieces each of them is made of.
const ribbonThreads = 64;
const ribbonSteps = 150;

/// Where the threads part, as a share of the height: the place of the button.
const ribbonCentre = 0.43;

/// The picture of a wave that does not move, the one in the design.
const _stillTime = 7.0;

/// The wave of threads that folds over itself and parts around a button at
/// [ribbonCentre] of its height. It fills the space it is given, takes no
/// clicks and says nothing to a screen reader.
///
/// The colours come from the nearest theme: the hue of the cover inside a
/// `CoverTone`, greys with an orange heart anywhere else.
///
/// Only the canvas repaints. The motion stands still while the window is
/// inactive, the screen is covered, or motion is reduced.
class WaveRibbon extends StatefulWidget {
  const WaveRibbon({super.key, this.open = false, this.playing = false})
    : still = false;

  /// A picture: the wave of the design, never moving.
  const WaveRibbon.still({super.key})
    : open = true,
      playing = true,
      still = true;

  /// Whether the folds are spread out; turning it on unfolds them.
  final bool open;

  /// Livelier folds with a light ripple. Turning it off calms the wave down
  /// to a slow drift within a second.
  final bool playing;
  final bool still;

  @override
  State<WaveRibbon> createState() => _WaveRibbonState();
}

class _WaveRibbonState extends State<WaveRibbon>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static final _picture = WaveRibbonMotion.still();

  late final WaveRibbonMotion _motion = WaveRibbonMotion(
    open: widget.open,
    playing: widget.playing,
  );
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  bool _foreground = true;
  bool _moving = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(WaveRibbon old) {
    super.didUpdateWidget(old);
    _motion.aim(open: widget.open, playing: widget.playing);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  void _sync() {
    _moving = !widget.still && !WaveMotion.reduced(context);
    final run = _moving && _foreground;
    if (run == _ticker.isActive) return;
    if (run) {
      _last = Duration.zero;
      _ticker.start();
    } else {
      _ticker.stop();
    }
  }

  void _tick(Duration elapsed) {
    final seconds = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _motion.advance(seconds);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: WaveRibbonPainter(
            pixelRatio: MediaQuery.devicePixelRatioOf(context),
            motion: _moving ? _motion : _picture,
            colors: WaveRibbonColors.of(
              context.colors,
              Theme.of(context).brightness,
            ),
          ),
        ),
      ),
    ),
  );
}

/// The state of a moving wave. Every value heads for its target from where it
/// is, so a change of mind halfway shows no seam.
class WaveRibbonMotion extends ChangeNotifier {
  WaveRibbonMotion({required bool open, required bool playing})
    : _energy = _Spring(playing ? 1 : 0),
      _fold = _Spring(open ? 1 : _folded);

  WaveRibbonMotion.still() : this(open: true, playing: true);

  /// Height of the folds before the wave has been started.
  static const _folded = 0.4;

  /// Pace of the drift next to a playing wave.
  static const _calmPace = 0.4;

  /// After a pause of the ticker the wave goes on instead of catching up.
  static const _longestFrame = 0.05;

  final _Spring _energy;
  final _Spring _fold;

  /// Seconds of the wave, not of the clock.
  double get time => _time;
  double _time = _stillTime;

  /// From a calm drift, 0, to playing, 1.
  double get energy => _energy.value;

  /// How far the folds are spread, up to 1.
  double get fold => _fold.value;

  void aim({required bool open, required bool playing}) {
    _energy.target = playing ? 1 : 0;
    _fold.target = open ? 1 : _folded;
  }

  void advance(double seconds) {
    final dt = seconds.clamp(0.0, _longestFrame);
    _energy.advance(dt);
    _fold.advance(dt);
    _time += dt * (_calmPace + (1 - _calmPace) * energy);
    notifyListeners();
  }
}

/// A critically damped spring that settles in a second.
class _Spring {
  _Spring(this.value) : target = value;

  static const _stiffness = 6.5;

  double value;
  double target;
  double _speed = 0;

  void advance(double dt) {
    final away = value - target;
    final pull = _speed + _stiffness * away;
    final decay = math.exp(-_stiffness * dt);
    value = target + (away + pull * dt) * decay;
    _speed = (_speed - _stiffness * pull * dt) * decay;
    if ((value - target).abs() < 1e-3 && _speed.abs() < 1e-3) {
      value = target;
      _speed = 0;
    }
  }
}

/// Colours along a thread: [edge] at the sides, [middle] between, [heart]
/// around the button.
@immutable
class WaveRibbonColors {
  const WaveRibbonColors({
    required this.edge,
    required this.middle,
    required this.heart,
    required this.fill,
  });

  factory WaveRibbonColors.of(WaveColors colors, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    // A cover replaces the accent in the theme around, and the light in the
    // middle must stay warm, so this one comes from the theme of the app.
    final warm = (dark ? AppTheme.dark : AppTheme.light).colorScheme.primary;
    final cover = _share(colors.accent, from: warm, to: colors.textHi);
    final glow = dark ? 0.155 + 0.165 * cover : 0.12 * cover;
    return WaveRibbonColors(
      edge: Color.lerp(
        colors.wave,
        colors.textMid,
        (dark ? 0.2 : 0.5) * cover,
      )!,
      middle: colors.textMid,
      heart: Color.lerp(warm, colors.textHi, glow)!,
      fill: dark ? 0.07 : 0.055,
    );
  }

  final Color edge;
  final Color middle;
  final Color heart;

  /// Opacity of the cloth between the threads.
  final double fill;

  /// How far [color] has gone on its way, so that a change of cover is smooth.
  static double _share(Color color, {required Color from, required Color to}) {
    double distance(Color a, Color b) => math.sqrt(
      math.pow(a.r - b.r, 2) + math.pow(a.g - b.g, 2) + math.pow(a.b - b.b, 2),
    );
    final whole = distance(from, to);
    return whole == 0 ? 0 : (distance(from, color) / whole).clamp(0, 1);
  }

  @override
  bool operator ==(Object other) =>
      other is WaveRibbonColors &&
      other.edge == edge &&
      other.middle == middle &&
      other.heart == heart &&
      other.fill == fill;

  @override
  int get hashCode => Object.hash(edge, middle, heart, fill);
}

/// Fills [ys] with the height of every point, thread after thread.
void layOutRibbon(
  Float32List ys,
  Size size, {
  required double time,
  required double energy,
  required double fold,
}) {
  final centre = size.height * ribbonCentre;
  final eye = size.shortestSide * 0.135;
  final reach = math.min(size.height * 0.235, size.width * 0.24);
  for (var j = 0; j <= ribbonSteps; j++) {
    // Everything that is the same for all threads of the column.
    final x = j / ribbonSteps - 0.5;
    final near = math.exp(-math.pow(x * size.width / (eye * 2.1), 2));
    final far = 1 - near;
    final s = x * 6.2;
    final swell = 0.5 + 0.3 * math.sin(s * 0.7 - time * 0.17);
    final drift =
        math.sin(s * 0.85 - time * 0.2) * 0.34 +
        math.sin(s * 1.9 + time * 0.13) * 0.12;
    final gap = eye * 1.12 * math.sqrt(near);
    final twist = far * reach * fold * swell * (0.75 + 0.35 * energy);
    final ripple = math.sin(s * 2.3 - time * 0.5) * reach * 0.05 * energy * far;
    final base = centre + far * reach * fold * drift;
    for (var i = 0; i < ribbonThreads; i++) {
      final u = i / (ribbonThreads - 1) * 2 - 1;
      ys[i * (ribbonSteps + 1) + j] =
          base +
          u.sign * gap +
          u * reach * 0.5 * near +
          twist * u * math.cos(s * 0.95 + time * 0.22 + u * 0.55) +
          ripple * math.sin(s * 9 + time * 1.6 + u * 2.4);
    }
  }
}

/// Paints the wave of [motion] and repaints when it moves.
///
/// All of it is one mesh with colours in its corners: under 1 ms of raster.
/// Stroking the threads as paths looks the same and took 34 ms.
class WaveRibbonPainter extends CustomPainter {
  WaveRibbonPainter({
    required this.motion,
    required this.colors,
    this.pixelRatio = 2,
  }) : super(repaint: motion);

  final WaveRibbonMotion motion;
  final WaveRibbonColors colors;

  /// Pixels in a point, for the width of the soft edge of a thread.
  final double pixelRatio;

  static const _half = ribbonThreads ~/ 2;
  static const _band = 6;
  static const _columns = ribbonSteps + 1;

  /// Corners across a thread: soft edge, body, body, soft edge.
  static const _across = 4;
  static const _points = ribbonThreads * _columns;

  static final _indices = _weave();

  final _ys = Float32List(_points);
  final _corners = Float32List(_points * (1 + _across) * 2);
  final _tints = Int32List(_points * (1 + _across));
  final _paint = Paint();
  double? _tintedEnergy;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    layOutRibbon(
      _ys,
      size,
      time: motion.time,
      energy: motion.energy,
      fold: motion.fold,
    );
    _tint();
    _place(size.width / ribbonSteps);
    final mesh = ui.Vertices.raw(
      VertexMode.triangles,
      _corners,
      colors: _tints,
      indices: _indices,
    );
    canvas.drawVertices(mesh, BlendMode.dst, _paint);
    mesh.dispose();
  }

  static bool _hem(int thread) =>
      thread == 0 ||
      thread == ribbonThreads - 1 ||
      thread == _half ||
      thread == _half - 1;

  /// Triangles of the cloth and, over it, of the threads.
  static Uint16List _weave() {
    final indices = <int>[];
    void quad(int a, int b, int c, int d) => indices.addAll([a, b, c, b, d, c]);
    for (var i = 0; i < ribbonThreads - _band; i += 3) {
      // The cloth is torn where the threads part.
      if (i < _half && i + _band >= _half) continue;
      for (var j = 0; j < ribbonSteps; j++) {
        final top = i * _columns + j;
        final bottom = top + _band * _columns;
        quad(top, top + 1, bottom, bottom + 1);
      }
    }
    for (var i = 0; i < ribbonThreads; i++) {
      for (var j = 0; j < ribbonSteps; j++) {
        final first = _points + (i * _columns + j) * _across;
        for (var k = first; k < first + _across - 1; k++) {
          quad(k, k + _across, k + 1, k + 1 + _across);
        }
      }
    }
    return Uint16List.fromList(indices);
  }

  void _place(double step) {
    var cloth = 0;
    var thread = _points * 2;
    final soft = 0.5 / pixelRatio;
    for (var i = 0; i < ribbonThreads; i++) {
      final half = _hem(i) ? 0.8 : 0.5;
      final row = i * _columns;
      for (var j = 0; j < _columns; j++) {
        final x = j * step;
        final y = _ys[row + j];
        _corners[cloth++] = x;
        _corners[cloth++] = y;
        final before = j == 0 ? j : j - 1;
        final after = j == ribbonSteps ? j : j + 1;
        final rise = _ys[row + after] - _ys[row + before];
        final run = (after - before) * step;
        final length = math.sqrt(rise * rise + run * run);
        final acrossX = -rise / length;
        final acrossY = run / length;
        for (var k = 0; k < _across; k++) {
          final reach = switch (k) {
            0 => -half - soft,
            1 => -half + soft,
            2 => half - soft,
            _ => half + soft,
          };
          _corners[thread++] = x + acrossX * reach;
          _corners[thread++] = y + acrossY * reach;
        }
      }
    }
  }

  void _tint() {
    if (_tintedEnergy == motion.energy) return;
    _tintedEnergy = motion.energy;
    final strength = 0.7 + 0.3 * motion.energy;
    final fill = _gradient(colors.fill);
    final faint = _gradient(0.3 * strength);
    final plain = _gradient(0.55 * strength);
    final bright = _gradient(0.95 * strength);
    var thread = _points;
    for (var i = 0; i < ribbonThreads; i++) {
      final along = _hem(i) ? bright : (i % 4 == 0 ? plain : faint);
      for (var j = 0; j < _columns; j++) {
        _tints[i * _columns + j] = fill[j];
        final clear = along[j] & 0x00FFFFFF;
        _tints[thread++] = clear;
        _tints[thread++] = along[j];
        _tints[thread++] = along[j];
        _tints[thread++] = clear;
      }
    }
  }

  /// The colour of every column at opacity [k].
  Int32List _gradient(double k) {
    final stops = [
      (0.0, colors.edge, 0.0),
      (0.14, colors.edge, 0.75),
      (0.36, colors.middle, 1.0),
      (0.5, colors.heart, 1.0),
      (0.66, colors.middle, 1.0),
      (0.88, colors.edge, 0.7),
      (1.0, colors.edge, 0.0),
    ];
    final result = Int32List(_columns);
    var next = 1;
    for (var j = 0; j < _columns; j++) {
      final x = j / ribbonSteps;
      while (x > stops[next].$1) {
        next++;
      }
      final (from, a, alphaA) = stops[next - 1];
      final (to, b, alphaB) = stops[next];
      final share = (x - from) / (to - from);
      final alpha = (alphaA + (alphaB - alphaA) * share) * k;
      result[j] = Color.lerp(a, b, share)!.withValues(alpha: alpha).toARGB32();
    }
    return result;
  }

  @override
  bool shouldRepaint(WaveRibbonPainter old) =>
      old.motion != motion ||
      old.colors != colors ||
      old.pixelRatio != pixelRatio;
}
