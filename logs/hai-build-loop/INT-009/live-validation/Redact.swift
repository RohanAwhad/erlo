import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let input = CommandLine.arguments[1], output = CommandLine.arguments[2]
let rects = CommandLine.arguments[3...].map { $0.split(separator: ",").map { CGFloat(Double($0)!) } }
let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: input) as CFURL, nil)!
let image = CGImageSourceCreateImageAtIndex(source, 0, nil)!
let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
let height = CGFloat(image.height)
for rect in rects {
    context.setFillColor(CGColor(red: 0.17, green: 0.17, blue: 0.18, alpha: 1))
    context.fill(CGRect(x: rect[0], y: height - rect[1] - rect[3], width: rect[2], height: rect[3]))
}
let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: output) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(destination, context.makeImage()!, nil)
guard CGImageDestinationFinalize(destination) else { exit(2) }
print("redacted=\(output)")
