import SwiftUI

/// What Bowerbird is, and why it's named after a bird that keeps treasures.
struct WelcomeView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                pageOne.tag(0)
                pageTwo.tag(1)
                pageThree.tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))

            Button(page < 2 ? "Next" : "Start saving") {
                if page < 2 {
                    withAnimation { page += 1 }
                } else {
                    settings.hasSeenWelcome = true
                    dismiss()
                }
            }
            .buttonStyle(.primary)
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
            .frame(maxWidth: 480)
        }
        .background(Palette.ground)
    }

    private var pageOne: some View {
        pageView(symbol: nil,
             title: "Bowerbird",
             lead: "Keep anything. Find it by asking.",
             body: "Save photos, documents, links and notes without filing them. Later, ask in plain words: \u{201C}Where's my passport?\u{201D} or \u{201C}When does the warranty end?\u{201D}")
    }

    private var pageTwo: some View {
        pageView(symbol: "sparkle",
             title: "Why Bowerbird?",
             lead: "A bird that collects treasures.",
             body: "The bowerbird gathers small things it values, a blue feather, a shell, a bottle cap, and keeps them in its bower, where it can always find them. This app is your bower: everything you want to keep, in one place, ready when you ask.")
    }

    private var pageThree: some View {
        pageView(symbol: "lock.shield",
             title: "Built the same way",
             lead: "Private by design, and free.",
             body: "Text is read on this device. Your vault syncs only through your own iCloud. There are no servers of ours, no tracking, no ads and no subscriptions.")
    }

    private func pageView(symbol: String?, title: String, lead: String, body: String) -> some View {
        VStack(spacing: 18) {
            Spacer()
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 46, weight: .semibold))
                    .foregroundStyle(Palette.tint)
                    .frame(width: 96, height: 96)
                    .background(Palette.tintSoft, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            } else {
                Image("IconPreview-Teal")
                    .resizable()
                    .frame(width: 96, height: 96)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .shadow(color: .black.opacity(0.15), radius: 12, y: 8)
            }
            Text(title).font(.largeTitle.weight(.bold))
            Text(lead).font(.title3.weight(.semibold)).foregroundStyle(Palette.tint)
            Text(body)
                .font(.body)
                .foregroundStyle(Palette.secondary)
                .multilineTextAlignment(.center)
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: 560)
        .accessibilityElement(children: .combine)
    }
}
