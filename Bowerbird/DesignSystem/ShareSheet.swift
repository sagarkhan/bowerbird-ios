import SwiftUI
#if os(iOS)
import UIKit
#else
import AppKit
#endif

extension View {
    /// Shows the system share sheet (iOS) or share menu (Mac) for a payload.
    func sharePicker(_ payload: Binding<SharePayload?>) -> some View {
        #if os(iOS)
        sheet(item: payload) { payload in
            ShareSheet(items: payload.items).presentationDetents([.medium, .large])
        }
        #else
        background(SharingAnchor(payload: payload))
        #endif
    }
}

#if os(iOS)
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
#else
/// An invisible view the Mac share menu opens from.
private struct SharingAnchor: NSViewRepresentable {
    @Binding var payload: SharePayload?

    func makeNSView(context: Context) -> NSView { NSView() }

    func updateNSView(_ view: NSView, context: Context) {
        guard let items = payload?.items else { return }
        DispatchQueue.main.async {
            let picker = NSSharingServicePicker(items: items)
            picker.show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
            payload = nil
        }
    }
}
#endif
