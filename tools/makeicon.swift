import AppKit

// Ember field with the app's own north-arrow mark, matching the header.
// Full bleed: iOS applies the rounded-square mask itself, and an icon that
// draws its own corners ends up with a visible seam inside the mask.
let size = 1024.0
let ember = NSColor(srgbRed: 1.0, green: 0.37, blue: 0.12, alpha: 1)

let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()
ember.setFill()
NSRect(x: 0, y: 0, width: size, height: size).fill()

if let symbol = NSImage(systemSymbolName: "location.north.fill", accessibilityDescription: nil) {
    let config = NSImage.SymbolConfiguration(pointSize: size * 0.52, weight: .semibold)
    if let glyph = symbol.withSymbolConfiguration(config) {
        let tinted = NSImage(size: glyph.size)
        tinted.lockFocus()
        NSColor.white.set()
        NSRect(origin: .zero, size: glyph.size).fill(using: .sourceOver)
        glyph.draw(at: .zero, from: NSRect(origin: .zero, size: glyph.size),
                   operation: .destinationIn, fraction: 1)
        tinted.unlockFocus()
        let w = glyph.size.width, h = glyph.size.height
        tinted.draw(in: NSRect(x: (size - w) / 2, y: (size - h) / 2, width: w, height: h))
    }
}
image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else { exit(1) }
try! png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
print("wrote \(CommandLine.arguments[1])")
