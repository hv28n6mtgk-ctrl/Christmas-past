import AppKit
// usage: swift strip.swift out.png height a.png b.png ...  (one row, real proportions)
let args = Array(CommandLine.arguments.dropFirst())
let out = args[0], H = CGFloat(Double(args[1])!), files = Array(args.dropFirst(2))
let gap: CGFloat = 24
let images = files.compactMap { NSImage(contentsOfFile: $0) }
let widths = images.map { img -> CGFloat in
    let rep = img.representations.first!
    return H * CGFloat(rep.pixelsWide) / CGFloat(rep.pixelsHigh)
}
let W = widths.reduce(0, +) + gap * CGFloat(images.count + 1)
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W), pixelsHigh: Int(H + gap * 2), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSColor(calibratedRed: 0.93, green: 0.92, blue: 0.9, alpha: 1).setFill()
NSRect(x: 0, y: 0, width: W, height: H + gap * 2).fill()
var x = gap
for (img, w) in zip(images, widths) {
    img.draw(in: NSRect(x: x, y: gap, width: w, height: H))
    x += w + gap
}
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
