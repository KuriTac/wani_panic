import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    // ゲーム画面 (1200x760) がちょうど収まる大きさで開く
    self.setContentSize(NSSize(width: 1200, height: 760))
    self.contentMinSize = NSSize(width: 800, height: 506)
    self.title = "ワニワニパニック"
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
