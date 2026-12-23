import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wave_icons.dart';
import '../../../app/theme/wave_motion.dart';
import '../../../shared/ui/ui.dart';

/// A part of a page with its own loading, failure and content. The skeleton
/// dissolves into what it stood for.
class LoadedSection<T> extends StatelessWidget {
  const LoadedSection({
    super.key,
    required this.value,
    required this.skeleton,
    required this.failed,
    required this.onRetry,
    required this.data,
  });

  final AsyncValue<T> value;
  final Widget skeleton;

  /// What could not be loaded, in a sentence.
  final String failed;
  final VoidCallback onRetry;
  final Widget Function(T data) data;

  @override
  Widget build(BuildContext context) {
    final (id, child) = value.when(
      // Content stays while it is refreshed; a failure gives way to the
      // skeleton, so that Try again is seen to do something.
      skipLoadingOnRefresh: value.hasValue,
      skipError: true,
      loading: () => ('loading', skeleton),
      error: (_, _) => (
        'failed',
        EmptyState(
          icon: WaveIcons.warning,
          title: failed,
          actionLabel: 'Try again',
          onAction: onRetry,
        ),
      ),
      data: (value) => ('content', data(value)),
    );
    return WaveSwap(id: id, duration: WaveMotion.popover, child: child);
  }
}
