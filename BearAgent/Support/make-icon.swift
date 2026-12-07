import AppKit
// Renders the app icon: Bear-red squircle with a white paw.
let size = 1024.0
let img = NSImage(size: NSSize(width: size, height: size))
img.lockFocus()
let rect = NSRect(x: 100, y: 100, width: 824, height: 824)
let path = NSBezierPath(roundedRect: rect, xRadius: 185, yRadius: 185)
NSGradient(starting: NSColor(red: 0.95, green: 0.42, blue: 0.33, alpha: 1), ending: NSColor(red: 0.78, green: 0.20, blue: 0.20, alpha: 1))!.draw(in: path, angle: -90)
let cfg = NSImage.SymbolConfiguration(pointSize: 430, weight: .bold).applying(.init(paletteColors: [.white]))
if let paw = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: nil)?.withSymbolConfiguration(cfg) {
    let s = paw.size
    paw.draw(in: NSRect(x: (size - s.width) / 2, y: (size - s.height) / 2 - 10, width: s.width, height: s.height))
}
let sparkCfg = NSImage.SymbolConfiguration(pointSize: 150, weight: .bold).applying(.init(paletteColors: [NSColor.white.withAlphaComponent(0.92)]))
if let sp = NSImage(systemSymbolName: "sparkle", accessibilityDescription: nil)?.withSymbolConfiguration(sparkCfg) {
    sp.draw(in: NSRect(x: 660, y: 650, width: sp.size.width, height: sp.size.height))
}
img.unlockFocus()
let rep = NSBitmapImageRep(data: img.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
