import SwiftUI

// The few places iOS and macOS differ in name only. Shared views and services
// use these so the same code builds for iPhone, iPad and Mac.

#if os(iOS)
import UIKit

typealias PlatformImage = UIImage
typealias PlatformColor = UIColor
typealias PlatformFont = UIFont

extension Image {
    init(platformImage: PlatformImage) { self.init(uiImage: platformImage) }
}
#elseif os(macOS)
import AppKit

typealias PlatformImage = NSImage
typealias PlatformColor = NSColor
typealias PlatformFont = NSFont

extension Image {
    init(platformImage: PlatformImage) { self.init(nsImage: platformImage) }
}

extension NSImage {
    convenience init(cgImage: CGImage) {
        self.init(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
    }

    func jpegData(compressionQuality: CGFloat) -> Data? {
        bitmap?.representation(using: .jpeg, properties: [.compressionFactor: compressionQuality])
    }

    func pngData() -> Data? {
        bitmap?.representation(using: .png, properties: [:])
    }

    private var bitmap: NSBitmapImageRep? {
        guard let cg = cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        return NSBitmapImageRep(cgImage: cg)
    }
}
#endif

extension PlatformColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: alpha)
    }
}

extension ToolbarItemPlacement {
    /// Leading end of the bar: top-left on iPhone and iPad, the navigation
    /// area on Mac.
    static var barLeading: ToolbarItemPlacement {
        #if os(iOS)
        .topBarLeading
        #else
        .navigation
        #endif
    }

    /// Trailing end of the bar: top-right on iPhone and iPad, the primary
    /// action area on Mac.
    static var barTrailing: ToolbarItemPlacement {
        #if os(iOS)
        .topBarTrailing
        #else
        .primaryAction
        #endif
    }
}

extension View {
    /// A small title in the bar on iPhone and iPad. Mac windows have no large
    /// titles, so there it does nothing.
    @ViewBuilder
    func inlineNavigationTitle(_ inline: Bool = true) -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(inline ? .inline : .automatic)
        #else
        self
        #endif
    }
}

extension View {
    /// A text field for web addresses: URL keyboard, no capitals or
    /// corrections.
    func urlEntry() -> some View {
        #if os(iOS)
        keyboardType(.URL)
            .textContentType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
        #else
        textContentType(.URL)
            .autocorrectionDisabled()
        #endif
    }

    /// Turns on a list's selection checkmarks on iPhone and iPad. Mac lists
    /// select with a click (and Command-click) without an edit mode.
    @ViewBuilder
    func listEditing(_ editing: Bool) -> some View {
        #if os(iOS)
        environment(\.editMode, .constant(editing ? .active : .inactive))
        #else
        self
        #endif
    }
}

#if os(macOS)
extension NSImage {
    /// The bitmap behind the image, as `UIImage.cgImage` gives on iOS.
    var cgImage: CGImage? { cgImage(forProposedRect: nil, context: nil, hints: nil) }
}
#endif
