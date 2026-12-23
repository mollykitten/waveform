import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'appearance_prefs.dart';

/// Adds the in-app "Reduce motion" choice to [MediaQueryData.disableAnimations].
/// It can never switch the system setting off.
///
/// Place it once, above the navigator and below the app's `MediaQuery`.
class ReducedMotionScope extends ConsumerWidget {
  const ReducedMotionScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final media = MediaQuery.of(context);
    final reduce = ref.watch(reduceMotionProvider);
    // Always a MediaQuery, so that toggling does not remount the subtree.
    return MediaQuery(
      data: media.copyWith(
        disableAnimations: media.disableAnimations || reduce,
      ),
      child: child,
    );
  }
}
