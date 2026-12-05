#if DEBUG && os(macOS)
import AppKit

/// Debug-only: the Mac app photographs its own window for App Store screenshots
/// (no Screen Recording permission needed).
///
/// Launch with `-ScreenshotDemo YES -ScreenshotScreen <screen> -ScreenshotOutput <file.png>`,
/// optionally `-ScreenshotWindowSize 1000x660`, `-ScreenshotDelay 5` and `-ScreenshotAppearance dark`.
/// The sandbox hides the app's own folders from other tools, so the PNG is printed to standard output
/// as one base64 line starting with `SCREENSHOT <name> `; then the app quits.
enum ScreenshotWindowCapture {
    @MainActor
    static func scheduleIfRequested() {
        let defaults = UserDefaults.standard
        guard ScreenshotDemoData.isEnabled, let outputName = defaults.string(forKey: "ScreenshotOutput") else { return }
        let size = defaults.string(forKey: "ScreenshotWindowSize")?.split(separator: "x").compactMap { Double($0) }
        let delay = defaults.double(forKey: "ScreenshotDelay")

        if defaults.string(forKey: "ScreenshotAppearance") == "dark" {
            NSApp.appearance = NSAppearance(named: .darkAqua)
        } else {
            NSApp.appearance = NSAppearance(named: .aqua)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            guard let window = mainWindow else { return }
            NSApp.activate()
            window.makeKeyAndOrderFront(nil)
            if let size, size.count == 2 {
                window.setContentSize(CGSize(width: size[0], height: size[1]))
                window.center()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + (delay > 0 ? delay : 4)) {
                if let data = capture(window) {
                    print("SCREENSHOT \(outputName) \(data.base64EncodedString())")
                    fflush(stdout)
                }
                NSApp.terminate(nil)
            }
        }
    }

    @MainActor
    private static var mainWindow: NSWindow? {
        NSApp.windows.filter { $0.isVisible && $0.sheetParent == nil && $0.contentView != nil }
            .max { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }
    }

    /// Asks the window server for the real pixels of the window and its sheets (vibrancy and glass included),
    /// then stacks them. An app may always capture its own windows, so no Screen Recording permission is needed.
    /// `CGWindowListCreateImage` is hidden from the current SDK, so it is looked up at run time.
    @MainActor
    private static func capture(_ window: NSWindow) -> Data? {
        typealias CreateImage = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage") else { return nil }
        let createImage = unsafeBitCast(symbol, to: CreateImage.self)
        let optionIncludingWindow: UInt32 = 1 << 3
        let imageOptions: UInt32 = (1 << 0) | (1 << 3) // ignore framing (no shadow), best resolution
        func image(of window: NSWindow) -> CGImage? {
            createImage(.null, optionIncludingWindow, UInt32(window.windowNumber), imageOptions)?.takeRetainedValue()
        }

        guard let base = image(of: window) else { return nil }
        let scale = CGFloat(base.width) / window.frame.width
        guard let context = CGContext(data: nil, width: base.width, height: base.height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.draw(base, in: CGRect(x: 0, y: 0, width: base.width, height: base.height))
        for sheet in window.sheets + (window.childWindows ?? []) where sheet.isVisible {
            guard let sheetImage = image(of: sheet) else { continue }
            let origin = CGPoint(x: (sheet.frame.minX - window.frame.minX) * scale, y: (sheet.frame.minY - window.frame.minY) * scale)
            context.draw(sheetImage, in: CGRect(origin: origin, size: CGSize(width: sheetImage.width, height: sheetImage.height)))
        }
        guard let result = context.makeImage() else { return nil }
        return NSBitmapImageRep(cgImage: result).representation(using: .png, properties: [:])
    }
}
#endif
