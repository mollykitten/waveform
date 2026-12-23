import 'package:flutter/widgets.dart';

/// Remembers what had the focus before a layer over the page took it, and gives
/// it back afterwards.
class FocusReturn {
  FocusNode? _before;

  /// Call before the layer takes the focus. A layer over another one keeps the
  /// first answer.
  void save() => _before ??= FocusManager.instance.primaryFocus;

  /// Focuses what [save] saw, or [fallback] when that is gone by now.
  void restore({FocusNode? fallback}) {
    final before = _before;
    _before = null;
    final there =
        before != null &&
        before.canRequestFocus &&
        (before.context?.mounted ?? false);
    (there ? before : fallback)?.requestFocus();
  }

  void forget() => _before = null;
}
