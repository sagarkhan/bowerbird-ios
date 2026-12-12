import PhotosUI
import SwiftData
import SwiftUI
#if os(iOS)
import VisionKit
#endif

/// "New save": every way in, from one button. Saving is instant; reading
/// happens in the background and new saves land in the Inbox.
#if os(iOS)
struct CaptureButton: View {
    enum Style { case toolbar, prominent }
    var style: Style = .toolbar

    @Environment(\.modelContext) private var context
    @Environment(Processor.self) private var processor

    @State private var sheet: Sheet?
    @State private var showPhotos = false
    @State private var showFiles = false
    @State private var photoSelection: [PhotosPickerItem] = []
    @State private var toast: String?

    enum Sheet: String, Identifiable {
        case scan, camera, note, link
        var id: String { rawValue }
    }

    var body: some View {
        Menu {
            if VNDocumentCameraViewController.isSupported {
                Button("Scan document", systemImage: "doc.viewfinder") { sheet = .scan }
            }
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button("Take photo", systemImage: "camera") { sheet = .camera }
            }
            Button("Photos and videos", systemImage: "photo.on.rectangle") { showPhotos = true }
            Button("Files", systemImage: "folder") { showFiles = true }
            Divider()
            Button("Paste", systemImage: "doc.on.clipboard") { paste() }
            Button("Link", systemImage: "link") { sheet = .link }
            Button("Note", systemImage: "square.and.pencil") { sheet = .note }
        } label: {
            switch style {
            case .toolbar:
                Label("New save", systemImage: "plus")
            case .prominent:
                Label("New save", systemImage: "plus")
                    .font(.headline)
                    .foregroundStyle(Palette.onTint)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(Palette.tint, in: Capsule())
            }
        }
        .accessibilityLabel("New save")
        .photosPicker(isPresented: $showPhotos, selection: $photoSelection, maxSelectionCount: 20,
                      matching: .any(of: [.images, .videos, .screenshots]))
        .fileImporter(isPresented: $showFiles, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else { return }
            let saved = urls.compactMap { Importer.file(at: $0, in: context) }.count
            finish(saved)
        }
        .onChange(of: photoSelection) { _, selection in
            guard !selection.isEmpty else { return }
            Task {
                let saved = await Importer.photos(selection, in: context)
                photoSelection = []
                finish(saved)
            }
        }
        .sheet(item: $sheet) { which in
            switch which {
            case .scan:
                DocumentScanner { pages in
                    sheet = nil
                    finish(Importer.scan(pages, in: context) == nil ? 0 : 1)
                }
                .ignoresSafeArea()
            case .camera:
                CameraPicker { image in
                    sheet = nil
                    finish(Importer.camera(image, in: context) == nil ? 0 : 1)
                }
                .ignoresSafeArea()
            case .note:
                NoteComposer { finish(1) }
            case .link:
                LinkComposer { finish(1) }
            }
        }
        .sensoryFeedback(.success, trigger: toast)
        .overlay(alignment: .top) {
            if let toast {
                Text(toast)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .glassCapsule()
                    .fixedSize()
                    .offset(y: 44)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private func paste() {
        finish(Importer.pasteboard(in: context))
    }

    private func finish(_ count: Int) {
        guard count > 0 else { return }
        try? context.save()
        processor.run(in: context)
        withAnimation { toast = count == 1 ? "Saved to Inbox" : "\(count) saves in Inbox" }
        Task {
            try? await Task.sleep(for: .seconds(1.8))
            withAnimation { toast = nil }
        }
    }
}

// MARK: - Composers
#endif

struct NoteComposer: View {
    var onSave: () -> Void
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            Form {
                TextField("Title (optional)", text: $title)
                TextField("Write anything: a code, a place, an idea", text: $text, axis: .vertical)
                    .lineLimit(6...16)
                    .focused($focused)
            }
            .navigationTitle("New note")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Importer.note(text, title: title, in: context)
                        onSave()
                        dismiss()
                    }
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear { focused = true }
        }
        .presentationDetents([.medium, .large])
    }
}

struct LinkComposer: View {
    var onSave: () -> Void
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var address = ""
    @State private var note = ""
    @FocusState private var focused: Bool

    private var url: URL? {
        var text = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.contains(" ") else { return nil }
        if !text.contains("://") { text = "https://" + text }
        guard let url = URL(string: text), url.host() != nil else { return nil }
        return url
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Paste or type a link", text: $address)
                        .urlEntry()
                        .focused($focused)
                } footer: {
                    Text("Works with YouTube, Instagram, TikTok, Facebook, articles and any website. The title and preview are fetched for you.")
                }
                TextField("Why you saved it (optional)", text: $note, axis: .vertical)
            }
            .navigationTitle("Save a link")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let url { Importer.link(url, note: note, in: context) }
                        onSave()
                        dismiss()
                    }
                    .disabled(url == nil)
                }
            }
            .onAppear {
                #if os(iOS)
                let copied = UIPasteboard.general.url
                #else
                let copied = (NSPasteboard.general.readObjects(forClasses: [NSURL.self]) as? [URL])?.first
                #endif
                if let copied, address.isEmpty { address = copied.absoluteString }
                focused = true
            }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - UIKit bridges

#if os(iOS)
struct DocumentScanner: UIViewControllerRepresentable {
    var onFinish: ([UIImage]) -> Void

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let onFinish: ([UIImage]) -> Void
        init(onFinish: @escaping ([UIImage]) -> Void) { self.onFinish = onFinish }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            onFinish((0..<scan.pageCount).map { scan.imageOfPage(at: $0) })
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            onFinish([])
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            onFinish([])
        }
    }
}

struct CameraPicker: UIViewControllerRepresentable {
    var onPick: (UIImage) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onPick: (UIImage) -> Void
        init(onPick: @escaping (UIImage) -> Void) { self.onPick = onPick }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { onPick(image) }
            picker.dismiss(animated: true)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            picker.dismiss(animated: true)
        }
    }
}
#endif
