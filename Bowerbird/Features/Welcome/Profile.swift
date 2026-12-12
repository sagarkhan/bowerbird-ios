#if os(iOS)
import ImagePlayground
import PhotosUI
import SwiftUI
import UIKit

// The person's name and picture: asked for once in the welcome, shown in
// the Home sidebar, changed in Settings. Kept on this device only.

/// A round picture, or initials when there's no picture.
struct ProfileAvatar: View {
    let name: String
    let photo: Data?
    var size: CGFloat = 40

    var body: some View {
        Group {
            if let photo, let image = UIImage(data: photo) {
                // An emoji is see-through; the soft fill shows behind it.
                Image(uiImage: image).resizable().scaledToFill()
                    .background(Palette.tintSoft)
            } else if !initials.isEmpty {
                Text(initials)
                    .font(.system(size: size * 0.4, weight: .semibold, design: .rounded))
                    .foregroundStyle(Palette.tintSoftText)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Palette.tintSoft)
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: size * 0.45))
                    .foregroundStyle(Palette.tintSoftText)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Palette.tintSoft)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }

    private var initials: String {
        name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
    }
}

/// Picture and name fields, shared by the welcome and the editor.
struct ProfileFields: View {
    @Binding var name: String
    @Binding var photo: Data?
    var onSubmit: () -> Void = {}

    @State private var pick: PhotosPickerItem?
    @State private var makingEmoji = false
    @FocusState private var nameFocused: Bool

    /// Image Playground can make emoji from iOS 18.4, on devices with
    /// Apple Intelligence turned on.
    private var canMakeEmoji: Bool {
        guard #available(iOS 18.4, *) else { return false }
        return ImagePlaygroundViewController.isAvailable
    }

    var body: some View {
        VStack(spacing: 20) {
            PhotosPicker(selection: $pick, matching: .images) {
                ProfileAvatar(name: name, photo: photo, size: 104)
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: photo == nil ? "camera.fill" : "pencil")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Palette.onTint)
                            .frame(width: 32, height: 32)
                            .background(Palette.tint, in: Circle())
                            .overlay(Circle().stroke(Palette.ground, lineWidth: 3))
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(photo == nil ? "Add a photo (optional)" : "Change photo")

            if canMakeEmoji || photo != nil {
                HStack(spacing: 18) {
                    if canMakeEmoji {
                        Button { makingEmoji = true } label: {
                            Label("Make an emoji", systemImage: "apple.image.playground")
                        }
                        .accessibilityHint("Creates a picture from your name with Image Playground")
                    }
                    if photo != nil {
                        Button("Remove photo", role: .destructive) { photo = nil }
                    }
                }
                .font(.subheadline.weight(.semibold))
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Your name").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.secondary)
                TextField("Name", text: $name)
                    .font(.title3)
                    .textContentType(.givenName)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.done)
                    .focused($nameFocused)
                    .onSubmit(onSubmit)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 52)
                    .background(Palette.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .modifier(EmojiPlayground(isPresented: $makingEmoji, name: name) { url in
            if let data = try? Data(contentsOf: url), let small = Self.emojiData(from: data) {
                photo = small
            }
        })
        .onChange(of: pick) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let small = Self.avatarData(from: data) {
                    photo = small
                }
                pick = nil
            }
        }
    }

    /// An emoji kept see-through as a PNG, fitted inside a 320 pixel square
    /// with a little room round it so the circle doesn't cut it.
    static func emojiData(from data: Data) -> Data? {
        guard let image = UIImage(data: data), image.size.width > 0, image.size.height > 0 else { return nil }
        let side: CGFloat = 320
        let scale = side * 0.84 / max(image.size.width, image.size.height)
        let drawn = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let square = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            image.draw(in: CGRect(x: (side - drawn.width) / 2, y: (side - drawn.height) / 2,
                                  width: drawn.width, height: drawn.height))
        }
        return square.pngData()
    }

    /// A centred square, 320 pixels across, so it stays small in settings.
    static func avatarData(from data: Data) -> Data? {
        guard let image = UIImage(data: data), image.size.width > 0, image.size.height > 0 else { return nil }
        let side: CGFloat = 320
        let scale = side / min(image.size.width, image.size.height)
        let drawn = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let square = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            image.draw(in: CGRect(x: (side - drawn.width) / 2, y: (side - drawn.height) / 2,
                                  width: drawn.width, height: drawn.height))
        }
        return square.jpegData(compressionQuality: 0.8)
    }
}

/// Opens Image Playground in its emoji style, starting from the person's
/// first name. Made on this device by Apple Intelligence.
private struct EmojiPlayground: ViewModifier {
    @Binding var isPresented: Bool
    let name: String
    let onCreate: (URL) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.4, *) {
            let first = Greeting.firstName(name.trimmingCharacters(in: .whitespaces))
            content
                .imagePlaygroundSheet(isPresented: $isPresented,
                                      concepts: first.isEmpty ? [] : [.text(first)],
                                      onCompletion: onCreate)
                .imagePlaygroundGenerationStyle(.emoji, in: [.emoji, .animation, .illustration, .sketch])
        } else {
            content
        }
    }
}

/// Change the name or picture later, from Settings or the sidebar.
struct ProfileEditor: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var photo: Data?

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            ScrollView {
                ProfileFields(name: $name, photo: $photo) { if !trimmed.isEmpty { save() } }
                    .padding(24)
                    .frame(maxWidth: 480)
                    .frame(maxWidth: .infinity)
                Text("Your name and photo stay on this device.")
                    .font(.footnote)
                    .foregroundStyle(Palette.secondary)
            }
            .background(Palette.ground)
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(trimmed.isEmpty)
                }
            }
            .onAppear {
                name = settings.profileName
                photo = settings.profilePhoto
            }
        }
    }

    private func save() {
        settings.profileName = trimmed
        settings.profilePhoto = photo
        dismiss()
    }
}

enum Greeting {
    /// "Good morning", "Good afternoon" or "Good evening".
    static func now(_ date: Date = .now) -> String {
        switch Calendar.current.component(.hour, from: date) {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        default: return "Good evening"
        }
    }

    static func firstName(_ name: String) -> String {
        name.split(separator: " ").first.map(String.init) ?? name
    }
}
#endif
