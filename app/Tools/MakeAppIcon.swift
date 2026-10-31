// Draws Ajar's app icon: a door left ajar, with daylight showing through the
// gap. Run it from the app folder after changing the design:
//
//   swift Tools/MakeAppIcon.swift Ajar/Assets.xcassets/AppIcon.appiconset/AppIcon.png
//
// The canvas is 1024 x 1024 points with the origin at the top left. iOS rounds
// the corners itself, so the image is a plain opaque square.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let output = CommandLine.arguments.dropFirst().first ?? "AppIcon.png"

func color(_ red: Double, _ green: Double, _ blue: Double, _ alpha: Double = 1) -> CGColor {
    CGColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
}

let space = CGColorSpace(name: CGColorSpace.sRGB)!
guard let context = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
    space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
) else { fatalError("Couldn't create the drawing context") }

// Flip to top-left coordinates, like a design tool.
context.translateBy(x: 0, y: CGFloat(size))
context.scaleBy(x: 1, y: -1)

// Background: fresh green fading to teal.
let background = CGGradient(
    colorsSpace: space,
    colors: [color(0.24, 0.80, 0.56), color(0.05, 0.52, 0.47)] as CFArray,
    locations: [0, 1]
)!
context.drawLinearGradient(background, start: .zero, end: CGPoint(x: 0, y: size), options: [])

// Daylight in the doorway.
context.setFillColor(color(0.95, 1.0, 0.96))
context.fill(CGRect(x: 352, y: 240, width: 320, height: 620))

// The door, swung slightly open. It's hinged on the left, so its free edge
// is farther away and looks shorter.
let door = CGMutablePath()
door.move(to: CGPoint(x: 352, y: 240))
door.addLine(to: CGPoint(x: 568, y: 282))
door.addLine(to: CGPoint(x: 568, y: 826))
door.addLine(to: CGPoint(x: 352, y: 860))
door.closeSubpath()
context.addPath(door)
context.setFillColor(color(0.04, 0.42, 0.33))
context.fillPath()

// Doorknob.
context.setFillColor(color(1, 1, 1, 0.9))
context.fillEllipse(in: CGRect(x: 520, y: 548, width: 30, height: 30))

// Frame (an upside-down U) and floor.
context.setStrokeColor(color(1, 1, 1))
context.setLineCap(.round)
context.setLineJoin(.round)
// The sides stop at 850 so their round ends stay hidden under the floor line.
let frame = CGMutablePath()
frame.move(to: CGPoint(x: 332, y: 850))
frame.addLine(to: CGPoint(x: 332, y: 220))
frame.addLine(to: CGPoint(x: 692, y: 220))
frame.addLine(to: CGPoint(x: 692, y: 850))
context.addPath(frame)
context.setLineWidth(40)
context.strokePath()
context.move(to: CGPoint(x: 232, y: 860))
context.addLine(to: CGPoint(x: 792, y: 860))
context.setLineWidth(28)
context.strokePath()

guard let image = context.makeImage(),
      let destination = CGImageDestinationCreateWithURL(
          URL(fileURLWithPath: output) as CFURL, UTType.png.identifier as CFString, 1, nil)
else { fatalError("Couldn't write \(output)") }
CGImageDestinationAddImage(destination, image, nil)
guard CGImageDestinationFinalize(destination) else { fatalError("Couldn't write \(output)") }
print("Wrote \(output)")
