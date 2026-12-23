import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_motion.dart';
import '../ui/ui.dart';

/// Shows an `AsyncValue`: a [skeleton] that dissolves into the content, or a
/// failure with another try. The exception itself is in the logs.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.value,
    required this.data,
    this.skeleton,
    this.onRetry,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;

  /// Built from `WaveSkeleton`; a spinner without it.
  final WidgetBuilder? skeleton;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final (id, child) = value.when(
      data: (value) => ('data', data(value)),
      loading: () => (
        'loading',
        skeleton?.call(context) ??
            Center(child: WaveSpinner(size: 24, color: context.colors.textMid)),
      ),
      error: (_, _) => (
        'error',
        EmptyState(
          icon: WaveIcons.offline,
          title: "Couldn't load this",
          actionLabel: onRetry == null ? null : 'Try again',
          onAction: onRetry,
        ),
      ),
    );
    return WaveSwap(
      id: id,
      duration: WaveMotion.popover,
      fit: StackFit.passthrough,
      child: child,
    );
  }
}
