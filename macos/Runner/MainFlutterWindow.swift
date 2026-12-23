import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  // The app's own header is 52 high (`ShellLayout.barHeight`). AppKit centres
  // the window buttons in a much lower title bar, so they sat above the logo.
  private static let headerHeight: CGFloat = 52
  private static let buttonsInset: CGFloat = 20
  private var isPlacingButtons = false

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    // Waveform — десктопный клиент: задаём комфортный размер и минимум,
    // чтобы лента и сайдбар не сжимались в overflow.
    self.setContentSize(NSSize(width: 1180, height: 760))
    self.minSize = NSSize(width: 920, height: 600)

    // Убираем нативную серую шапку: тёмный UI идёт до самого верха окна.
    // «Светофор» (close/min/zoom) остаётся; заголовок и фон титлбара скрыты.
    self.titlebarAppearsTransparent = true
    self.titleVisibility = .hidden
    self.styleMask.insert(.fullSizeContentView)
    self.isMovableByWindowBackground = true

    RegisterGeneratedPlugins(registry: flutterViewController)
    registerAppLifecycle(flutterViewController)

    super.awakeFromNib()
    keepWindowButtonsInHeader()
  }

  /// AppKit puts the buttons back on a resize, a new title or a theme change,
  /// so they are placed again every time it moves them.
  private func keepWindowButtonsInHeader() {
    guard let close = standardWindowButton(.closeButton),
      let container = close.superview?.superview
    else { return }
    let center = NotificationCenter.default
    for view in [close, container] {
      view.postsFrameChangedNotifications = true
      center.addObserver(
        self, selector: #selector(placeWindowButtons),
        name: NSView.frameDidChangeNotification, object: view)
    }
    for name in [
      NSWindow.didResizeNotification, NSWindow.didExitFullScreenNotification,
    ] {
      center.addObserver(
        self, selector: #selector(placeWindowButtons), name: name, object: self)
    }
    placeWindowButtons()
  }

  /// A new title, which every track brings, lays the title bar out again.
  override var title: String {
    didSet { placeWindowButtons() }
  }

  /// Runs after every event, for whatever else moves them.
  override func update() {
    super.update()
    placeWindowButtons()
  }

  @objc private func placeWindowButtons() {
    // In full screen the system shows them in a bar of its own.
    guard !isPlacingButtons, !styleMask.contains(.fullScreen) else { return }
    isPlacingButtons = true
    defer { isPlacingButtons = false }
    // AppKit may answer a move with a layout of its own, which undoes it. The
    // next pass finds the bar at its height already and stays.
    for _ in 0..<3 {
      if moveWindowButtons() { break }
    }
  }

  /// Returns whether everything was in place already.
  private func moveWindowButtons() -> Bool {
    guard let close = standardWindowButton(.closeButton),
      let minimize = standardWindowButton(.miniaturizeButton),
      let zoom = standardWindowButton(.zoomButton),
      let container = close.superview?.superview
    else { return true }
    var placed = true

    let height = Self.headerHeight
    var bar = container.frame
    bar.size.height = height
    bar.origin.y = frame.height - height
    if container.frame != bar {
      container.frame = bar
      placed = false
    }

    let step = minimize.frame.minX - close.frame.minX
    for (index, button) in [close, minimize, zoom].enumerated() {
      let origin = NSPoint(
        x: Self.buttonsInset + CGFloat(index) * step,
        y: (height - button.frame.height) / 2)
      if button.frame.origin != origin {
        button.setFrameOrigin(origin)
        placed = false
      }
    }
    return placed
  }

  private func registerAppLifecycle(_ controller: FlutterViewController) {
    let channel = FlutterMethodChannel(
      name: "waveform/app_lifecycle",
      binaryMessenger: controller.engine.binaryMessenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "keepRunningWithoutWindows",
        let keep = call.arguments as? Bool
      else {
        result(FlutterMethodNotImplemented)
        return
      }
      (NSApp.delegate as? AppDelegate)?.keepRunningWithoutWindows = keep
      result(nil)
    }
  }
}
