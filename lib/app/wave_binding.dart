import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// What the engine makes of one wheel notch at Windows' default of three
/// lines, in physical pixels.
const _windowsNotch = 100.0;

/// The same notch on Linux, in logical pixels; the number is Chromium's.
const _notch = 53.0;

/// The app's binding: a mouse wheel on Windows scrolls as far as on Linux.
///
/// The engine moves a page there by 100 physical pixels per notch, whatever the
/// scale of the display: at 100% almost twice as far as on Linux, at 200% about
/// the same. The lines set in Windows still count.
class WaveBinding extends WidgetsFlutterBinding {
  /// Call once, first thing in `main`. A test that runs `main` keeps its own
  /// binding; the type is known in debug builds only, which is where tests run.
  static void ensureInitialized() {
    if (BindingBase.debugBindingType() == null) WaveBinding();
  }

  @override
  void handlePointerEvent(PointerEvent event) {
    if (defaultTargetPlatform == TargetPlatform.windows &&
        event is PointerScrollEvent) {
      final view = platformDispatcher.view(id: event.viewId);
      event = calmWheel(event, view?.devicePixelRatio ?? 1);
    }
    super.handlePointerEvent(event);
  }
}

/// [event] of a Windows mouse wheel with the step of [_notch]. A touchpad
/// follows the fingers and stays as it is.
PointerScrollEvent calmWheel(PointerScrollEvent event, double pixelRatio) {
  if (event.kind != PointerDeviceKind.mouse) return event;
  return PointerScrollEvent(
    viewId: event.viewId,
    timeStamp: event.timeStamp,
    kind: event.kind,
    device: event.device,
    position: event.position,
    scrollDelta: event.scrollDelta * (pixelRatio * _notch / _windowsNotch),
    embedderId: event.embedderId,
    onRespond: event.respond,
  );
}
