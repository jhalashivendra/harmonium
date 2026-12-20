import AppKit

/// Local, muted integration check. Run as a regular macOS user with a GUI session.
@main
struct WindowChecks {
    static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        let player = Player()
        let window = InstrumentWindow(player: player, size: CGSize(width: 1100, height: 732))
        for size in [CGSize(width: 1028, height: 436), CGSize(width: 838, height: 319)] {
            let keyboard = KeyboardLayout(size: size)
            for key in KeyMap.names.indices {
                let rect = keyboard.rect(key)
                let testPoint = CGPoint(x: rect.midX, y: rect.maxY - 20)
                precondition(keyboard.index(at: testPoint) == key)
            }
            precondition(keyboard.index(at: .zero) == nil)
        }
        window.setFrameOrigin(CGPoint(x: -9000, y: -9000))
        window.orderFrontRegardless()
        player.activate()
        defer {
            player.deactivate()
            window.orderOut(nil)
        }

        func wait(_ seconds: Double) {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds))
        }
        func snapshot(_ file: String) throws {
            wait(0.15)
            let view = window.contentView!
            view.layoutSubtreeIfNeeded()
            view.displayIfNeeded()
            guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
                throw NSError(domain: "SnapshotError", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid view bounds for \(file) \(view.bounds)"])
            }
            view.cacheDisplay(in: view.bounds, to: rep)
            let data = rep.representation(using: .png, properties: [:])!
            try data.write(to: URL(fileURLWithPath: ".build/" + file + ".png"))
        }
        func send(_ code: UInt16, down: Bool, flags: NSEvent.ModifierFlags = []) {
            let text = KeyMap.index(code).map { KeyMap.names[$0].lowercased() } ?? " "
            let event = NSEvent.keyEvent(with: down ? .keyDown : .keyUp, location: .zero,
                                         modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime,
                                         windowNumber: window.windowNumber, context: nil, characters: text,
                                         charactersIgnoringModifiers: text, isARepeat: false, keyCode: code)!
            window.sendEvent(event)
        }

        wait(0.8)
        print("Sensor:", player.sensorStatus, player.degrees as Any, "Audio:", player.audioError ?? "ready")
        try snapshot("rest")
        precondition(player.audioError == nil)
        precondition(player.degrees != nil || player.fallback)
        player.volume = 0
        send(49, down: true)
        for code: UInt16 in [12, 14, 17] { send(code, down: true) }
        wait(0.4)
        precondition(player.pressed == [12, 16, 19] && player.space && player.air > 95)
        try snapshot("chord")
        send(12, down: false, flags: .command)
        precondition(player.pressed == [16, 19])
        send(53, down: true)
        precondition(player.pressed.isEmpty && !player.space && player.air == 0)
        player.automatic = true
        player.western = true
        player.tuning.tonic = 2
        send(124, down: true)
        wait(0.5)
        precondition(player.tuning.octave == 1 && player.air == 100)
        print("Minimum window size", window.minSize)
        precondition(window.minSize.width >= 910 && window.minSize.height >= 585)
        window.setContentSize(CGSize(width: 910, height: 615))
        try snapshot("small")
        player.showGuide = true
        try snapshot("guide")
        send(53, down: true)
        precondition(!player.showGuide)
        player.pointer(7, continuing: false)
        player.pointer(9, continuing: true)
        precondition(player.pressed == [9])
        send(53, down: true)
        player.pointer(12, continuing: true)
        precondition(player.pressed.isEmpty)
        send(6, down: true)
        precondition(player.pressed == [0])
        player.deactivate()
        precondition(player.pressed.isEmpty && player.air == 0)
        print("Window, shortcut, bellows, tuning and deactivation checks passed.")
    }
}
