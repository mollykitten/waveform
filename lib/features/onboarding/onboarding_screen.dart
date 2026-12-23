import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:window_manager/window_manager.dart';

import '../../app/shell/shell_layout.dart';
import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_motion.dart';
import '../../shared/ui/ui.dart';
import '../../shared/widgets/wave_logo.dart';
import '../auth/login_dialog.dart';
import 'onboarding_backdrop.dart';
import 'onboarding_gate.dart';
import 'steps/account_step.dart';
import 'steps/ready_step.dart';
import 'steps/shortcuts_step.dart';
import 'steps/wave_step.dart';
import 'steps/welcome_step.dart';

const _steps = 5;
const _waveStep = 2;
const _last = _steps - 1;

/// First-run tour at `/welcome`, outside the shell. Return/→ next, ← back,
/// Esc skips; finishing or skipping stores the "seen" flag.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.initialStep = 0});
  final int initialStep;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const _shift = 24.0;

  final _focus = FocusNode(debugLabel: 'onboarding', skipTraversal: true);
  late int _step = widget.initialStep.clamp(0, _last);
  bool _forward = true;
  bool _leaving = false;

  /// A step called from the keyboard is there at once.
  bool _instant = false;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _go(int index) {
    final next = index.clamp(0, _last);
    if (next == _step) return;
    setState(() {
      _forward = next > _step;
      _instant = WaveInput.keyboard;
      _step = next;
    });
    // The pressed button may leave with its step; keys must keep working.
    _focus.requestFocus();
  }

  void _next() => _step >= _last ? _leave() : _go(_step + 1);

  void _back() => _go(_step - 1);

  void _leave() {
    if (_leaving) return;
    _leaving = true;
    ref.read(onboardingGateProvider).complete();
    context.go('/');
  }

  Future<void> _signIn() async {
    await showLoginDialog(context);
    if (mounted) _next();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter:
        _next();
      case LogicalKeyboardKey.arrowRight:
        // The themes stand in a row on the last step: → must not end the tour.
        _go(_step + 1);
      case LogicalKeyboardKey.arrowLeft:
        _back();
      case LogicalKeyboardKey.escape:
        _leave();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  Widget _stepView(int step) => switch (step) {
    0 => WelcomeStep(onNext: _next),
    1 => AccountStep(onSignIn: _signIn, onSkip: _next),
    _waveStep => const WaveStep(),
    3 => const ShortcutsStep(),
    _ => ReadyStep(onFinish: _leave),
  };

  /// The new step comes in from the side it lies on; the old one only fades.
  /// Which one this is comes from the animation: the switcher does not call
  /// this again for a step on its way out.
  Widget _transition(Widget child, Animation<double> animation) {
    final still = WaveMotion.reduced(context);
    final from = _forward ? _shift : -_shift;
    return FadeTransition(
      opacity: animation,
      child: AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (context, child) {
          final leaving = animation.status == AnimationStatus.reverse;
          final left = 1 - WaveMotion.easeOut.transform(animation.value);
          return Transform.translate(
            offset: Offset(still || leaving ? 0 : from * left, 0),
            child: IgnorePointer(ignoring: leaving, child: child),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final duration = _instant
        ? Duration.zero
        : WaveMotion.fade(context, WaveMotion.cover);
    // Taken above the cover sample, which has an accent of its own.
    final orange = context.colors.accent;
    return CoverSample(
      on: _step == _waveStep,
      duration: duration,
      child: Builder(
        builder: (context) => Scaffold(
          backgroundColor: context.colors.bg,
          body: Focus(
            focusNode: _focus,
            autofocus: true,
            onKeyEvent: _onKey,
            child: Stack(
              children: [
                Positioned.fill(
                  child: OnboardingWave(
                    visible: _step == 0 || _step == _waveStep,
                    showPlay: _step == _waveStep,
                    duration: duration,
                  ),
                ),
                Column(
                  children: [
                    _Header(
                      orange: orange,
                      onSkip: _step < _last ? _leave : null,
                    ),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: duration,
                        reverseDuration: _instant
                            ? Duration.zero
                            : WaveMotion.hover,
                        transitionBuilder: _transition,
                        layoutBuilder: (current, previous) => Stack(
                          fit: StackFit.expand,
                          children: [...previous, ?current],
                        ),
                        child: KeyedSubtree(
                          key: ValueKey(_step),
                          child: _stepView(_step),
                        ),
                      ),
                    ),
                    _Footer(
                      step: _step,
                      orange: orange,
                      onBack: _back,
                      onNext: _next,
                      onGo: _go,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.orange, required this.onSkip});

  final Color orange;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: ShellLayout.barHeight,
    child: DragToMoveArea(
      child: Padding(
        // macOS keeps its window buttons in the left corner.
        padding: EdgeInsets.only(
          left: Platform.isMacOS ? ShellLayout.macButtonsWidth : 24,
          right: 8,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            ExcludeSemantics(child: WaveLogo(color: orange)),
            if (onSkip != null)
              WaveButton(
                label: 'Skip',
                kind: WaveButtonKind.quiet,
                onTap: onSkip,
              ),
          ],
        ),
      ),
    ),
  );
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.step,
    required this.orange,
    required this.onBack,
    required this.onNext,
    required this.onGo,
  });

  final int step;
  final Color orange;
  final VoidCallback onBack;
  final VoidCallback onNext;
  final ValueChanged<int> onGo;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 84,
    child: Padding(
      padding: const EdgeInsets.only(left: 24, right: 40),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: step == 0
                  ? null
                  : WaveButton(
                      label: 'Back',
                      kind: WaveButtonKind.quiet,
                      onTap: onBack,
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 16),
            child: _Progress(step: step, orange: orange, onGo: onGo),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: step == _waveStep || step == 3
                  ? WaveButton(
                      label: 'Continue',
                      kind: WaveButtonKind.primary,
                      onTap: onNext,
                    )
                  : null,
            ),
          ),
        ],
      ),
    ),
  );
}

/// The bars of the logo, lit up to the current step. Each opens its step;
/// the arrows do the same, so the bars are not tab stops.
class _Progress extends StatelessWidget {
  const _Progress({
    required this.step,
    required this.orange,
    required this.onGo,
  });

  final int step;
  final Color orange;
  final ValueChanged<int> onGo;

  static const _heights = [12.0, 20.0, 26.0, 20.0, 12.0];

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (i, height) in _heights.indexed)
        WavePressable(
          onTap: () => onGo(i),
          label: 'Step ${i + 1} of $_steps',
          selected: i == step,
          skipTraversal: true,
          builder: (context, states) => SizedBox.square(
            dimension: 28,
            child: Center(
              child: AnimatedContainer(
                duration: WaveMotion.fade(context, WaveMotion.hover),
                width: 4,
                height: height,
                decoration: BoxDecoration(
                  color: i <= step
                      ? orange
                      : states.hovered
                      ? context.colors.wave
                      : context.colors.waveLow,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
