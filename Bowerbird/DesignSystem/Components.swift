import SwiftUI

// MARK: - Surfaces

struct CardModifier: ViewModifier {
    var padding: CGFloat = 16
    var fill: Color = Palette.card
    var radius: CGFloat = 22

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(fill, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

extension View {
    func card(padding: CGFloat = 16, fill: Color = Palette.card, radius: CGFloat = 22) -> some View {
        modifier(CardModifier(padding: padding, fill: fill, radius: radius))
    }

    /// Liquid Glass on iOS 26 and later, a material elsewhere. Glass is for
    /// floating controls only; content stays solid.
    @ViewBuilder
    func glassCapsule() -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular.interactive(), in: .capsule)
        } else {
            self.background(.ultraThinMaterial, in: Capsule())
        }
    }
}

// MARK: - Large text

/// A line limit that opens up at accessibility text sizes, so names wrap in
/// full instead of shrinking to "Wirel…". `nil` means no limit.
private struct AccessibleLineLimit: ViewModifier {
    let normal: Int
    let large: Int?
    @Environment(\.dynamicTypeSize) private var typeSize

    func body(content: Content) -> some View {
        content.lineLimit(typeSize.isAccessibilitySize ? large : normal)
    }
}

extension View {
    func lineLimit(_ normal: Int, accessibility large: Int?) -> some View {
        modifier(AccessibleLineLimit(normal: normal, large: large))
    }
}

// MARK: - Readable width

/// Keeps a list, form or scroll view to a comfortable column on wide screens
/// (iPad, unfolded Duo, phone landscape) and centres it. Narrow screens keep
/// their usual margins. When the column is centred, a screen's own title can
/// go inline so it is centred too, instead of sitting at the far left edge.
///
/// Caps the frame rather than using content margins: inside a split view's
/// detail column, forms and lists report a safe-area inset for the sidebar
/// and treat margins differently from scroll views, so margins can't centre
/// both reliably.
private struct ReadableWidth: ViewModifier {
    let maxWidth: CGFloat
    let titleScreen: Bool
    let forceInline: Bool
    @State private var centred = false

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: maxWidth)
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: Bool.self) { proxy in
                // A list keeps about 20pt of its own margin either side.
                proxy.size.width > maxWidth + 40
            } action: { centred = $0 }
            .modifier(TitleMode(apply: titleScreen, inline: forceInline || centred))
    }
}

private struct TitleMode: ViewModifier {
    let apply: Bool
    let inline: Bool

    func body(content: Content) -> some View {
        if apply {
            content.navigationBarTitleDisplayMode(inline ? .inline : .automatic)
        } else {
            content
        }
    }
}

extension View {
    /// Caps the scrolling content at `maxWidth`, centred. Pass
    /// `titleScreen: true` on a tab's root screen so its large title goes
    /// inline while centred; `forceInline` keeps it inline regardless (for
    /// example while selecting).
    func readableWidth(_ maxWidth: CGFloat = ColumnWidth.readable, titleScreen: Bool = false,
                       forceInline: Bool = false) -> some View {
        modifier(ReadableWidth(maxWidth: maxWidth, titleScreen: titleScreen, forceInline: forceInline))
    }
}

extension View {
    /// Lets a horizontal scroll row run to the edges of its column, past the
    /// parent's `margin` padding, while its first and last items still line
    /// up with the content around it. Cards slide under the screen edge
    /// instead of being cut off by an invisible line inside it.
    func edgeToEdge(_ margin: CGFloat = 16) -> some View {
        contentMargins(.horizontal, margin, for: .scrollContent)
            .padding(.horizontal, -margin)
    }
}

enum ColumnWidth {
    /// Lists, forms and reading screens.
    static let readable: CGFloat = 760
    /// Grids that earn more columns (Library).
    static let wide: CGFloat = 1100
}

// MARK: - Buttons

/// The one tinted action on a screen.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Palette.onTint)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Palette.tint.opacity(isEnabled ? 1 : 0.4), in: Capsule())
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Palette.text)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .background(Palette.card2, in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

extension ButtonStyle where Self == SecondaryButtonStyle {
    static var secondary: SecondaryButtonStyle { SecondaryButtonStyle() }
}

// MARK: - Small pieces

struct SectionTitle: View {
    let text: String
    var trailing: String? = nil

    init(_ text: String, trailing: String? = nil) {
        self.text = text
        self.trailing = trailing
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text).font(.title3.weight(.bold))
            Spacer()
            if let trailing {
                Text(trailing).font(.subheadline).foregroundStyle(Palette.secondary)
            }
        }
        .accessibilityAddTraits(.isHeader)
    }
}

struct Chip: View {
    let text: String
    var symbol: String? = nil
    var fill: Color = Palette.card
    var foreground: Color = Palette.text

    var body: some View {
        HStack(spacing: 5) {
            if let symbol { Image(systemName: symbol).imageScale(.small) }
            Text(text)
        }
        .font(.subheadline.weight(.medium))
        .foregroundStyle(foreground)
        .padding(.horizontal, 12)
        .frame(minHeight: 34)
        .background(fill, in: Capsule())
        .overlay(Capsule().strokeBorder(Palette.separator, lineWidth: fill == Palette.card ? 1 : 0))
    }
}

/// Shown on every AI answer and reading: the work happened on this device.
struct OnDeviceBadge: View {
    var body: some View {
        Label("On-device", systemImage: "lock.shield")
            .font(.caption.weight(.semibold))
            .foregroundStyle(Palette.aiMark)
            .labelStyle(.titleAndIcon)
    }
}

struct CollectionBadge: View {
    let hue: CollectionHue
    let glyph: String
    var size: CGFloat = 36

    var body: some View {
        Image(systemName: glyph)
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(hue.strong)
            .frame(width: size, height: size)
            .background(hue.soft, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            .accessibilityHidden(true)
    }
}

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(Palette.tint)
            Text(title).font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Palette.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
    }
}

/// Highlights the matched words in a snippet, in AI violet.
struct HighlightedText: View {
    let text: String
    let terms: [String]

    var body: some View {
        Text(attributed)
    }

    private var attributed: AttributedString {
        var result = AttributedString(text)
        let lower = text.lowercased()
        for term in terms where term.count > 1 {
            var searchStart = lower.startIndex
            while let range = lower.range(of: term, range: searchStart..<lower.endIndex) {
                if let lo = AttributedString.Index(range.lowerBound, within: result),
                   let hi = AttributedString.Index(range.upperBound, within: result) {
                    result[lo..<hi].foregroundColor = Palette.aiMark
                    result[lo..<hi].backgroundColor = Palette.aiSoft
                    result[lo..<hi].font = .body.weight(.semibold)
                }
                searchStart = range.upperBound
            }
        }
        return result
    }
}
