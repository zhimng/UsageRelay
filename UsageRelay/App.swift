import AppKit
import SwiftUI

@main enum Main {
  @MainActor static func main() {
    if let arg = CommandLine.arguments.dropFirst().first,
      ["--seed", "--replace", "--restore", "--again", "--verify"].contains(arg)
    {
      Task.detached {
        do {
          try await Verify.run(arg)
          exit(0)
        } catch {
          print("Test failed", error)
          exit(1)
        }
      }
      dispatchMain()
    }
    let app = NSApplication.shared
    Panel.dress()
    let delegate = Delegate()
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
  }
}

// Keeps syncing without a window. The Dock icon shows only while the window is open.
@MainActor final class Delegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
  private let store = Store()
  private let login = Login()
  private var window: NSWindow?
  private var activity: NSObjectProtocol?

  func applicationDidFinishLaunching(_ notification: Notification) {
    NSApp.mainMenu = menu()
    // Keeps the check on time in the background. The Mac can still sleep.
    activity = ProcessInfo.processInfo.beginActivity(
      options: .userInitiatedAllowingIdleSystemSleep, reason: "Syncing the CodexBar snapshot")
    store.start()
    let event = NSAppleEventManager.shared().currentAppleEvent
    let atLogin =
      event?.eventID == kAEOpenApplication
      && event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue
        == keyAELaunchedAsLogInItem
    if !atLogin || !store.saved { show() }
  }
  func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
    show()
    return false
  }
  func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { false }
  func windowWillClose(_ notification: Notification) { NSApp.setActivationPolicy(.accessory) }

  private func show() {
    login.reload()
    let window = window ?? make()
    self.window = window
    NSApp.setActivationPolicy(.regular)
    window.makeKeyAndOrderFront(nil)
    NSApp.activate()
  }
  private func make() -> NSWindow {
    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 380, height: 700),
      styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
      backing: .buffered, defer: false)
    window.title = "UsageRelay"
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.backgroundColor = NSColor(Color.ground)
    let host = NSHostingView(rootView: Panel(store: store, login: login))
    // The window sets the size, not the scrolling content.
    host.sizingOptions = []
    window.contentView = host
    window.contentMinSize = NSSize(width: 340, height: 420)
    window.contentMaxSize = NSSize(width: 520, height: 1000)
    window.isReleasedWhenClosed = false
    window.delegate = self
    window.center()
    window.setFrameAutosaveName("panel")
    return window
  }
  private func menu() -> NSMenu {
    let bar = NSMenu()
    func add(_ title: String, _ items: [NSMenuItem]) {
      let item = NSMenuItem()
      item.submenu = NSMenu(title: title)
      items.forEach { item.submenu?.addItem($0) }
      bar.addItem(item)
    }
    add(
      "UsageRelay",
      [
        NSMenuItem(title: String(localized: "隐藏 UsageRelay"), action: #selector(NSApplication.hide), keyEquivalent: "h"),
        .separator(),
        NSMenuItem(
          title: String(localized: "退出并停止同步"), action: #selector(NSApplication.terminate), keyEquivalent: "q"),
      ])
    add(
      String(localized: "窗口"),
      [NSMenuItem(title: String(localized: "关闭"), action: #selector(NSWindow.performClose), keyEquivalent: "w")])
    return bar
  }
}
