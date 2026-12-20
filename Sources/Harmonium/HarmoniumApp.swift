import SwiftUI

final class InstrumentWindow: NSWindow {
    let player: Player

    init(player: Player, size: CGSize) {
        self.player = player
        super.init(contentRect: CGRect(origin: .zero, size: size),
                   styleMask: [.titled, .closable, .resizable, .miniaturizable, .fullSizeContentView],
                   backing: .buffered, defer: false)
        title = "Harmonium"
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        titlebarSeparatorStyle = .none
        backgroundColor = NSColor(hex: 0x19191a)
        appearance = NSAppearance(named: .darkAqua)
        isReleasedWhenClosed = false
        let root = NSHostingView(rootView: Console(player: player).frame(minWidth: 910, minHeight: 585))
        root.sizingOptions = [.minSize]
        contentView = root
        minSize = CGSize(width: 910, height: 615)
        center()
    }

    override func sendEvent(_ event: NSEvent) {
        // AppKit may consume key-up during a shortcut or menu tracking.
        if event.type == .flagsChanged && event.modifierFlags.contains(.command) {
            player.releaseKeys()
        }
        if event.type == .keyUp || event.type == .keyDown {
            let down = event.type == .keyDown
            let shortcut = !event.modifierFlags.intersection([.command, .control, .option]).isEmpty
            // Accept key-up even if a modifier was pressed after the note started.
            if (!down || !shortcut) && player.key(event.keyCode, down: down, repeating: event.isARepeat) {
                return
            }
        }
        super.sendEvent(event)
    }
}

#if !CHECK_UI
@main
final class HarmoniumApp: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var window: InstrumentWindow!
    private let player = Player()

    static func main() {
        let app = NSApplication.shared
        let delegate = HarmoniumApp()
        app.setActivationPolicy(.regular)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        installMenus()
        NotificationCenter.default.addObserver(self, selector: #selector(menuOpened),
                                               name: NSMenu.didBeginTrackingNotification, object: nil)
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(sleeping), name: NSWorkspace.willSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(woke), name: NSWorkspace.didWakeNotification, object: nil)
        let available = NSScreen.main?.visibleFrame.size ?? CGSize(width: 1200, height: 800)
        let size = CGSize(width: max(910, min(1100, available.width-44)),
                          height: max(615, min(732, available.height-36)))
        window = InstrumentWindow(player: player, size: size)
        window.delegate = self
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowDidBecomeKey(_ notification: Notification) { player.activate() }
    func windowDidResignKey(_ notification: Notification) { player.deactivate() }
    @objc private func menuOpened(_ notification: Notification) { player.releaseKeys() }
    @objc private func sleeping(_ notification: Notification) { player.deactivate() }
    @objc private func woke(_ notification: Notification) {
        if window.isKeyWindow { player.activate() }
    }
    func applicationWillTerminate(_ notification: Notification) { player.deactivate() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    private func installMenus() {
        let bar = NSMenu()
        func add(_ title: String) -> NSMenu {
            let item = NSMenuItem()
            let menu = NSMenu(title: title)
            item.submenu = menu
            bar.addItem(item)
            return menu
        }
        let app = add("Harmonium")
        app.addItem(withTitle: "About Harmonium", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        app.addItem(.separator())
        app.addItem(withTitle: "Hide Harmonium", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        app.addItem(withTitle: "Quit Harmonium", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let window = add("Window")
        window.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        window.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        let help = add("Help")
        help.addItem(withTitle: "How to Play", action: #selector(guide), keyEquivalent: "?").target = self
        NSApp.windowsMenu = window
        NSApp.mainMenu = bar
    }

    @objc private func guide() {
        player.silence()
        player.showGuide = true
    }
}
#endif
