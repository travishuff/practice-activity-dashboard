// Draws the iOS app icon from the same design as assets/app-icon.svg, but full
// bleed and opaque, which iOS requires (it applies its own corner mask).
//
//   swift ios/scripts/make-app-icon.swift ios/App/Assets.xcassets/AppIcon.appiconset/AppIcon.png
import AppKit
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let output = CommandLine.arguments.dropFirst().first ?? "AppIcon.png"
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let context = CGContext(
  data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
  space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
)!

func color(_ hex: Int) -> CGColor {
  CGColor(
    srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
    green: CGFloat((hex >> 8) & 0xFF) / 255,
    blue: CGFloat(hex & 0xFF) / 255,
    alpha: 1
  )
}

// The SVG gradient runs from the top left to the bottom right. CoreGraphics
// puts the origin at the bottom left, so flip the y coordinates.
let gradient = CGGradient(colorsSpace: space, colors: [color(0xF07A2F), color(0xC94B08)] as CFArray, locations: [0, 1])!
context.drawLinearGradient(
  gradient,
  start: CGPoint(x: 180, y: size - 120),
  end: CGPoint(x: 844, y: size - 904),
  options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
)

let font = NSFont.systemFont(ofSize: 360, weight: .heavy)
let text = NSAttributedString(string: "PA", attributes: [
  .font: font,
  .foregroundColor: NSColor.white,
  .kern: -24,
])
let line = CTLineCreateWithAttributedString(text)
let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
context.textPosition = CGPoint(
  x: (CGFloat(size) - bounds.width) / 2 - bounds.minX,
  y: (CGFloat(size) - bounds.height) / 2 - bounds.minY
)
CTLineDraw(line, context)

let destination = CGImageDestinationCreateWithURL(
  URL(fileURLWithPath: output) as CFURL, UTType.png.identifier as CFString, 1, nil
)!
CGImageDestinationAddImage(destination, context.makeImage()!, nil)
guard CGImageDestinationFinalize(destination) else { fatalError("Could not write \(output)") }
