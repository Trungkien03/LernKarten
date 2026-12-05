// Builds App Store screenshots: brand gradient, caption on top, the app screenshot in a device frame.
//
// Usage:
//   swift AppStore/compose.swift <captions.tsv> <raw-folder> <output-folder> <width> <height>
// captions.tsv: one line per image — `raw-file<TAB>headline (\n allowed)<TAB>subtitle`.

import AppKit

let arguments = CommandLine.arguments
guard arguments.count == 6, let canvasWidth = Double(arguments[4]), let canvasHeight = Double(arguments[5]) else {
    print("usage: compose.swift captions.tsv raw-folder output-folder width height")
    exit(1)
}
let captionsPath = arguments[1]
let rawFolder = URL(fileURLWithPath: arguments[2])
let outputFolder = URL(fileURLWithPath: arguments[3])
try? FileManager.default.createDirectory(at: outputFolder, withIntermediateDirectories: true)

let size = CGSize(width: canvasWidth, height: canvasHeight)
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

/// Draws `text` centered horizontally with its top at `top` (in top-left coordinates). Returns the height used.
func drawText(_ text: String, in context: CGContext, font: NSFont, color textColor: NSColor, top: CGFloat, width: CGFloat, lineSpacing: CGFloat) -> CGFloat {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    paragraph.lineSpacing = lineSpacing
    let attributed = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: textColor, .paragraphStyle: paragraph])
    let bounds = attributed.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading])
    let rect = CGRect(x: (size.width - width) / 2, y: size.height - top - ceil(bounds.height), width: width, height: ceil(bounds.height))
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    attributed.draw(with: rect, options: [.usesLineFragmentOrigin, .usesFontLeading])
    NSGraphicsContext.restoreGraphicsState()
    return ceil(bounds.height)
}

func compose(rawFile: String, headline: String, subtitle: String, outputName: String) throws {
    guard let image = NSImage(contentsOf: rawFolder.appendingPathComponent(rawFile)),
          let screenshot = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        print("missing \(rawFile)")
        return
    }
    let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                            space: colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

    // Background: the app icon's indigo gradient with a soft glow.
    let gradient = CGGradient(colorsSpace: colorSpace, colors: [color(0x6D5BFF), color(0x4B2FD6), color(0x22166F)] as CFArray, locations: [0, 0.5, 1])!
    context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: size.height), end: CGPoint(x: size.width, y: 0), options: [])
    let glow = CGGradient(colorsSpace: colorSpace, colors: [color(0xFFFFFF, 0.22), color(0xFFFFFF, 0)] as CFArray, locations: [0, 1])!
    context.drawRadialGradient(glow, startCenter: CGPoint(x: size.width * 0.2, y: size.height * 0.92), startRadius: 0,
                               endCenter: CGPoint(x: size.width * 0.2, y: size.height * 0.92), endRadius: size.width * 0.9, options: [])

    // Caption.
    let scale = size.width / 1320
    let isTablet = size.width / size.height > 0.6
    let textWidth = size.width * 0.86
    var top = size.height * (isTablet ? 0.045 : 0.055)
    top += drawText(headline, in: context, font: .systemFont(ofSize: (isTablet ? 92 : 112) * scale, weight: .heavy),
                    color: .white, top: top, width: textWidth, lineSpacing: 4 * scale)
    top += 28 * scale
    top += drawText(subtitle, in: context, font: .systemFont(ofSize: (isTablet ? 46 : 52) * scale, weight: .medium),
                    color: NSColor.white.withAlphaComponent(0.82), top: top, width: textWidth, lineSpacing: 2 * scale)
    top += (isTablet ? 70 : 80) * scale
    // Same device position on every phone image, whether the headline has one line or two.
    if !isTablet { top = max(top, size.height * 0.215) }

    // Device frame: screenshot keeps its aspect ratio and may run off the bottom edge.
    let screenAspect = CGFloat(screenshot.height) / CGFloat(screenshot.width)
    let availableHeight = size.height - top + size.height * 0.06
    var screenWidth = size.width * 0.80
    if isTablet {
        // Show the whole iPad screen with a margin at the bottom.
        screenWidth = min(screenWidth, (size.height - top - size.height * 0.05) / screenAspect)
    } else {
        screenWidth = min(screenWidth, availableHeight / screenAspect * 1.08)
    }
    let screenHeight = screenWidth * screenAspect
    let bezel = screenWidth * (isTablet ? 0.022 : 0.032)
    let frameRect = CGRect(x: (size.width - screenWidth) / 2 - bezel,
                           y: size.height - top - screenHeight - bezel * 2,
                           width: screenWidth + bezel * 2, height: screenHeight + bezel * 2)
    let outerRadius = screenWidth * (isTablet ? 0.06 : 0.155)
    let framePath = CGPath(roundedRect: frameRect, cornerWidth: outerRadius, cornerHeight: outerRadius, transform: nil)

    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -30 * scale), blur: 90 * scale, color: color(0x000000, 0.45))
    context.addPath(framePath)
    context.setFillColor(color(0x0E0E12))
    context.fillPath()
    context.restoreGState()
    context.addPath(framePath)
    context.setStrokeColor(color(0x4A4A55))
    context.setLineWidth(3 * scale)
    context.strokePath()

    let screenRect = frameRect.insetBy(dx: bezel, dy: bezel)
    let innerRadius = outerRadius - bezel
    context.saveGState()
    context.addPath(CGPath(roundedRect: screenRect, cornerWidth: innerRadius, cornerHeight: innerRadius, transform: nil))
    context.clip()
    context.interpolationQuality = .high
    context.draw(screenshot, in: screenRect)
    context.restoreGState()

    let output = context.makeImage()!
    let destination = CGImageDestinationCreateWithURL(outputFolder.appendingPathComponent(outputName) as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, output, nil)
    CGImageDestinationFinalize(destination)
    print("wrote \(outputName) \(Int(size.width))x\(Int(size.height))")
}

let lines = try String(contentsOfFile: captionsPath, encoding: .utf8).split(separator: "\n").filter { !$0.hasPrefix("#") }
for (index, line) in lines.enumerated() {
    let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
    guard fields.count >= 3 else { continue }
    try compose(rawFile: fields[0], headline: fields[1].replacingOccurrences(of: "\\n", with: "\n"), subtitle: fields[2],
                outputName: String(format: "%02d.png", index + 1))
}
