import AppKit

extension NSColor {
    convenience init(hex: Int, alpha: CGFloat = 1) {
        self.init(srgbRed: CGFloat(hex >> 16 & 255) / 255,
                  green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
    }
}

struct Paint {
    let ctx: CGContext

    func color(_ rgb: Int, _ opacity: CGFloat = 1) -> CGColor {
        NSColor(hex: rgb, alpha: opacity).cgColor
    }

    func path(_ rect: CGRect, _ r: CGFloat = 0) -> CGPath {
        CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
    }

    func fill(_ rect: CGRect, _ rgb: Int, _ r: CGFloat = 0, opacity: CGFloat = 1) {
        ctx.setFillColor(color(rgb, opacity))
        ctx.addPath(path(rect, r))
        ctx.fillPath()
    }

    func stroke(_ rect: CGRect, _ rgb: Int, _ r: CGFloat, _ width: CGFloat = 1, opacity: CGFloat = 1) {
        ctx.setStrokeColor(color(rgb, opacity))
        ctx.setLineWidth(width)
        ctx.addPath(path(rect, r))
        ctx.strokePath()
    }

    func gradient(_ rect: CGRect, _ colors: [Int], radius: CGFloat = 0,
                  horizontal: Bool = false, alphas: [CGFloat] = []) {
        let stops = colors.enumerated().map { color($1, alphas.isEmpty ? 1 : alphas[$0]) }
        let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                  colors: stops as CFArray, locations: nil)!
        ctx.saveGState()
        ctx.addPath(path(rect, radius))
        ctx.clip()
        let end = horizontal ? CGPoint(x: rect.maxX, y: rect.minY) : CGPoint(x: rect.minX, y: rect.maxY)
        ctx.drawLinearGradient(gradient, start: rect.origin, end: end, options: [])
        ctx.restoreGState()
    }

    func text(_ content: String, at center: CGPoint, font: NSFont, rgb: Int, tracking: CGFloat = 0) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font, .foregroundColor: NSColor(hex: rgb), .kern: tracking
        ]
        let label = content as NSString
        let size = label.size(withAttributes: attributes)
        let origin = CGPoint(x: center.x - (size.width - tracking) * 0.5, y: center.y - size.height * 0.5)
        label.draw(at: origin, withAttributes: attributes)
    }

    func screw(x: CGFloat, y: CGFloat, radius: CGFloat = 5) {
        let r = radius
        let face = CGRect(x: x-r, y: y-r, width: 2*r, height: 2*r)
        fill(face.insetBy(dx: -1, dy: -1).offsetBy(dx: 0, dy: 0.7), 0x2c1307, r+1)
        gradient(face, [0xffdf9a, 0xcc8e4c, 0x87532a], radius: r)
        ctx.saveGState()
        ctx.translateBy(x: x, y: y)
        ctx.rotate(by: sin(x+y))
        fill(CGRect(x: -0.72*r, y: -0.65, width: 1.44*r, height: 1.3), 0x553119, 0.6)
        ctx.restoreGState()
    }

    // Fine, slightly irregular lines cut across the changing walnut color.
    func grain(_ rect: CGRect, radius: CGFloat) {
        ctx.saveGState()
        ctx.addPath(path(rect, radius))
        ctx.clip()
        var seed: UInt32 = 484
        func random() -> CGFloat {
            seed = seed &* 1664525 &+ 1013904223
            return CGFloat(seed % 1024) / 1024
        }
        for _ in 0..<Int(rect.height * 3) {
            let x = rect.minX + (random()-0.3) * rect.width
            let y = rect.minY + random() * rect.height
            let w = (random() * 0.6 + 0.03) * rect.width
            ctx.setStrokeColor(color(random() > 0.65 ? 0xffab66 : 0x1f0701, random()*0.14))
            ctx.setLineWidth(random()*1.3 + 0.2)
            ctx.move(to: CGPoint(x: x, y: y))
            ctx.addCurve(to: CGPoint(x: x+w, y: y+random()*1.5),
                         control1: CGPoint(x: x+w*0.4, y: y+random()*5),
                         control2: CGPoint(x: x+w*0.65, y: y-random()*3))
            ctx.strokePath()
        }
        ctx.restoreGState()
    }
}
