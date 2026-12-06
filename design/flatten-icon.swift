// Makes the App Store icon from design/AppIcon.svg (run from the repo root):
//   qlmanage -t -s 1024 -o /tmp design/AppIcon.svg
//   swift design/flatten-icon.swift /tmp/AppIcon.svg.png ChristmasPast/Assets.xcassets/AppIcon.appiconset/AppIcon.png
// It redraws the PNG with no alpha channel, since App Store icons cannot have transparency.

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let args = CommandLine.arguments
let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: args[1]) as CFURL, nil)!
let image = CGImageSourceCreateImageAtIndex(src, 0, nil)!
let ctx = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
ctx.setFillColor(CGColor(srgbRed: 0x0F / 255, green: 0x1B / 255, blue: 0x2D / 255, alpha: 1))
ctx.fill(CGRect(x: 0, y: 0, width: image.width, height: image.height))
ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: args[2]) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
CGImageDestinationFinalize(dest)
