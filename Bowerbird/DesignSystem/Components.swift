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
