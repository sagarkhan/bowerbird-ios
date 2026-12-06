import SwiftUI

/// Square preview for an item: its thumbnail, or its kind on a soft tile.
struct ItemThumbnail: View {
    let item: Item
    var size: CGFloat = 48
    var radius: CGFloat = 12

    var body: some View {
        ZStack {
            if let data = item.thumbnailData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Palette.card2
                Image(systemName: item.kind.symbol)
                    .font(.system(size: size * 0.38, weight: .semibold))
                    .foregroundStyle(Palette.secondary)
            }
            if item.kind == .video {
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

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ItemThumbnail(item: item, size: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.displayTitle)
                    .font(.headline)
                    .foregroundStyle(Palette.text)
                    .lineLimit(2)
                Text(item.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Palette.secondary)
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
                        Text("\(reminder.eventLabel) \((reminder.eventDate ?? reminder.dueDate).formatted(.dateTime.day().month(.abbreviated)))")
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
                    .accessibilityLabel("Hidden behind Face ID")
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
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
                .lineLimit(1)
            Text(item.kind.label)
                .font(.caption)
                .foregroundStyle(Palette.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
