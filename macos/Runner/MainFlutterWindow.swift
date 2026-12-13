import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  /// Reports keyboard/mouse idle time so the app can tell active computer use
  /// from time away. No window, application, or input content is read.
  private var usageChannel: FlutterMethodChannel?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController

    let usageChannel = FlutterMethodChannel(
      name: "clearview/usage",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    usageChannel.setMethodCallHandler { call, result in
      guard call.method == "systemIdleTime" else {
        result(FlutterMethodNotImplemented)
        return
      }
      // kCGAnyInputEventType (0xFFFFFFFF): keyboard, mouse, or tablet input.
      let anyInput = CGEventType(rawValue: UInt32.max)!
      let seconds = CGEventSource.secondsSinceLastEventType(
        .combinedSessionState, eventType: anyInput)
      if seconds.isFinite && seconds >= 0 {
        result(Double(seconds))
      } else {
        // "Unknown" is reported as null, never as zero idle.
        result(nil)
      }
    }
    self.usageChannel = usageChannel

    // Open on a comfortable desktop canvas instead of the 800×600 nib default.
    let visible = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1320, height: 880)
    let width = min(1320, visible.width - 80)
    let height = min(880, visible.height - 80)
    self.setContentSize(NSSize(width: width, height: height))
    self.minSize = NSSize(width: 960, height: 640)
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
