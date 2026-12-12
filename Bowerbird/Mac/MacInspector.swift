#if os(macOS)
import AppKit
import SwiftData
import SwiftUI

/// The selected save, beside the grid: what it is, its dates, the text read
/// from it, and Open and Share.
struct MacInspector: View {
    let item: Item
    /// Off only for debug snapshots, which can't draw a scroll view.
    var scrolls = true
    @Environment(AppSettings.self) private var settings
    @Environment(\.openWindow) private var openWindow
    @State private var revealed: UUID?
    @State private var sharing: SharePayload?

    private var hidden: Bool { item.isMasked(in: settings) && revealed != item.id }
    private var reminders: [Reminder] { item.activeReminders + item.suggestedReminders }

    var body: some View {
        Group {
            if scrolls {
                ScrollView { content }
            } else {
                content
            }
        }
        .background(Palette.ground)
        .sharePicker($sharing)
        .id(item.id)
    }

    private var content: some View {
            VStack(alignment: .leading, spacing: 16) {
                if hidden {
                    hiddenCard
                } else {
                    ItemPreview(item: item) { NSWorkspace.shared.open($0) }
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.displayTitle)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(Palette.text)
                        .textSelection(.enabled)
                    Text(item.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(Palette.secondary)
                }
                if let collection = item.collection {
                    collectionChip(collection)
                }
                if !reminders.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(reminders) { reminderRow($0) }
                    }
                }
                if !hidden {
                    if !item.note.isEmpty {
                        Text(item.note)
                            .font(.body)
                            .foregroundStyle(Palette.text)
                            .textSelection(.enabled)
                    }
                    if !item.extractedText.isEmpty {
                        readText
                    }
                }
                actions
            }
            .padding(16)
    }

    private var hiddenCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "lock.fill")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Palette.secondary)
            Text("Hidden")
                .font(.headline)
            Button("Show with \(AppLock.biometryName)") {
                Task {
                    if await AppLock.authenticate(reason: "Show a hidden item") { revealed = item.id }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .background(Palette.card2, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func collectionChip(_ collection: VaultCollection) -> some View {
        HStack(spacing: 6) {
            Image(systemName: collection.glyph)
                .imageScale(.small)
            Text(collection.name)
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(collection.hue.strong)
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(collection.hue.soft, in: Capsule())
    }

    private func reminderRow(_ reminder: Reminder) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: reminder.isConfirmed ? "bell.fill" : "bell")
                .accessibilityHidden(true)
            Text(reminder.shortLine)
                .fontWeight(.semibold)
            Text(reminder.relativeWhen)
            Spacer(minLength: 0)
            if !reminder.isConfirmed {
                Text("Suggested")
                    .font(.caption.weight(.semibold))
            }
        }
        .font(.subheadline)
        .foregroundStyle(Palette.time)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Palette.timeSoft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Palette.timeBorder))
        .accessibilityElement(children: .combine)
    }

    private var readText: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Text read on this Mac")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.aiMark)
                Spacer()
                OnDeviceBadge()
            }
            Text(item.extractedText)
                .font(.callout)
                .foregroundStyle(Palette.text)
                .lineLimit(10)
                .textSelection(.enabled)
        }
        .padding(12)
        .background(Palette.aiSoft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var actions: some View {
        HStack(spacing: 8) {
            Button {
                Task { await MacItemActions.open(item, settings: settings, openWindow: openWindow) }
            } label: {
                Text("Open").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.return, modifiers: [.command])
            Button {
                Task { sharing = await ItemShare.payload(for: [item], hideSensitive: settings.hideSensitive) }
            } label: {
                Text("Share").frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
        .controlSize(.large)
        .padding(.top, 4)
    }
}
#endif
