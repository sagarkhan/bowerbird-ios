import SwiftUI

struct ShareView: View {
    @Bindable var model: ShareModel
    @FocusState private var noteFocused: Bool

    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        Group {
            if model.inSheet || sizeClass == .regular {
                // Unfolded iPhone Duo and iPad show extensions as a sheet already:
                // fill it rather than float a card inside it.
                panel
                    .padding(24)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .background(Palette.card.ignoresSafeArea())
            } else {
                VStack {
                    Spacer()
                    panel
                        .padding(18)
                        .background(Palette.card, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .shadow(color: .black.opacity(0.18), radius: 24, y: 10)
                        .padding(12)
                        .frame(maxWidth: 520)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .tint(Palette.tint)
    }

    private var panel: some View {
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
                VStack(alignment: .leading, spacing: 8) {
                    Text("Bowerbird can't read what this app shared. Try Copy Link, then paste it in Bowerbird.")
                        .foregroundStyle(Palette.secondary)
                    if !model.offeredTypes.isEmpty {
                        // Tells us what to support next.
                        Text("Shared as: " + model.offeredTypes.joined(separator: ", "))
                            .font(.caption2.monospaced())
                            .foregroundStyle(Palette.secondary)
                            .textSelection(.enabled)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 90, alignment: .leading)
            case .ready, .saving, .saved:
                content
            }
        }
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
                if !model.detail.isEmpty {
                    Text(model.detail).font(.footnote).foregroundStyle(Palette.secondary).lineLimit(2)
                }
                Text(model.summary).font(.subheadline).foregroundStyle(Palette.secondary).lineLimit(1)
            }
            .animation(.default, value: model.title)
        }

        if !model.quickSave {
            TextField("Add a note (optional)", text: $model.note, axis: .vertical)
                .lineLimit(1...8)
                .focused($noteFocused)
                .padding(12)
                .background(Palette.card2, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            if model.drafting {
                Label("Reading it on this iPhone…", systemImage: "sparkles")
                    .font(.footnote)
                    .foregroundStyle(Palette.secondary)
                    .symbolEffect(.pulse)
                    .accessibilityLabel("Apple Intelligence is reading what you shared")
            } else if !model.draftedNote.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                        Text("Read on this iPhone")
                        Spacer(minLength: 4)
                        Button("Remove") { model.clearDraft() }
                            .fontWeight(.semibold)
                            .foregroundStyle(Palette.tint)
                    }
                    .font(.footnote)
                    .foregroundStyle(Palette.ai)
                    Text(model.draftedNote)
                        .font(.subheadline)
                        .foregroundStyle(Palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Palette.card2, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .accessibilityElement(children: .contain)
            } else {
                Text("Read on your device and placed in your Inbox. Find it later by asking.")
                    .font(.footnote)
                    .foregroundStyle(Palette.secondary)
            }
        }

        Button {
            model.save()
        } label: {
            HStack(spacing: 8) {
                if model.phase == .saved {
                    Image(systemName: "checkmark")
                    Text("Saved")
                } else if model.phase == .saving {
                    ProgressView().tint(Palette.onTint)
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
