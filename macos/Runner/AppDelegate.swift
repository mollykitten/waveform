import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  /// Set from Dart while a user is signed in: the app then stays in the menu
  /// bar after its window is closed. Closing the background sync webview must
  /// not quit it either, which AppKit would otherwise do when that webview is
  /// the only window on screen (main window closed, or app hidden with Cmd+H).
  var keepRunningWithoutWindows = false

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return !keepRunningWithoutWindows
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
