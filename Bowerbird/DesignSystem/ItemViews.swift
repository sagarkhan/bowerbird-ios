import SwiftUI

/// Square preview for an item: its thumbnail, or its kind on a soft tile.
struct ItemThumbnail: View {
    let item: Item
    var size: CGFloat = 48
    var radius: CGFloat = 12
    @Environment(AppSettings.self) private var settings

    var body: some View {
        let masked = item.isMasked(in: settings)
        ZStack {
            if !masked, let image = ThumbnailCache.image(for: item) {
                Image(platformImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Palette.card2
                Image(systemName: masked ? "lock.fill" : item.kind.symbol)
                    .font(.system(size: size * 0.38, weight: .semibold))
                    .foregroundStyle(Palette.secondary)
            }
            if item.kind == .video, !masked {
                Image(systemName: "play.fill")
                    .font(.system(size: size * 0.22))
                    .foregroundStyle(.white)
                    .padding(size * 0.1)
                    .background(.black.opacity(0.45), in: Circle())
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .accessibilityHidden(true)
    }
}

struct ItemRow: View {
    let item: Item
    var snippet: String? = nil
    var terms: [String] = []
    /// Shows which collection it's in, for search results.
    var showsCollection = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ItemThumbnail(item: item, size: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.displayTitle)
                    .font(.headline)
                    .foregroundStyle(Palette.text)
                    .lineLimit(2, accessibility: nil)
                Text(item.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Palette.secondary)
                if showsCollection { collectionTag }
                if let snippet, !snippet.isEmpty {
                    HighlightedText(text: snippet, terms: terms)
                        .font(.footnote)
                        .foregroundStyle(Palette.secondary)
                        .lineLimit(3)
                        .padding(.top, 2)
                }
                if let reminder = item.activeReminders.first {
                    // HStack, not Label: List rows give a Label's icon a wide column.
                    HStack(spacing: 4) {
                        Image(systemName: "bell.fill").imageScale(.small)
                        Text(reminder.shortLine)
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.time)
                    .accessibilityElement(children: .combine)
                }
            }
            Spacer(minLength: 0)
            if item.isSensitive {
                Image(systemName: "lock.fill")
                    .foregroundStyle(Palette.secondary)
                    .accessibilityLabel("Hidden behind \(AppLock.biometryName)")
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// The collection's glyph and name in its colour. Archived items say so
    /// plainly, with the date they expired when there is one.
    @ViewBuilder
    private var collectionTag: some View {
        if item.isArchived {
            HStack(spacing: 4) {
                Image(systemName: "archivebox.fill").imageScale(.small)
                if let expired = Archiver.expiredDate(of: item) {
                    Text("Archived · expired \(expired.formatted(.dateTime.day().month(.abbreviated).year()))")
                } else {
                    Text("Archived")
                }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(Palette.time)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Palette.time.opacity(0.12), in: Capsule())
            .accessibilityElement(children: .combine)
        } else if let collection = item.collection {
            HStack(spacing: 4) {
                Image(systemName: collection.glyph).imageScale(.small)
                Text(collection.name)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(collection.hue.strong)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(collection.hue.soft, in: Capsule())
            .accessibilityElement(children: .combine)
            .accessibilityLabel("In \(collection.name)")
        }
    }
}

/// Grid tile for Home and Library.
struct ItemTile: View {
    let item: Item

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geo in
                ItemThumbnail(item: item, size: geo.size.width, radius: 16)
            }
            .aspectRatio(1, contentMode: .fit)
            Text(item.displayTitle)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.text)
                .lineLimit(1, accessibility: 3)
            Text(item.kind.label)
                .font(.caption)
                .foregroundStyle(Palette.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
