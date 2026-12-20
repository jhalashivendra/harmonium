import SwiftUI

struct KeyboardLayout {
    let size: CGSize
    var deck: CGFloat { min(82, size.height*0.19) }
    var top: CGFloat { deck + min(84, size.height*0.2) }
    var keys: CGRect { CGRect(x: 32, y: top, width: size.width-64, height: size.height-top-24) }
    var gauge: CGRect { CGRect(x: size.width/2-182, y: (deck+top)/2-27, width: 364, height: 46) }
    var step: CGFloat { keys.width/CGFloat(KeyMap.whites.count) }

    func rect(_ index: Int) -> CGRect {
        if let slot = KeyMap.whites.firstIndex(of: index) {
            return CGRect(x: keys.minX + CGFloat(slot)*step, y: top, width: step, height: keys.height)
        }
        let slot = KeyMap.whites.firstIndex(of: index+1)!
        // Slight offsets leave equal space for fingers between adjacent black keys.
        let correction: CGFloat
        switch index % 12 {
        case 1, 6: correction = -0.075
        case 3, 10: correction = 0.075
        default: correction = 0
        }
        let x = keys.minX + (CGFloat(slot) + correction)*step
        return CGRect(x: x-0.30*step, y: top, width: step*0.60, height: keys.height*0.59)
    }

    func index(at point: CGPoint) -> Int? {
        guard keys.contains(point) else { return nil }
        if let index = KeyMap.blacks.first(where: { rect($0).contains(point) }) { return index }
        return KeyMap.whites[min(14, Int((point.x-keys.minX)/step))]
    }
}

struct InstrumentView: NSViewRepresentable {
    @ObservedObject var player: Player

    func makeNSView(context: Context) -> KeyboardView {
        let view = KeyboardView()
        view.onKey = { [weak player] in player?.pointer($0, continuing: $1) }
        return view
    }

    func updateNSView(_ view: KeyboardView, context: Context) {
        let mode = player.space ? "SPACE" : player.autoAir ? "AUTO" : player.degrees == nil ? "FINDING" : "HINGE"
        view.setDisplay(keys: player.pressed, tuning: player.tuning, western: player.western, mode: mode,
                        angle: mode == "HINGE" ? player.degrees : nil, air: player.air, ready: !player.fallback)
    }
}

final class KeyboardView: NSView {
    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    private var keyboard: KeyboardLayout { KeyboardLayout(size: bounds.size) }
    private var down = Set<Int>()
    private var tuning = Tuning()
    private var western = false
    private var mode = ""
    private var angle: Int?
    private var air = 0
    private var ready = false
    var onKey: ((Int?, Bool) -> Void)?

    func setDisplay(keys: Set<Int>, tuning: Tuning, western: Bool, mode: String,
                    angle: Int?, air: Int, ready: Bool) {
        let layout = keyboard
        if self.western != western || self.tuning != tuning || down != keys {
            setNeedsDisplay(layout.keys)
        }
        if self.air != air {
            setNeedsDisplay(CGRect(x: 0, y: 0, width: bounds.width, height: layout.deck))
        }
        if self.mode != mode || self.angle != angle || self.air != air || self.ready != ready {
            setNeedsDisplay(layout.gauge.insetBy(dx: -1, dy: -1))
        }
        self.down = keys
        self.western = western
        self.tuning = tuning
        self.mode = mode
        self.angle = angle
        self.air = air
        self.ready = ready
    }

    override func resetCursorRects() {
        addCursorRect(keyboard.keys, cursor: .pointingHand)
    }

    override func mouseDown(with event: NSEvent) {
        let key = keyboard.index(at: convert(event.locationInWindow, from: nil))
        onKey?(key, false)
    }

    override func mouseDragged(with event: NSEvent) {
        onKey?(keyboard.index(at: convert(event.locationInWindow, from: nil)), true)
    }

    override func mouseUp(with event: NSEvent) {
        onKey?(nil, false)
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard bounds.width > 400, bounds.height > 200, let ctx = NSGraphicsContext.current?.cgContext else { return }
        let p = Paint(ctx: ctx)
        let k = keyboard
        if dirtyRect.minY < k.deck {
            p.folds(width: bounds.width, deck: k.deck, pressure: air)
        }
        if dirtyRect.maxY > k.deck && !k.keys.contains(dirtyRect) {
            p.cabinet(size: bounds.size, deck: k.deck, keys: k.keys, display: k.gauge)
        }
        if dirtyRect.intersects(k.gauge.insetBy(dx: -2, dy: -2)) {
            p.gauge(k.gauge, mode: mode, angle: angle, pressure: air, active: ready)
        }
        if dirtyRect.intersects(k.keys) {
            ctx.saveGState()
            ctx.clip(to: k.keys)
            p.fill(k.keys, 0x1c100a)
            for index in KeyMap.whites {
                let r = k.rect(index).insetBy(dx: 0.72, dy: 0)
                let held = down.contains(index)
                p.ivory(r, held: held)
                label(index, rect: r, dark: false, paint: p)
            }
            for index in KeyMap.blacks {
                let r = k.rect(index)
                p.ebony(r, held: down.contains(index))
                label(index, rect: r, dark: true, paint: p)
            }
            p.gradient(CGRect(x: k.keys.minX, y: k.top, width: k.keys.width, height: 15),
                       [0x1e0a05, 0x1e0a05], alphas: [0.42, 0])
            ctx.restoreGState()
        }
    }

    private func label(_ index: Int, rect: CGRect, dark: Bool, paint: Paint) {
        let held = down.contains(index)
        let face = held ? 0x482006 : dark ? 0xf6ede1 : 0x403a33
        let tint = held ? 0x733210 : dark ? 0xc7b9a5 : 0x766451
        let name = tuning.label(index, western: western)
        let scale = min(1, keyboard.keys.height/223, keyboard.step/57)
        let bottom = rect.maxY + (held ? 2 : 0)
        let shortcut = KeyMap.names[index]
        let yKey = bottom - (dark ? 45 : 55)*scale
        let yNote = bottom - (dark ? 25 : 30)*scale
        paint.text(shortcut, at: CGPoint(x: rect.midX, y: yKey),
                   font: .systemFont(ofSize: (dark ? 16 : 21)*scale, weight: .semibold), rgb: face)
        paint.text(name, at: CGPoint(x: rect.midX, y: yNote),
                   font: .systemFont(ofSize: (dark ? 11 : 13.5)*scale, weight: .medium), rgb: tint)
        if !western && (index < 12 || index == 24) {
            let yDot = yNote + (index < 12 ? (dark ? 8.5 : 10) : -9)*scale
            paint.fill(CGRect(x: rect.midX-1, y: yDot-1, width: 2, height: 2), tint, 1)
        }
    }
}

extension Paint {
    func ivory(_ rect: CGRect, held: Bool) {
        let depth: CGFloat = held ? 2 : 7
        gradient(rect, [0xe2c8a0, 0x886c49, 0xd0b897], radius: 4)
        let face = CGRect(x: rect.minX, y: rect.minY-4, width: rect.width, height: rect.height-depth+4)
        gradient(face, held ? [0xb86427, 0xffbc6f, 0xffcc83] : [0xbbb0a3, 0xf2eadb, 0xfff9ec, 0xf9f1de],
                 radius: 4)
        gradient(face, [0x583d27, 0xfff3d3, 0xfffef6, 0xfffbf2, 0x653d1d], radius: 4,
                 horizontal: true, alphas: [0.12, 0.03, 0.10, 0.02, 0.13])
        stroke(face.insetBy(dx: 0.75, dy: 0.75), 0xffffff, 3, 0.9, opacity: held ? 0.24 : 0.57)
    }

    func ebony(_ rect: CGRect, held: Bool) {
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 1.5, height: -3), blur: held ? 3 : 6, color: color(0x110800, 0.55))
        fill(rect, 0x0b0a08, 5)
        ctx.restoreGState()
        let front = CGRect(x: rect.minX+1, y: rect.maxY-18, width: rect.width-2, height: 16)
        gradient(front, held ? [0xaf5d20, 0x7e390f] : [0x524d48, 0x191714, 0x050403], radius: 4)
        let face = CGRect(x: rect.minX+2, y: rect.minY-4, width: rect.width-4, height: rect.height-(held ? 0 : 5))
        gradient(face, held ? [0x984414, 0xe7832e, 0xffae52] : [0x161513, 0x292724, 0x201e1c, 0x121110], radius: 3)
        stroke(face, held ? 0xe9a059 : 0x524c43, 3, 0.7)
        fill(CGRect(x: face.minX+2, y: face.maxY-1, width: face.width-4, height: 1),
             0xfff5d2, 0.5, opacity: 0.36)
    }
}
