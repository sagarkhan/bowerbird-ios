// Draws the Bowerbird app icons: a glass bower arch with a blue orb (the treasure)
// inside it. Run from the project folder:
//   swift Tools/make-icon.swift
// Writes, into Bowerbird/Assets.xcassets:
//   AppIcon, AppIcon-Satin, AppIcon-Olive  (default, dark and tinted looks each)
//   IconPreview-Teal, -Satin, -Olive       (small images for the Settings picker)
//
// The art uses a 100 x 100 design grid with y growing downward, matching the
// prototype. For a full Liquid Glass icon, rebuild these layers in Icon Composer:
// background, arch, orb.

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

typealias Stop = (hex: UInt32, alpha: CGFloat)

struct Look {
    var background: [Stop]?     // nil = transparent (dark and tinted looks)
    var arch: [Stop]
    var orb: [Stop]
    var shadow: CGFloat
    var sheen: CGFloat
}

let looks: [String: [String: Look]] = [
    "Teal": [
        "default": Look(background: [(0x2BB89F, 1), (0x0E6B5C, 1), (0x07463C, 1)],
                        arch: [(0xFFFFFF, 0.97), (0xE3F4EF, 0.80)],
                        orb: [(0xE3EEFF, 1), (0x4F87F8, 1), (0x1B3FA8, 1)], shadow: 0.38, sheen: 0.30),
        "dark": Look(background: nil,
                     arch: [(0x8FE8D4, 0.95), (0x2C9A84, 0.85)],
                     orb: [(0xE6F0FF, 1), (0x5E95FF, 1), (0x2449B8, 1)], shadow: 0.55, sheen: 0),
    ],
    "Satin": [
        "default": Look(background: [(0x3B4F86, 1), (0x1B2647, 1), (0x0B1020, 1)],
                        arch: [(0xD9E2FF, 0.95), (0x8FA3E0, 0.80)],
                        orb: [(0xF0EAFF, 1), (0x8E7CFF, 1), (0x4A36C4, 1)], shadow: 0.50, sheen: 0.20),
        "dark": Look(background: nil,
                     arch: [(0xD9E2FF, 0.95), (0x8FA3E0, 0.85)],
                     orb: [(0xF0EAFF, 1), (0xA99BFF, 1), (0x5B47D6, 1)], shadow: 0.55, sheen: 0),
    ],
    "Olive": [
        "default": Look(background: [(0xA9B866, 1), (0x6E7F35, 1), (0x46521E, 1)],
                        arch: [(0xFFFDF2, 0.96), (0xEDE8C8, 0.80)],
                        orb: [(0xE3EEFF, 1), (0x4F87F8, 1), (0x1B3FA8, 1)], shadow: 0.38, sheen: 0.26),
        "dark": Look(background: nil,
                     arch: [(0xE8EFC0, 0.95), (0xA9B866, 0.85)],
                     orb: [(0xE6F0FF, 1), (0x5E95FF, 1), (0x2449B8, 1)], shadow: 0.55, sheen: 0),
    ],
]

// Tinted look: grayscale shapes; iOS applies the person's tint.
let tinted = Look(background: nil,
                  arch: [(0xFFFFFF, 1), (0xD6D6D6, 1)],
                  orb: [(0xFFFFFF, 1), (0xB8B8B8, 1), (0x7A7A7A, 1)], shadow: 0.45, sheen: 0)

let space = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ s: Stop) -> CGColor {
    CGColor(srgbRed: CGFloat((s.hex >> 16) & 0xFF) / 255,
            green: CGFloat((s.hex >> 8) & 0xFF) / 255,
            blue: CGFloat(s.hex & 0xFF) / 255, alpha: s.alpha)
}

func gradient(_ stops: [Stop]) -> CGGradient {
    let locations: [CGFloat] = stops.count == 2 ? [0, 1] : [0, 0.55, 1]
    return CGGradient(colorsSpace: space, colors: stops.map(color) as CFArray, locations: locations)!
}

func archPath() -> CGPath {
    // M31 77 V47 A19 19 0 0 1 69 47 V77, built from points so the flipped
    // coordinate system can't reverse the arc direction.
    let p = CGMutablePath()
    p.move(to: CGPoint(x: 31, y: 77))
    p.addLine(to: CGPoint(x: 31, y: 47))
    for step in 1...90 {
        let a = Double.pi + Double.pi * Double(step) / 90
        p.addLine(to: CGPoint(x: 50 + 19 * cos(a), y: 47 + 19 * sin(a)))
    }
    p.addLine(to: CGPoint(x: 69, y: 77))
    return p
}

func render(_ look: Look, size: Int, opaque: Bool) -> CGImage {
    let info = opaque ? CGImageAlphaInfo.noneSkipLast.rawValue : CGImageAlphaInfo.premultipliedLast.rawValue
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                        space: space, bitmapInfo: info)!
    let k = CGFloat(size) / 100
    ctx.translateBy(x: 0, y: CGFloat(size))
    ctx.scaleBy(x: k, y: -k)                       // design grid: 0...100, y down
    let full = CGRect(x: 0, y: 0, width: 100, height: 100)

    if let bg = look.background {
        ctx.drawLinearGradient(gradient(bg), start: CGPoint(x: 15, y: 0), end: CGPoint(x: 85, y: 100), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        // soft glow, top left
        let glow = CGGradient(colorsSpace: space, colors: [color((0xFFFFFF, 0.22)), color((0xFFFFFF, 0))] as CFArray, locations: [0, 1])!
        ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 28, y: 18), startRadius: 0,
                               endCenter: CGPoint(x: 28, y: 18), endRadius: 70, options: [])
    } else if opaque {
        ctx.setFillColor(color((0x000000, 1)))
        ctx.fill(full)
    }

    // Contact shadow under the orb
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 3 * k, color: color((0x000000, look.shadow * 0.7)))
    ctx.setFillColor(color((0x000000, look.shadow * 0.5)))
    ctx.fillEllipse(in: CGRect(x: 40, y: 77.8, width: 20, height: 4.4))
    ctx.restoreGState()

    // Arch: stroke filled with a vertical gradient, with a drop shadow
    let stroked = archPath().copy(strokingWithWidth: 12, lineCap: .round, lineJoin: .round, miterLimit: 10)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -2.2 * k), blur: 4 * k, color: color((0x00140F, look.shadow)))
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    ctx.addPath(stroked)
    ctx.clip()
    ctx.drawLinearGradient(gradient(look.arch), start: CGPoint(x: 50, y: 22), end: CGPoint(x: 50, y: 83), options: [])
    ctx.endTransparencyLayer()
    ctx.restoreGState()

    // Specular rim along the top of the arch
    ctx.saveGState()
    let rim = CGMutablePath()
    for step in 0...90 {
        let a = Double.pi + Double.pi * Double(step) / 90
        let pt = CGPoint(x: 50 + 24.4 * cos(a), y: 46 + 24.4 * sin(a))
        step == 0 ? rim.move(to: pt) : rim.addLine(to: pt)
    }
    ctx.addPath(rim.copy(strokingWithWidth: 1.4, lineCap: .round, lineJoin: .round, miterLimit: 10))
    ctx.clip()
    let spec = CGGradient(colorsSpace: space, colors: [color((0xFFFFFF, 0)), color((0xFFFFFF, 0.9)), color((0xFFFFFF, 0))] as CFArray, locations: [0, 0.5, 1])!
    ctx.drawLinearGradient(spec, start: CGPoint(x: 25, y: 30), end: CGPoint(x: 75, y: 30), options: [])
    ctx.restoreGState()

    // Orb: a glass sphere
    let orbRect = CGRect(x: 38.5, y: 55, width: 23, height: 23)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -2.2 * k), blur: 4 * k, color: color((0x00140F, look.shadow)))
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    ctx.addEllipse(in: orbRect)
    ctx.clip()
    let c = CGPoint(x: 46.8, y: 61.9)
    ctx.drawRadialGradient(gradient(look.orb), startCenter: c, startRadius: 0, endCenter: c, endRadius: 17.25,
                           options: [.drawsAfterEndLocation])
    ctx.endTransparencyLayer()
    ctx.restoreGState()

    ctx.setStrokeColor(color((0xFFFFFF, 0.55)))
    ctx.setLineWidth(0.8)
    ctx.strokeEllipse(in: CGRect(x: 39, y: 55.5, width: 22, height: 22))

    ctx.saveGState()
    ctx.translateBy(x: 45.8, y: 61.6)
    ctx.rotate(by: -25 * .pi / 180)
    ctx.setFillColor(color((0xFFFFFF, 0.85)))
    ctx.fillEllipse(in: CGRect(x: -4.6, y: -2.8, width: 9.2, height: 5.6))
    ctx.restoreGState()
    ctx.setFillColor(color((0xFFFFFF, 0.28)))
    ctx.fillEllipse(in: CGRect(x: 50.5, y: 71.6, width: 8, height: 2.8))

    // Top sheen over the whole tile
    if look.sheen > 0 {
        let sheen = CGGradient(colorsSpace: space, colors: [color((0xFFFFFF, look.sheen)), color((0xFFFFFF, 0))] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(sheen, start: CGPoint(x: 50, y: 0), end: CGPoint(x: 50, y: 50), options: [])
    }
    return ctx.makeImage()!
}

func write(_ image: CGImage, to path: String) {
    let url = URL(fileURLWithPath: path)
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    precondition(CGImageDestinationFinalize(dest), "Could not write \(path)")
}

func writeJSON(_ object: Any, to path: String) {
    let data = try! JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
    try! data.write(to: URL(fileURLWithPath: path))
}

let assets = "Bowerbird/Assets.xcassets"
let fm = FileManager.default
precondition(fm.fileExists(atPath: assets), "Run from the project folder")

for name in ["Teal", "Satin", "Olive"] {
    let set = name == "Teal" ? "AppIcon" : "AppIcon-\(name)"
    let dir = "\(assets)/\(set).appiconset"
    try? fm.createDirectory(atPath: dir, withIntermediateDirectories: true)
    let l = looks[name]!
    write(render(l["default"]!, size: 1024, opaque: true), to: "\(dir)/\(set).png")
    write(render(l["dark"]!, size: 1024, opaque: false), to: "\(dir)/\(set)-Dark.png")
    write(render(tinted, size: 1024, opaque: false), to: "\(dir)/\(set)-Tinted.png")
    writeJSON([
        "images": [
            ["filename": "\(set).png", "idiom": "universal", "platform": "ios", "size": "1024x1024"],
            ["appearances": [["appearance": "luminosity", "value": "dark"]],
             "filename": "\(set)-Dark.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"],
            ["appearances": [["appearance": "luminosity", "value": "tinted"]],
             "filename": "\(set)-Tinted.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"],
        ],
        "info": ["author": "xcode", "version": 1],
    ], to: "\(dir)/Contents.json")

    // Preview for the in-app picker (alternate app icons can't be loaded as images)
    let pdir = "\(assets)/IconPreview-\(name).imageset"
    try? fm.createDirectory(atPath: pdir, withIntermediateDirectories: true)
    write(render(l["default"]!, size: 240, opaque: true), to: "\(pdir)/IconPreview-\(name).png")
    writeJSON([
        "images": [["filename": "IconPreview-\(name).png", "idiom": "universal"]],
        "info": ["author": "xcode", "version": 1],
    ], to: "\(pdir)/Contents.json")
    print("Wrote \(set) and IconPreview-\(name)")
}
