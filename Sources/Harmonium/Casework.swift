import AppKit

extension Paint {
    func folds(width w: CGFloat, deck: CGFloat, pressure: Int) {
        let lift = CGFloat(pressure) * 0.19
        let top = 20 - lift
        let span = w - 84
        let rail = CGRect(x: 32, y: top, width: w-64, height: 16)
        gradient(rail, [0xc58a51, 0x7c4024, 0x432012, 0x220f0a], radius: 6)
        stroke(rail, 0x130a08, 6)
        fill(CGRect(x: 40, y: top+3, width: w-80, height: 1), 0xffd085, opacity: 0.35)
        let start = top + 12
        let fold = (deck + 2 - start) / 4
        for i in 0..<4 {
            let y = start + CGFloat(i)*fold
            let side = CGFloat(3-i) * 1.8
            let rect = CGRect(x: 42+side, y: y, width: span-side*2, height: fold+1)
            gradient(rect, [0x310b0a, 0x9e211b, 0xd2472e, 0x811714, 0x270a08], radius: 2)
            fill(CGRect(x: rect.minX+2, y: y+fold*0.43, width: rect.width-4, height: 0.85),
                 0xff9465, opacity: 0.6)
            for left in [true, false] {
                let x = left ? rect.minX : rect.maxX - 28
                gradient(CGRect(x: x, y: y, width: 28, height: fold+1),
                         [0x110b08, 0x734d30, 0xac7646, 0x58301f, 0x170905], radius: 2)
            }
        }
        let shade = CGRect(x: 42, y: start, width: span, height: deck - start)
        gradient(shade, [0x210606, 0x430700, 0xff5c36, 0x430700, 0x210606],
                 horizontal: true, alphas: [0.46, 0.08, 0.12, 0.08, 0.46])
        gradient(CGRect(x: 42, y: deck-10, width: span, height: 10), [0x100601, 0x100601],
                 alphas: [0, 0.62])
    }

    func cabinet(size: CGSize, deck: CGFloat, keys: CGRect, display: CGRect) {
        let w = size.width, h = size.height
        let box = CGRect(x: 0.5, y: deck, width: w-1, height: h-deck-1)
        gradient(box, [0x8d4d29, 0x5c2a16, 0x4d2516, 0x6f3920, 0x422015], radius: 14)
        gradient(box, [0x2c1009, 0xff9a46, 0x210703, 0xffb77e, 0x330d05],
                 radius: 14, horizontal: true, alphas: [0.45, 0.06, 0.08, 0.04, 0.43])
        grain(CGRect(x: box.minX, y: box.minY, width: box.width, height: keys.minY-deck+15), radius: 14)
        stroke(box, 0x230f0b, 14)
        stroke(box.insetBy(dx: 1.2, dy: 1.2), 0xf0a46c, 13, 1.4, opacity: 0.52)
        stroke(box.insetBy(dx: 6, dy: 6), 0x250c04, 9, 2, opacity: 0.6)
        stroke(box.insetBy(dx: 6, dy: 6), 0xd89954, 9, 0.85, opacity: 0.75)
        let strip = CGRect(x: 8, y: keys.minY-11, width: w-16, height: 6)
        gradient(strip, [0x472013, 0x2a1006, 0xb56e42, 0x743d20])
        for left in [true, false] {
            let side = left ? 10.0 : w-keys.minX+4
            let x = left ? 22.0 : w-22
            let cheek = CGRect(x: side, y: keys.minY-4, width: keys.minX-14, height: keys.height+8)
            gradient(cheek, [0x461c0e, 0xa56138, 0x7f3f1f, 0x532010, 0x331607],
                     radius: 3, horizontal: true)
            screw(x: x, y: deck+21, radius: 4.5)
            screw(x: x, y: h-17, radius: 4.5)
            let lo = left ? 56 : display.maxX+26
            let hi = left ? display.minX-26 : w-56
            grille(x: lo, y: display.midY, width: hi-lo)
        }
        let lip = CGRect(x: 32, y: keys.maxY+6, width: w-64, height: h-keys.maxY-15)
        gradient(lip, [0xb67346, 0x774023, 0x522616, 0x34150b], radius: 2)
        fill(keys.insetBy(dx: -4, dy: -5), 0x1c100a, 4)
        stroke(keys.insetBy(dx: -4, dy: -5), 0x2b1206, 4)
        fill(CGRect(x: keys.minX, y: keys.minY-4, width: keys.width, height: 5), 0xc74734, 1)
    }

    private func grille(x: CGFloat, y: CGFloat, width: CGFloat) {
        // Brass-trimmed sound holes flank the instrument's air gauge.
        let count = max(7, Int(width/13) | 1)
        let step = width/CGFloat(count)
        for i in 0..<count {
            let phase = CGFloat(i)/CGFloat(count-1) * .pi
            let h = 10 + 29 * sin(phase) + 7 * sin(5*phase)
            let shape = CGRect(x: x + (CGFloat(i)+0.5)*step-3, y: y-h/2, width: 6, height: h)
            fill(shape.insetBy(dx: -1, dy: -1).offsetBy(dx: 0, dy: 0.7), 0xe1a361, 4, opacity: 0.62)
            fill(shape.insetBy(dx: -0.8, dy: -0.8).offsetBy(dx: 0, dy: -0.5), 0x311509, 4)
            gradient(shape, [0x100807, 0x28130e, 0x1b0e0b], radius: 3, horizontal: true)
        }
    }

    func gauge(_ rect: CGRect, mode: String, angle: Int?, pressure: Int, active: Bool) {
        gradient(rect, [0xe9bb78, 0x9b6130, 0x754615, 0xffda94], radius: 9)
        stroke(rect, 0x381808, 9, 1.5)
        let face = rect.insetBy(dx: 2, dy: 2)
        gradient(face, [0x0e0e0c, 0x22201a], radius: 7)
        stroke(face, 0x3b2712, 7, 1)
        let y = rect.midY, x = rect.minX
        let dot = CGRect(x: x+20, y: y-3.5, width: 7, height: 7)
        let bulb = active ? 0xabdb94 : 0xfdad5d
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: 7, color: color(bulb, 0.9))
        fill(dot, bulb, 4)
        ctx.restoreGState()
        let font = NSFont.monospacedSystemFont(ofSize: 12, weight: .semibold)
        let source = angle.map { "\(mode) \($0)°" } ?? mode
        text(source, at: CGPoint(x: x+76, y: y), font: font, rgb: 0xe2d9bf, tracking: 0.6)
        fill(CGRect(x: x+126, y: y-9, width: 1, height: 18), 0x484137)
        text("AIR", at: CGPoint(x: x+154, y: y), font: font, rgb: 0xe6d2b1, tracking: 1)
        for i in 0..<20 {
            let tick = CGRect(x: x+179+CGFloat(i)*6, y: y-7, width: 4, height: 14)
            let tint = i < 16 ? 0xffbd61 : 0xff814d
            fill(tick, i*5 < pressure ? tint : 0x433e33, 1)
        }
        text("\(pressure)%", at: CGPoint(x: x+331, y: y), font: font, rgb: 0xf8c680)
    }
}
