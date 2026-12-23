import 'package:flutter/material.dart';

/// Every duration and curve of the interface.
abstract final class WaveMotion {
  static const press = Duration(milliseconds: 120);
  static const hover = Duration(milliseconds: 120);
  static const swap = Duration(milliseconds: 140);
  static const popover = Duration(milliseconds: 160);
  static const page = Duration(milliseconds: 200);
  static const panel = Duration(milliseconds: 260);
  static const cover = Duration(milliseconds: 280);
  static const color = Duration(milliseconds: 400);
  static const theme = Duration(milliseconds: 300);

  /// Entering and leaving.
  static const easeOut = Cubic(0.23, 1, 0.32, 1);

  /// Moving from one place on screen to another.
  static const easeInOut = Cubic(0.77, 0, 0.175, 1);

  /// Side panels.
  static const drawer = Cubic(0.32, 0.72, 0, 1);

  /// Whether movement, scaling and ambient motion must be left out.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// [full] for movement; zero when motion is reduced.
  static Duration move(BuildContext context, Duration full) =>
      reduced(context) ? Duration.zero : full;

  /// [full] for opacity and colour; at most 120 ms when motion is reduced.
  static Duration fade(BuildContext context, Duration full) =>
      reduced(context) && full > hover ? hover : full;
}
