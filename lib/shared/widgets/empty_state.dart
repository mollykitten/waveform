import '../ui/empty_state.dart' as kit;

/// The kit's `EmptyState` for the screens that are not redone yet.
class EmptyState extends kit.EmptyState {
  const EmptyState({
    super.key,
    required super.icon,
    required super.title,
    super.subtitle,
    super.actionLabel,
    super.onAction,
    this.compact = false,
  });

  /// Has no effect: the kit has one size.
  final bool compact;
}
