import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import 'ink.dart';
import 'wave_button.dart';

/// A button inside a toast, for example "Open in Waveform".
typedef ToastAction = ({String label, VoidCallback onTap});

/// A short notice that rises from the bottom and leaves the same way. A click
/// or Esc dismisses it; hovering or focusing keeps it.
///
/// It lies outside the page, where Tab would never get, so the first Tab after
/// a toast with an [action] goes to its button and the next one back.
void showToast(
  BuildContext context,
  String message, {
  ToastAction? action,
  Duration duration = const Duration(seconds: 4),
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  showToastOn(overlay, message, action: action, duration: duration);
}

/// [showToast] for a caller whose own widget may be gone by now.
void showToastOn(
  OverlayState overlay,
  String message, {
  ToastAction? action,
  Duration duration = const Duration(seconds: 4),
}) {
  if (!overlay.mounted) return;
  _ToastHost.of(overlay).add(_Toast(message, action, duration));
}

class _Toast {
  _Toast(this.message, this.action, this.duration);
  final String message;
  final ToastAction? action;
  final Duration duration;
}

/// One stack of toasts per overlay.
class _ToastHost extends ChangeNotifier {
  _ToastHost._(OverlayState overlay) {
    entry = OverlayEntry(builder: (_) => _ToastStack(this));
    overlay.insert(entry);
  }

  static final _hosts = Expando<_ToastHost>();

  static _ToastHost of(OverlayState overlay) =>
      _hosts[overlay] ??= _ToastHost._(overlay);

  late final OverlayEntry entry;
  final toasts = <_Toast>[];

  void add(_Toast toast) {
    toasts.add(toast);
    notifyListeners();
  }

  void remove(_Toast toast) {
    if (toasts.remove(toast)) notifyListeners();
  }
}

class _ToastStack extends StatelessWidget {
  const _ToastStack(this.host);

  final _ToastHost host;

  @override
  Widget build(BuildContext context) => Positioned(
    left: 16,
    right: 16,
    bottom: 16,
    child: Material(
      type: MaterialType.transparency,
      child: ListenableBuilder(
        listenable: host,
        builder: (context, _) => Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            for (final toast in host.toasts)
              _ToastCard(
                key: ObjectKey(toast),
                toast: toast,
                onGone: () => host.remove(toast),
              ),
          ],
        ),
      ),
    ),
  );
}

class _ToastCard extends StatefulWidget {
  const _ToastCard({super.key, required this.toast, required this.onGone});

  final _Toast toast;
  final VoidCallback onGone;

  @override
  State<_ToastCard> createState() => _ToastCardState();
}

class _ToastCardState extends State<_ToastCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _in = AnimationController(vsync: this);
  Timer? _timer;
  bool _leaving = false;
  bool _hovered = false;

  final _button = FocusNode(
    debugLabel: 'Toast',
    canRequestFocus: false,
    skipTraversal: true,
  );
  FocusNode? _before;
  bool _offered = false;

  /// The key press a toast has used, so that the one beside it does not.
  static KeyEvent? _used;

  KeyEventResult _use(KeyEvent event) {
    _used = event;
    return KeyEventResult.handled;
  }

  @override
  void initState() {
    super.initState();
    if (widget.toast.action != null) {
      FocusManager.instance.addEarlyKeyEventHandler(_key);
    }
    _wait();
  }

  KeyEventResult _key(KeyEvent event) {
    if (event is! KeyDownEvent || _leaving || identical(event, _used)) {
      return KeyEventResult.ignored;
    }
    final inside = _button.hasFocus;
    if (event.logicalKey == LogicalKeyboardKey.escape && inside) {
      _leave();
      return _use(event);
    }
    if (event.logicalKey != LogicalKeyboardKey.tab) {
      return KeyEventResult.ignored;
    }
    if (inside) {
      _restoreFocus();
      return _use(event);
    }
    final target = _button.descendants
        .where((node) => node.canRequestFocus)
        .firstOrNull;
    if (_offered ||
        target == null ||
        HardwareKeyboard.instance.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    _offered = true;
    _before = FocusManager.instance.primaryFocus;
    target.requestFocus();
    return _use(event);
  }

  void _restoreFocus() {
    final before = _before;
    // A node that left the tree keeps its context but has no parent.
    if (before != null && before.parent != null && before.canRequestFocus) {
      before.requestFocus();
    } else {
      _button.unfocus();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_in.isDismissed) {
      _in.animateTo(1, duration: WaveMotion.fade(context, WaveMotion.panel));
    }
  }

  void _wait() {
    _timer?.cancel();
    if (_hovered || _button.hasFocus) return;
    _timer = Timer(widget.toast.duration, _leave);
  }

  void _leave() {
    _timer?.cancel();
    if (_leaving) return;
    if (_button.hasFocus) _restoreFocus();
    setState(() => _leaving = true);
    _in.animateTo(0, duration: WaveMotion.fade(context, WaveMotion.page)).then((
      _,
    ) {
      if (mounted) widget.onGone();
    });
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_key);
    _timer?.cancel();
    _button.dispose();
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final action = widget.toast.action;
    final still = WaveMotion.reduced(context);
    return AnimatedBuilder(
      animation: _in,
      builder: (context, child) {
        final t = WaveMotion.drawer.transform(_in.value);
        return Opacity(
          opacity: t,
          child: IgnorePointer(
            ignoring: _leaving,
            child: FractionalTranslation(
              translation: Offset(0, still ? 0 : 1 - t),
              child: child,
            ),
          ),
        );
      },
      child: Semantics(
        liveRegion: true,
        container: true,
        onDismiss: _leave,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) {
            _hovered = true;
            _wait();
          },
          onExit: (_) {
            _hovered = false;
            _wait();
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _leave,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 440, minHeight: 44),
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
              decoration: BoxDecoration(
                color: colors.surface2,
                borderRadius: BorderRadius.circular(WaveShape.radiusPanel),
                boxShadow: kFloatingShadow,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 12,
                children: [
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        widget.toast.message,
                        style: context.type.body,
                      ),
                    ),
                  ),
                  if (action != null)
                    Focus(
                      focusNode: _button,
                      onFocusChange: (_) => _wait(),
                      child: WaveButton(
                        label: action.label,
                        kind: WaveButtonKind.primary,
                        height: 32,
                        onTap: () {
                          action.onTap();
                          _leave();
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
