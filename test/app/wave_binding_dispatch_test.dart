import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/wave_binding.dart';

/// On its own: it runs on the app's binding, not on the one for tests.
void main() {
  WaveBinding.ensureInitialized();

  double scrolledOn(TargetPlatform platform) {
    final binding = GestureBinding.instance;
    final view = binding.platformDispatcher.views.first;
    var scrolled = 0.0;
    void route(PointerEvent event) {
      if (event is PointerScrollEvent) scrolled = event.scrollDelta.dy;
    }

    debugDefaultTargetPlatformOverride = platform;
    binding.pointerRouter.addGlobalRoute(route);
    binding.handlePointerEvent(
      PointerScrollEvent(
        viewId: view.viewId,
        scrollDelta: Offset(0, 100 / view.devicePixelRatio),
      ),
    );
    binding.pointerRouter.removeGlobalRoute(route);
    debugDefaultTargetPlatformOverride = null;
    return scrolled * view.devicePixelRatio;
  }

  test('only windows wheels are calmed', () {
    final ratio =
        GestureBinding.instance.platformDispatcher.views.first.devicePixelRatio;
    expect(scrolledOn(TargetPlatform.windows), closeTo(53 * ratio, 0.01));
    expect(scrolledOn(TargetPlatform.linux), closeTo(100, 0.01));
    expect(scrolledOn(TargetPlatform.macOS), closeTo(100, 0.01));
  });
}
