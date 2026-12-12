import SwiftUI
#if os(iOS)
import UIKit
#else
import AppKit
#endif

// App-only platform helpers (extensions can't reach UIApplication).

/// Puts the keyboard away (iOS) or ends text editing (Mac) without leaving
/// the screen.
@MainActor
func hideKeyboard() {
    #if os(iOS)
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    for scene in UIApplication.shared.connectedScenes {
        (scene as? UIWindowScene)?.windows.forEach { $0.endEditing(true) }
    }
    #else
    NSApp.keyWindow?.makeFirstResponder(nil)
    #endif
}

extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}
