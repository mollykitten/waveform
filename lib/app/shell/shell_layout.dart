/// Sizes of the window frame. The breakpoints are window sizes, not the size
/// of the page area.
abstract final class ShellLayout {
  static const double sidebarWidth = 256;

  /// Height of the top bar and of the zone above the sidebar navigation.
  static const double barHeight = 52;

  /// 300 of content between margins of 20.
  static const double railWidth = 340;

  /// Column edge to the hover wash of a row; the row's own 8 make it 20.
  static const double railInset = 12;
  static const double rowInset = 8;
  static const double queueOverlayWidth = 320;

  /// Narrower windows have no right column; the queue opens over the page.
  static const double railBreakpoint = 1180;

  /// Shorter windows drop the playlist list from the sidebar.
  static const double playlistsBreakpoint = 760;

  static bool hasRailRoom(double windowWidth) => windowWidth >= railBreakpoint;
}
