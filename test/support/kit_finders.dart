import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/shared/ui/ui.dart';

/// The icon button of this name.
Finder iconButton(String label) => find.byWidgetPredicate(
  (widget) => widget is WaveIconButton && widget.label == label,
  description: 'icon button "$label"',
);
