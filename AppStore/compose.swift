// Builds App Store screenshots from simulator captures:
// colorful gradient with glow and floating flashcard shapes, a headline with a highlighted phrase,
// the app screen in a device frame, and a floating feature badge.
//
// Usage:
//   swift AppStore/compose.swift <captions.tsv> <raw-folder> <output-folder> <width> <height>
//
// captions.tsv — one image per line, tab-separated:
//   raw-file  headline  subtitle  badge-symbol  badge-text  [badge-y]
// In the headline, `\n` breaks the line and *stars* mark the highlighted phrase.
// badge-symbol is an SF Symbol name (leave badge columns empty for no badge).
// badge-y (optional) is the badge's distance from the bottom as a fraction of the height, to keep it off key content.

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
let isTablet = size.width / size.height > 0.6
/// Landscape canvas: Mac App Store (2880 × 1800). Uses the iPad text sizes and shows a bare app window.
let isMac = size.width > size.height
/// Every measurement is designed for a 1320-pt-wide phone canvas (or 2064 for iPad) and scaled from there.
let scale = size.width / (isTablet ? 2064 : 1320)
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func nsColor(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(cgColor: color(hex, alpha))!
}

struct Palette {
    let gradient: [UInt32]
    let glowA: UInt32
    let glowB: UInt32
    let highlight: UInt32
    let badgeTint: UInt32
}

/// Alternating palettes make the carousel lively while staying on the app icon's indigo.
let palettes = [
    Palette(gradient: [0x7B6BFF, 0x4B2FD6, 0x1E1466], glowA: 0xFF6FD8, glowB: 0x4FD1FF, highlight: 0xFFD84D, badgeTint: 0x4B2FD6),
    Palette(gradient: [0x5E9BFF, 0x3D4FE0, 0x18207A], glowA: 0xB07CFF, glowB: 0x5CF2E0, highlight: 0xFFE066, badgeTint: 0x2F6BFF),
    Palette(gradient: [0xA36BFF, 0x6A2FD6, 0x2A0E6B], glowA: 0xFF7A9C, glowB: 0xFFC857, highlight: 0x7DF9D0, badgeTint: 0x8A3FFC),
]

// MARK: - Text

/// Headline with `*highlighted*` segments.
func headlineString(_ text: String, font: NSFont, highlight: NSColor) -> NSAttributedString {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    paragraph.lineSpacing = 2 * scale
    let result = NSMutableAttributedString()
    for (index, segment) in text.components(separatedBy: "*").enumerated() {
        let isHighlighted = index % 2 == 1
        result.append(NSAttributedString(string: segment, attributes: [
            .font: font,
            .foregroundColor: isHighlighted ? highlight : NSColor.white,
            .paragraphStyle: paragraph,
            .kern: -1.5 * scale,
        ]))
    }
    return result
}

func plainString(_ text: String, font: NSFont, color textColor: NSColor) -> NSAttributedString {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    return NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: textColor, .paragraphStyle: paragraph])
}

/// Draws centered text with its top edge at `top` (measured from the top of the canvas). Returns the height used.
func draw(_ string: NSAttributedString, in context: CGContext, top: CGFloat, width: CGFloat) -> CGFloat {
    let bounds = string.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading])
    let height = ceil(bounds.height)
    let rect = CGRect(x: (size.width - width) / 2, y: size.height - top - height, width: width, height: height)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    string.draw(with: rect, options: [.usesLineFragmentOrigin, .usesFontLeading])
    NSGraphicsContext.restoreGraphicsState()
    return height
}

// MARK: - Background

func drawBackground(in context: CGContext, palette: Palette, index: Int) {
    let gradient = CGGradient(colorsSpace: colorSpace, colors: palette.gradient.map { color($0) } as CFArray, locations: [0, 0.5, 1])!
    context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: size.height), end: CGPoint(x: size.width, y: 0), options: [])

    // Two soft colored glows, mirrored on every other image.
    let mirror = index % 2 == 1
    func glow(_ hex: UInt32, alpha: CGFloat, at point: CGPoint, radius: CGFloat) {
        let glowGradient = CGGradient(colorsSpace: colorSpace, colors: [color(hex, alpha), color(hex, 0)] as CFArray, locations: [0, 1])!
        context.drawRadialGradient(glowGradient, startCenter: point, startRadius: 0, endCenter: point, endRadius: radius, options: [])
    }
    glow(palette.glowA, alpha: 0.55, at: CGPoint(x: size.width * (mirror ? 0.95 : 0.05), y: size.height * 0.80), radius: size.width * 0.75)
    glow(palette.glowB, alpha: 0.40, at: CGPoint(x: size.width * (mirror ? 0.05 : 0.95), y: size.height * 0.25), radius: size.width * 0.70)
    glow(0xFFFFFF, alpha: 0.18, at: CGPoint(x: size.width * 0.5, y: size.height * 0.98), radius: size.width * 0.6)

    // Faint floating flashcards.
    func floatingCard(center: CGPoint, width: CGFloat, angle: CGFloat, alpha: CGFloat) {
        context.saveGState()
        context.translateBy(x: center.x, y: center.y)
        context.rotate(by: angle * .pi / 180)
        let rect = CGRect(x: -width / 2, y: -width * 0.33, width: width, height: width * 0.66)
        let path = CGPath(roundedRect: rect, cornerWidth: width * 0.09, cornerHeight: width * 0.09, transform: nil)
        context.addPath(path)
        context.setFillColor(color(0xFFFFFF, alpha))
        context.fillPath()
        context.addPath(path)
        context.setStrokeColor(color(0xFFFFFF, alpha * 1.8))
        context.setLineWidth(3 * scale)
        context.strokePath()
        context.restoreGState()
    }
    let side: CGFloat = mirror ? -1 : 1
    floatingCard(center: CGPoint(x: size.width * (0.5 + 0.47 * side), y: size.height * 0.62), width: size.width * 0.34, angle: 18 * side, alpha: 0.08)
    floatingCard(center: CGPoint(x: size.width * (0.5 - 0.46 * side), y: size.height * 0.40), width: size.width * 0.26, angle: -14 * side, alpha: 0.07)

    // Large faint German letters.
    let letters = ["Ä", "ß", "Ü", "Ö"]
    let letter = letters[index % letters.count]
    let letterString = NSAttributedString(string: letter, attributes: [
        .font: NSFont.systemFont(ofSize: size.width * 0.42, weight: .black),
        .foregroundColor: NSColor.white.withAlphaComponent(0.06),
    ])
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    letterString.draw(at: CGPoint(x: mirror ? size.width * 0.02 : size.width * 0.66, y: size.height * 0.05))
    NSGraphicsContext.restoreGraphicsState()

    // A few sparkles.
    let sparkles: [(CGFloat, CGFloat, CGFloat)] = [(0.12, 0.70, 10), (0.88, 0.74, 7), (0.80, 0.93, 6), (0.20, 0.95, 5), (0.93, 0.50, 6)]
    for (x, y, radius) in sparkles {
        let point = CGPoint(x: size.width * (mirror ? 1 - x : x), y: size.height * y)
        context.setFillColor(color(0xFFFFFF, 0.55))
        context.fillEllipse(in: CGRect(x: point.x - radius * scale, y: point.y - radius * scale, width: radius * 2 * scale, height: radius * 2 * scale))
    }
}

// MARK: - Device

/// Draws the device frame and screen; returns the frame rect (bottom-left origin).
func drawDevice(_ screenshot: CGImage, in context: CGContext, top: CGFloat) -> CGRect {
    if isMac { return drawMacWindow(screenshot, in: context, top: top) }
    let screenAspect = CGFloat(screenshot.height) / CGFloat(screenshot.width)
    var screenWidth: CGFloat
    if isTablet {
        screenWidth = min(size.width * 0.82, (size.height - top - size.height * 0.05) / screenAspect)
    } else {
        screenWidth = size.width * 0.80
    }
    let screenHeight = screenWidth * screenAspect
    let bezel = screenWidth * (isTablet ? 0.024 : 0.034)
    let frameRect = CGRect(x: (size.width - screenWidth) / 2 - bezel, y: size.height - top - screenHeight - bezel * 2,
                           width: screenWidth + bezel * 2, height: screenHeight + bezel * 2)
    let outerRadius = screenWidth * (isTablet ? 0.062 : 0.16)
    let framePath = CGPath(roundedRect: frameRect, cornerWidth: outerRadius, cornerHeight: outerRadius, transform: nil)

    // Shadow, body and a metallic edge.
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -40 * scale), blur: 110 * scale, color: color(0x0A0530, 0.65))
    context.addPath(framePath)
    context.setFillColor(color(0x101014))
    context.fillPath()
    context.restoreGState()
    context.saveGState()
    context.addPath(framePath)
    context.replacePathWithStrokedPath()
    context.clip()
    let edge = CGGradient(colorsSpace: colorSpace, colors: [color(0x9A9AA8), color(0x3A3A44), color(0x8A8A96)] as CFArray, locations: [0, 0.5, 1])!
    context.restoreGState()
    context.saveGState()
    context.setLineWidth(6 * scale)
    context.addPath(framePath)
    context.replacePathWithStrokedPath()
    context.clip()
    context.drawLinearGradient(edge, start: CGPoint(x: frameRect.minX, y: frameRect.maxY), end: CGPoint(x: frameRect.maxX, y: frameRect.minY), options: [])
    context.restoreGState()

    // Screen.
    let screenRect = frameRect.insetBy(dx: bezel, dy: bezel)
    let innerRadius = outerRadius - bezel
    context.saveGState()
    context.addPath(CGPath(roundedRect: screenRect, cornerWidth: innerRadius, cornerHeight: innerRadius, transform: nil))
    context.clip()
    context.interpolationQuality = .high
    context.draw(screenshot, in: screenRect)
    if !isTablet {
        // Dynamic Island (simulator captures leave that area empty).
        let islandWidth = screenWidth * 0.285
        let islandHeight = screenWidth * 0.083
        let islandRect = CGRect(x: screenRect.midX - islandWidth / 2, y: screenRect.maxY - screenWidth * 0.028 - islandHeight,
                                width: islandWidth, height: islandHeight)
        context.addPath(CGPath(roundedRect: islandRect, cornerWidth: islandHeight / 2, cornerHeight: islandHeight / 2, transform: nil))
        context.setFillColor(color(0x000000))
        context.fillPath()
    }
    context.restoreGState()
    return frameRect
}

/// Mac captures are the app window itself (with its own rounded corners), so it only gets a shadow and a thin outline.
/// It is wide enough to run off the bottom edge, like the phone.
func drawMacWindow(_ screenshot: CGImage, in context: CGContext, top: CGFloat) -> CGRect {
    let width = size.width * 0.80
    let height = width * CGFloat(screenshot.height) / CGFloat(screenshot.width)
    let rect = CGRect(x: (size.width - width) / 2, y: size.height - top - height, width: width, height: height)
    let radius = width * 0.0135
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -36 * scale), blur: 120 * scale, color: color(0x0A0530, 0.6))
    context.addPath(path)
    context.setFillColor(color(0xFFFFFF))
    context.fillPath()
    context.restoreGState()

    context.saveGState()
    context.addPath(path)
    context.clip()
    context.interpolationQuality = .high
    context.draw(screenshot, in: rect)
    context.restoreGState()

    context.addPath(path)
    context.setStrokeColor(color(0xFFFFFF, 0.35))
    context.setLineWidth(3 * scale)
    context.strokePath()
    return rect
}

// MARK: - Badge

func drawBadge(symbol: String, text: String, yOverride: CGFloat?, in context: CGContext, palette: Palette, deviceFrame: CGRect, index: Int) {
    let font = NSFont.systemFont(ofSize: (isTablet ? 44 : 46) * scale, weight: .bold)
    let label = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: nsColor(0x1D1D1F)])
    let labelSize = label.size()
    let height = (isTablet ? 112 : 118) * scale
    let iconDiameter = height - 24 * scale
    let padding = 12 * scale
    let width = padding + iconDiameter + 22 * scale + labelSize.width + 34 * scale

    // Alternate sides, overlapping the device edge; vertical position varies a little per image.
    let onLeft = index % 2 == 0
    let overlap = width * (isMac ? 0.45 : 0.28)
    let x = onLeft ? max(deviceFrame.minX - overlap, size.width * 0.03) : min(deviceFrame.maxX + overlap - width, size.width * 0.97 - width)
    let defaultFractions: [CGFloat] = isMac ? [0.44, 0.30, 0.56] : isTablet ? [0.36, 0.30, 0.40] : [0.40, 0.33, 0.46]
    let yFraction: CGFloat = yOverride ?? defaultFractions[index % 3]
    let rect = CGRect(x: x, y: size.height * yFraction, width: width, height: height)
    let path = CGPath(roundedRect: rect, cornerWidth: height / 2, cornerHeight: height / 2, transform: nil)

    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -14 * scale), blur: 40 * scale, color: color(0x0A0530, 0.45))
    context.addPath(path)
    context.setFillColor(color(0xFFFFFF))
    context.fillPath()
    context.restoreGState()

    // Icon in a gradient circle.
    let iconRect = CGRect(x: rect.minX + padding, y: rect.minY + (height - iconDiameter) / 2, width: iconDiameter, height: iconDiameter)
    context.saveGState()
    context.addEllipse(in: iconRect)
    context.clip()
    let iconGradient = CGGradient(colorsSpace: colorSpace, colors: [color(palette.glowA), color(palette.badgeTint)] as CFArray, locations: [0, 1])!
    context.drawLinearGradient(iconGradient, start: CGPoint(x: iconRect.minX, y: iconRect.maxY), end: CGPoint(x: iconRect.maxX, y: iconRect.minY), options: [])
    context.restoreGState()
    if let symbolImage = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
        .withSymbolConfiguration(.init(pointSize: iconDiameter * 0.46, weight: .bold).applying(.init(hierarchicalColor: .white))) {
        let symbolSize = symbolImage.size
        let symbolRect = CGRect(x: iconRect.midX - symbolSize.width / 2, y: iconRect.midY - symbolSize.height / 2, width: symbolSize.width, height: symbolSize.height)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        symbolImage.draw(in: symbolRect)
        NSGraphicsContext.restoreGraphicsState()
    } else {
        print("  unknown SF Symbol \(symbol)")
    }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    label.draw(at: CGPoint(x: iconRect.maxX + 22 * scale, y: rect.midY - labelSize.height / 2))
    NSGraphicsContext.restoreGraphicsState()
}

// MARK: - Compose

func compose(rawFile: String, headline: String, subtitle: String, badgeSymbol: String, badgeText: String, badgeY: CGFloat?, index: Int) {
    guard let image = NSImage(contentsOf: rawFolder.appendingPathComponent(rawFile)),
          let screenshot = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        print("missing \(rawFile)")
        return
    }
    let palette = palettes[index % palettes.count]
    let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                            space: colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    drawBackground(in: context, palette: palette, index: index)

    let textWidth = size.width * (isTablet ? 0.86 : 0.90)
    var top = size.height * (isTablet ? 0.04 : 0.05)
    top += draw(headlineString(headline, font: .systemFont(ofSize: (isTablet ? 104 : 124) * scale, weight: .black), highlight: nsColor(palette.highlight)),
                in: context, top: top, width: textWidth)
    top += 22 * scale
    top += draw(plainString(subtitle, font: .systemFont(ofSize: (isTablet ? 48 : 52) * scale, weight: .semibold), color: NSColor.white.withAlphaComponent(0.85)),
                in: context, top: top, width: textWidth)
    top += (isTablet ? 64 : 76) * scale
    // Same device position on every phone image, whether the headline has one line or two.
    if !isTablet { top = max(top, size.height * 0.225) }

    let deviceFrame = drawDevice(screenshot, in: context, top: top)
    if !badgeSymbol.isEmpty, !badgeText.isEmpty {
        drawBadge(symbol: badgeSymbol, text: badgeText, yOverride: badgeY, in: context, palette: palette, deviceFrame: deviceFrame, index: index)
    }

    let outputName = String(format: "%02d.png", index + 1)
    let destination = CGImageDestinationCreateWithURL(outputFolder.appendingPathComponent(outputName) as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, context.makeImage()!, nil)
    CGImageDestinationFinalize(destination)
    print("wrote \(outputFolder.lastPathComponent)/\(outputName) \(Int(size.width))x\(Int(size.height))")
}

let lines = try String(contentsOfFile: captionsPath, encoding: .utf8)
    .split(separator: "\n")
    .filter { !$0.hasPrefix("#") && !$0.trimmingCharacters(in: .whitespaces).isEmpty }
for (index, line) in lines.enumerated() {
    var fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
    guard fields.count >= 3 else { continue }
    while fields.count < 6 { fields.append("") }
    compose(rawFile: fields[0], headline: fields[1].replacingOccurrences(of: "\\n", with: "\n"), subtitle: fields[2],
            badgeSymbol: fields[3], badgeText: fields[4], badgeY: Double(fields[5]).map { CGFloat($0) }, index: index)
}
