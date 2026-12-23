/// Sizes of the window frame. The breakpoints are window sizes, not the size
/// of the page area.
abstract final class ShellLayout {
  static const double sidebarWidth = 256;

  /// Height of the top bar and of the zone above the sidebar navigation.
  static const double barHeight = 52;
  static const double railWidth = 300;
  static const double queueOverlayWidth = 320;

  /// Narrower windows have no right column; the queue opens over the page.
  static const double railBreakpoint = 1180;

  /// Shorter windows drop the playlist list from the sidebar.
  static const double playlistsBreakpoint = 760;

  static bool hasRailRoom(double windowWidth) => windowWidth >= railBreakpoint;
}
