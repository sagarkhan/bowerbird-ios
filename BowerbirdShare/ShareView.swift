import SwiftUI

struct ShareView: View {
    @Bindable var model: ShareModel
    @FocusState private var noteFocused: Bool

    var body: some View {
        VStack {
            Spacer()
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Button("Cancel") { model.cancel() }
                        .foregroundStyle(Palette.secondary)
                    Spacer()
                    Text("Save to Bowerbird").font(.headline)
                    Spacer()
                    Button("Cancel") {}.hidden()
                }

                switch model.phase {
                case .loading:
                    HStack { Spacer(); ProgressView(); Spacer() }.frame(height: 90)
                case .failed:
                    Text("Bowerbird can't save this item. Try sharing it as a file or a link.")
                        .foregroundStyle(Palette.secondary)
                        .frame(maxWidth: .infinity, minHeight: 90)
                case .ready, .saving, .saved:
                    content
                }
            }
            .padding(18)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .shadow(color: .black.opacity(0.18), radius: 24, y: 10)
            .padding(12)
            .frame(maxWidth: 520)
        }
        .frame(maxWidth: .infinity)
        .tint(Palette.tint)
    }

    @ViewBuilder
    private var content: some View {
        HStack(spacing: 12) {
            Group {
                if let preview = model.preview {
                    Image(uiImage: preview).resizable().scaledToFill()
                } else {
                    Image(systemName: "tray.and.arrow.down").font(.title2).foregroundStyle(Palette.tint)
                }
            }
            .frame(width: 60, height: 60)
            .background(Palette.card2)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(model.title.isEmpty ? "Your share" : model.title).font(.headline).lineLimit(2)
                Text(model.summary).font(.subheadline).foregroundStyle(Palette.secondary)
            }
        }

        TextField("Add a note (optional)", text: $model.note, axis: .vertical)
            .lineLimit(1...4)
            .focused($noteFocused)
            .padding(12)
            .background(Palette.card2, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

        Text("Read on your device and placed in your Inbox. Find it later by asking.")
            .font(.footnote)
            .foregroundStyle(Palette.secondary)

        Button {
            model.save()
        } label: {
            HStack(spacing: 8) {
                if model.phase == .saved {
                    Image(systemName: "checkmark")
                    Text("Saved")
                } else {
                    Text("Save")
                }
            }
            .font(.headline)
            .foregroundStyle(Palette.onTint)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Palette.tint, in: Capsule())
        }
        .disabled(model.phase != .ready)
        .sensoryFeedback(.success, trigger: model.phase == .saved)
    }
}
