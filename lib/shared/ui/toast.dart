import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import 'ink.dart';
import 'wave_button.dart';

/// A button inside a toast, for example "Open in Waveform".
typedef ToastAction = ({String label, VoidCallback onTap});

/// A short notice that rises from the bottom and leaves the same way. A click
/// dismisses it; hovering keeps it.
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

  @override
  void initState() {
    super.initState();
    _wait();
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
    _timer = Timer(widget.toast.duration, _leave);
  }

  void _leave() {
    _timer?.cancel();
    if (_leaving) return;
    setState(() => _leaving = true);
    _in.animateTo(0, duration: WaveMotion.fade(context, WaveMotion.page)).then((
      _,
    ) {
      if (mounted) widget.onGone();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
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
          onEnter: (_) => _timer?.cancel(),
          onExit: (_) => _wait(),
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
                    WaveButton(
                      label: action.label,
                      kind: WaveButtonKind.primary,
                      height: 32,
                      onTap: () {
                        action.onTap();
                        _leave();
                      },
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
