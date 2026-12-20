// Run these two commands from the repository root.
// swift -module-cache-path .build/icon/ModuleCache Tools/MakeIcon.swift
// iconutil -c icns -o Resources/Harmonium.icns .build/icon/Harmonium.iconset
// Draw the instrument in a 1024 pt, top-left coordinate system and render at 2x.
import Foundation
import CoreGraphics
import ImageIO

let space = CGColorSpace(name: CGColorSpace.sRGB)!
let out = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let scratch = out.appendingPathComponent(".build/icon")
let iconset = scratch.appendingPathComponent("Harmonium.iconset")
let resources = out.appendingPathComponent("Resources")
for directory in [iconset, resources] {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
}

func bitmap(_ side: Int) -> CGContext {
    CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
              space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

let canvas = bitmap(2048)
canvas.translateBy(x: 0, y: 2048)
canvas.scaleBy(x: 2, y: -2)

func color(_ value: Int, alpha: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: space, components: [
        CGFloat((value >> 16) & 255) / 255, CGFloat((value >> 8) & 255) / 255,
        CGFloat(value & 255) / 255, alpha])!
}

func box(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ r: CGFloat = 0) -> CGPath {
    CGPath(roundedRect: CGRect(x: x, y: y, width: width, height: height),
           cornerWidth: r, cornerHeight: r, transform: nil)
}

func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGPath {
    CGPath(ellipseIn: CGRect(x: x-r, y: y-r, width: 2*r, height: 2*r), transform: nil)
}

// Continuous corners, with a 100 pt margin around the macOS icon.
func outline(_ inset: CGFloat = 0) -> CGPath {
    let a = 100 + inset
    let b = 1024 - a
    let c: CGFloat = 360
    let d = 1024 - c
    let t = a + (c-a) * 0.16
    let u = 1024 - t
    let path = CGMutablePath()
    path.move(to: CGPoint(x: a, y: c))
    path.addCurve(to: CGPoint(x: c, y: a), control1: CGPoint(x: a, y: t), control2: CGPoint(x: t, y: a))
    path.addLine(to: CGPoint(x: d, y: a))
    path.addCurve(to: CGPoint(x: b, y: c), control1: CGPoint(x: u, y: a), control2: CGPoint(x: b, y: t))
    path.addLine(to: CGPoint(x: b, y: d))
    path.addCurve(to: CGPoint(x: d, y: b), control1: CGPoint(x: b, y: u), control2: CGPoint(x: u, y: b))
    path.addLine(to: CGPoint(x: c, y: b))
    path.addCurve(to: CGPoint(x: a, y: d), control1: CGPoint(x: t, y: b), control2: CGPoint(x: a, y: u))
    path.closeSubpath()
    return path
}

func fill(_ path: CGPath, _ rgb: Int, _ alpha: CGFloat = 1) {
    canvas.setFillColor(color(rgb, alpha: alpha))
    canvas.addPath(path)
    canvas.fillPath()
}

func stroke(_ path: CGPath, _ rgb: Int, _ width: CGFloat, _ alpha: CGFloat = 1) {
    canvas.setLineWidth(width)
    canvas.setStrokeColor(color(rgb, alpha: alpha))
    canvas.addPath(path)
    canvas.strokePath()
}

func inside(_ path: CGPath, _ paint: () -> Void) {
    canvas.saveGState()
    canvas.addPath(path)
    canvas.clip()
    paint()
    canvas.restoreGState()
}

func gradient(_ path: CGPath, _ rgb: [Int], horizontal: Bool = false, alpha: CGFloat = 1) {
    inside(path) {
        let bounds = path.boundingBoxOfPath
        let colors = rgb.map { color($0, alpha: alpha) }
        let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil)!
        let end = horizontal ? CGPoint(x: bounds.maxX, y: bounds.minY) : CGPoint(x: bounds.minX, y: bounds.maxY)
        canvas.drawLinearGradient(gradient, start: bounds.origin, end: end, options: [])
    }
}

func shadow(_ y: CGFloat, _ blur: CGFloat, _ opacity: CGFloat, _ paint: () -> Void) {
    canvas.saveGState()
    canvas.setShadow(offset: CGSize(width: 0, height: -2*y), blur: 2*blur,
                     color: color(0x170806, alpha: opacity))
    paint()
    canvas.restoreGState()
}

let brass = [0x86411B, 0xE99742, 0xFFE6A0, 0xD98B34, 0xFFDA84, 0xB56622, 0x6E321B]
let raisedGold = [0xFFEDAB, 0xFFC366, 0xB06524, 0x6D3011]

func trim(y: CGFloat, height: CGFloat) {
    let bar = box(98, y, 828, height)
    gradient(bar, brass, horizontal: true)
    fill(box(98, y, 828, 2), 0xFFFADB, 0.70)
    fill(box(98, y+height-2, 828, 2), 0x7B2F0F, 0.66)
}

// Curved streaks give the cut wood a grain without any embedded bitmap assets.
func grain(_ path: CGPath, seed: UInt64) {
    var state = seed
    func random() -> CGFloat {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(state >> 32) / 4294967296
    }
    let r = path.boundingBoxOfPath
    inside(path) {
        for _ in 0..<Int(r.height * 1.2) {
            let x = r.minX + r.width * (random() - 0.5)
            let y = r.minY + r.height * random()
            let width = r.width * (0.5 + random())
            let p = CGMutablePath()
            p.move(to: CGPoint(x: x, y: y))
            p.addCurve(to: CGPoint(x: x+width, y: y+random()*10-5),
                control1: CGPoint(x: x+width*0.35, y: y+random()*22-11),
                control2: CGPoint(x: x+width*0.75, y: y+random()*18-9))
            stroke(p, random() < 0.65 ? 0x180309 : 0xFFD38D, 0.8+random()*3, 0.035 + random()*0.04)
        }
    }
}

shadow(15, 24, 0.28) { fill(outline(), 0x210F0B) }
shadow(4, 5, 0.18) { fill(outline(), 0x210F0B) }
inside(outline()) {
    gradient(outline(), [0xE5914C, 0xA24823, 0x69280F, 0x33120D, 0x69260E, 0x47160B, 0x210708])
    gradient(outline(), [0x30110B, 0xCE7339, 0x4A1005, 0x91421A, 0x210909], horizontal: true, alpha: 0.42)
    grain(outline(), seed: 157)
    stroke(outline(5), 0xFFBF7C, 5, 0.50)
    stroke(outline(11), 0x481006, 4, 0.54)
    stroke(outline(26), 0x200405, 9, 0.70)
    stroke(outline(25), 0xECAF5B, 4)
    stroke(outline(42), 0x1B0806, 11)
    inside(outline(47)) {
        // Four folded vermilion bellows with light catching their ridges.
        fill(box(140, 140, 744, 258), 0x3D0407)
        for i in 0..<4 {
            let y = 146 + 53 * CGFloat(i)
            let fold = box(140, y, 744, 54)
            gradient(fold, [0x52040C, 0x9B0A0A, 0xDE2511, 0xFF5429, 0xDC2010, 0x9E0910, 0x530307])
            fill(box(140, y+23, 744, 4), 0xFF9764, 0.65)
            fill(box(140, y+28, 744, 2), 0xFFA55F, 0.36)
        }
        gradient(box(140, 140, 744, 218), [0x1B040A, 0xA00906, 0xF32409, 0xEF3112, 0xC20E07, 0x1B0106],
                 horizontal: true, alpha: 0.32)

        // Keyboard, fitted into the lower half of the case.
        fill(box(140, 505, 744, 380), 0x190A08)
        let width: CGFloat = 730 / 7
        for i in 0..<7 {
            let x = 147 + CGFloat(i)*width + 2
            gradient(box(x, 524, width-4, 353, 8), [0xDDC6A1, 0xA4896C, 0x694D37])
            let face = box(x, 522, width-4, 335, 9)
            gradient(face, [0xB59882, 0xEED8BB, 0xFFF5DA, 0xFFF9E8, 0xF3E4CA])
            stroke(box(x+2, 524, width-8, 330, 8), 0xFFFFEF, 4, 0.72)
            fill(box(x, 533, 5, 317, 2), 0x58210A, 0.14)
        }
        for boundary in [1, 2, 4, 5, 6] {
            let x = 147 + width*CGFloat(boundary)
            let key = box(x-33, 520, 66, 219, 9)
            shadow(9, 10, 0.55) { fill(key, 0x0B090C) }
            gradient(box(x-31, 531, 62, 204, 8), [0x211F24, 0x050506, 0x292529, 0x07060A])
            gradient(box(x-27, 522, 54, 192, 5), [0x090709, 0x2C282A, 0x161418, 0x0A090B])
            fill(box(x-26, 535, 3, 173, 1), 0xE4D6D3, 0.33)
            fill(box(x-25, 711, 50, 3, 1), 0xBAB5AF, 0.54)
        }
        shadow(4, 8, 0.53) { fill(box(140, 510, 744, 34), 0x860E0D) }
        fill(box(140, 537, 744, 4), 0xD42F17)
        stroke(outline(47), 0x220605, 13, 0.36)
    }
    // Lacquered walnut stop board and brass inlay.
    let board = box(96, 355, 832, 174)
    shadow(5, 8, 0.72) { fill(board, 0x200501) }
    gradient(board, [0xBB622E, 0x803313, 0x59200D, 0x3E1008, 0x631E08, 0x35100A])
    gradient(board, [0x1F0705, 0xBF5C1F, 0x461006, 0x872D0C, 0x1F0705], horizontal: true, alpha: 0.37)
    grain(board, seed: 11)
    trim(y: 354, height: 11)
    trim(y: 506, height: 6)
    trim(y: 518, height: 11)
    for x: CGFloat in [219, 354, 670, 805] {
        let y: CGFloat = 436
        shadow(7, 10, 0.85) { fill(circle(x, y, 53), 0x220B07) }
        gradient(circle(x, y, 51), raisedGold)
        gradient(circle(x, y, 45), [0x3A1C0B, 0x181017, 0x49321C])
        shadow(5, 4, 0.73) { fill(circle(x, y, 35), 0x120906) }
        gradient(circle(x, y, 34), [0xFFFFFF, 0xE8CE9F, 0x956238])
        gradient(circle(x, y-4, 29), [0xFFFEF1, 0xF9E1AC])
        stroke(circle(x, y-4, 26), 0xD0A979, 2, 0.62)
    }

    // Inlaid lotus between the stops.
    let lotus = CGMutablePath()
    for angle: CGFloat in [-1.06, -0.53, 0, 0.53, 1.06] {
        let height: CGFloat = angle == 0 ? 103 : (abs(angle) > 0.6 ? 81 : 91)
        let leaf = CGMutablePath()
        leaf.move(to: CGPoint(x: 0, y: -15))
        leaf.addCurve(to: CGPoint(x: 0, y: -height), control1: CGPoint(x: -18, y: -49), control2: CGPoint(x: -14, y: -80))
        leaf.addCurve(to: CGPoint(x: 0, y: -15), control1: CGPoint(x: 14, y: -80), control2: CGPoint(x: 18, y: -49))
        leaf.closeSubpath()
        lotus.addPath(leaf, transform: CGAffineTransform(translationX: 512, y: 486).rotated(by: angle))
    }
    lotus.addPath(box(464, 479, 96, 7, 4))
    shadow(2, 2, 0.77) { fill(lotus, 0xB57029) }
    gradient(lotus, [0xFFC970, 0xFFF0AB, 0xD78A35])
}

let master = canvas.makeImage()!
func write(_ image: CGImage, side: Int, name: String) {
    let renderer = bitmap(side)
    renderer.interpolationQuality = .high
    renderer.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
    let url = iconset.appendingPathComponent(name)
    let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, renderer.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(destination))
}

for side in [16, 32, 128, 256, 512] {
    write(master, side: side, name: "icon_\(side)x\(side).png")
    write(master, side: 2*side, name: "icon_\(side)x\(side)@2x.png")
}

print("Rendered \(iconset.lastPathComponent) in \(scratch.path)")
