import SwiftUI

// Cards for recent saves: each kind looks like what it is, and nothing is a
// grey square. A photo or link shows its picture; a note shows its words;
// anything without a picture gets its collection's colour and a symbol.

/// Decoded thumbnails, so scrolling doesn't decode the same image twice.
@MainActor
enum ThumbnailCache {
    private static let cache = NSCache<NSString, PlatformImage>()

    static func image(for item: Item) -> PlatformImage? {
        guard let data = item.thumbnailData else { return nil }
        let key = "\(item.id.uuidString)-\(data.count)" as NSString
        if let image = cache.object(forKey: key) { return image }
        guard let image = PlatformImage(data: data) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }
}

extension Item {
    /// The colour family this item is drawn in: its collection's, else one per kind.
    var hue: CollectionHue {
        if let collection { return collection.hue }
        if let preset = CollectionPreset.named(suggestedCollection) { return preset.hue }
        switch kind {
        case .note: return .amber
        case .link: return .sky
        case .photo: return .green
        case .document: return .blue
        case .video: return .vermilion
        case .audio: return .plum
        case .file: return .slate
        }
    }

    /// Hidden behind Face ID or Touch ID and the person wants hidden items
    /// kept out of sight: show its kind, never its picture or words. Every
    /// surface that previews an item goes through this one check.
    @MainActor func isMasked(in settings: AppSettings) -> Bool {
        isSensitive && settings.hideSensitive
    }

    var isVideoLike: Bool {
        kind == .video || ["YouTube", "TikTok", "Vimeo", "Instagram"].contains(siteName)
    }

    /// "now", "12m", "3h", "Mon", "6 Dec".
    var savedAgo: String {
        let seconds = Date().timeIntervalSince(createdAt)
        if seconds < 60 { return "now" }
        if seconds < 3600 { return "\(Int(seconds / 60))m" }
        if Calendar.current.isDateInToday(createdAt) { return "\(Int(seconds / 3600))h" }
        if seconds < 6 * 86_400 { return createdAt.formatted(.dateTime.weekday(.abbreviated)) }
        return createdAt.formatted(.dateTime.day().month(.abbreviated))
    }
}

struct SaveCard: View {
    let item: Item
    @Environment(AppSettings.self) private var settings

    private var hidden: Bool { item.isMasked(in: settings) }

    var body: some View {
        let image = hidden ? nil : ThumbnailCache.image(for: item)
        VStack(alignment: .leading, spacing: 0) {
            if hidden {
                symbolTile(symbol: "lock.fill", label: nil)
                caption(title: "Hidden item", detail: item.collection?.name ?? item.kind.label)
            } else if let image {
                picture(image)
                caption(title: item.displayTitle, detail: detail)
            } else if item.kind == .note {
                noteBody
            } else {
                symbolTile(symbol: item.kind.symbol, label: item.siteName.isEmpty ? nil : item.siteName)
                caption(title: item.displayTitle, detail: detail)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(item.kind == .note && image == nil && !hidden ? item.hue.soft : Palette.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(hidden ? "Hidden item" : "\(item.displayTitle), \(item.kind.label), saved \(item.savedAgo)")
    }

    private var detail: String {
        [item.siteName.isEmpty ? item.kind.label : item.siteName, item.savedAgo].joined(separator: " · ")
    }

    private func picture(_ image: PlatformImage) -> some View {
        // Keep very tall or very wide pictures from taking over the grid.
        let ratio = min(max(image.size.width / max(image.size.height, 1), 0.75), 1.8)
        return Color.clear
            .aspectRatio(ratio, contentMode: .fit)
            .overlay {
                Image(platformImage: image).resizable().scaledToFill()
            }
            .clipped()
            .overlay {
                if item.isVideoLike {
                    Image(systemName: "play.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(11)
                        .background(.black.opacity(0.45), in: Circle())
                }
            }
            .overlay(alignment: .bottomLeading) { reminderPill }
    }

    private func symbolTile(symbol: String, label: String?) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 28, weight: .semibold))
            if let label {
                Text(label).font(.caption.weight(.semibold)).lineLimit(1)
            }
        }
        .foregroundStyle(item.hue.strong)
        .frame(maxWidth: .infinity, minHeight: 96)
        .background(
            LinearGradient(colors: [item.hue.soft, item.hue.soft.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .overlay(alignment: .bottomLeading) { reminderPill }
    }

    private var noteBody: some View {
        let body = item.note.trimmingCharacters(in: .whitespacesAndNewlines)
        return VStack(alignment: .leading, spacing: 6) {
            Text(item.displayTitle)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Palette.text)
                .lineLimit(2, accessibility: nil)
            if !body.isEmpty, body != item.displayTitle {
                Text(body)
                    .font(.footnote)
                    .foregroundStyle(Palette.text.opacity(0.8))
                    .lineLimit(6)
            }
            Text(item.savedAgo)
                .font(.caption)
                .foregroundStyle(Palette.secondary)
            if let reminder = item.activeReminders.first { pill(for: reminder) }
        }
        .padding(12)
    }

    private func caption(title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.text)
                .lineLimit(2, accessibility: nil)
            Text(detail)
                .font(.caption)
                .foregroundStyle(Palette.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
    }

    @ViewBuilder
    private var reminderPill: some View {
        if let reminder = item.activeReminders.first {
            pill(for: reminder).padding(8)
        }
    }

    private func pill(for reminder: Reminder) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "bell.fill").imageScale(.small)
            Text(reminder.shortLine)
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(Palette.time)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.regularMaterial, in: Capsule())
    }
}

/// A square tile for the pinned row.
struct PinnedTile: View {
    let item: Item
    @Environment(AppSettings.self) private var settings

    var body: some View {
        let hidden = item.isMasked(in: settings)
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                if !hidden, let image = ThumbnailCache.image(for: item) {
                    Image(platformImage: image).resizable().scaledToFill()
                } else {
                    item.hue.soft
                    Image(systemName: hidden ? "lock.fill" : item.kind.symbol)
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(item.hue.strong)
                }
            }
            .frame(width: 112, height: 112)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            Text(hidden ? "Hidden item" : item.displayTitle)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Palette.text)
                .lineLimit(1)
                .frame(width: 112, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Places each card in the shortest column, like a pinboard.
struct MasonryLayout: Layout {
    var columns: Int
    var spacing: CGFloat = 10

    private func columnWidth(_ width: CGFloat) -> CGFloat {
        (width - spacing * CGFloat(columns - 1)) / CGFloat(columns)
    }

    private func positions(width: CGFloat, subviews: Subviews) -> (points: [CGPoint], height: CGFloat) {
        let w = columnWidth(width)
        var heights = Array(repeating: CGFloat(0), count: max(columns, 1))
        var points: [CGPoint] = []
        for subview in subviews {
            let column = heights.indices.min { heights[$0] < heights[$1] } ?? 0
            points.append(CGPoint(x: CGFloat(column) * (w + spacing), y: heights[column]))
            heights[column] += subview.sizeThatFits(ProposedViewSize(width: w, height: nil)).height + spacing
        }
        return (points, max((heights.max() ?? 0) - spacing, 0))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 360
        return CGSize(width: width, height: positions(width: width, subviews: subviews).height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let w = columnWidth(bounds.width)
        let placed = positions(width: bounds.width, subviews: subviews).points
        for (subview, point) in zip(subviews, placed) {
            subview.place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y),
                          proposal: ProposedViewSize(width: w, height: nil))
        }
    }
}
