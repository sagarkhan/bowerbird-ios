// Draws the "Save to Bowerbird" action icon: a black glyph on a clear
// background. iOS uses only its shape (it is shown as a template image).
// Run: swift Tools/make-action-icon.swift
import AppKit

let size = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let config = NSImage.SymbolConfiguration(pointSize: 620, weight: .semibold)
let symbol = NSImage(systemSymbolName: "tray.and.arrow.down.fill", accessibilityDescription: nil)!
    .withSymbolConfiguration(config)!
let tinted = NSImage(size: symbol.size, flipped: false) { rect in
    symbol.draw(in: rect)
    NSColor.black.set()
    rect.fill(using: .sourceAtop)
    return true
}
let scale = min(760 / tinted.size.width, 760 / tinted.size.height)
let w = tinted.size.width * scale, h = tinted.size.height * scale
tinted.draw(in: NSRect(x: (CGFloat(size) - w) / 2, y: (CGFloat(size) - h) / 2, width: w, height: h))
NSGraphicsContext.restoreGraphicsState()
let out = URL(fileURLWithPath: "BowerbirdAction/Assets.xcassets/AppIcon.appiconset/ActionIcon.png")
try! rep.representation(using: .png, properties: [:])!.write(to: out)
print("Wrote", out.path)
