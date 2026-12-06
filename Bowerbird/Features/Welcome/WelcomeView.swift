import SwiftUI

/// First launch: what Bowerbird is, what it can do, why it's named after a
/// bird that keeps treasures, then the person's name (required) and photo
/// (optional). Opened again from Settings, it skips the name step.
struct WelcomeView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0
    @State private var name = ""
    @State private var photo: Data?
    /// Decided once, so typing a name doesn't remove the page being typed on.
    @State private var asksProfile = false

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var lastPage: Int { asksProfile ? 4 : 3 }
    private var onProfilePage: Bool { asksProfile && page == 4 }

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                introPage.tag(0)
                featuresPage.tag(1)
                birdPage.tag(2)
                privacyPage.tag(3)
                if asksProfile { profilePage.tag(4) }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))

            Button(buttonTitle, action: next)
                .buttonStyle(.primary)
                .disabled(onProfilePage && trimmedName.isEmpty)
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
                .frame(maxWidth: 480)
        }
        .background(Palette.ground)
        .onAppear {
            asksProfile = settings.needsProfile
            name = settings.profileName
            photo = settings.profilePhoto
            // Someone who has seen the pages before only needs the last step.
            if asksProfile && settings.hasSeenWelcome { page = 4 }
        }
    }

    private var buttonTitle: String {
        if page < lastPage { return "Next" }
        if asksProfile { return "Start using Bowerbird" }
        return settings.hasSeenWelcome ? "Done" : "Start saving"
    }

    private func next() {
        if page < lastPage {
            withAnimation { page += 1 }
            return
        }
        if asksProfile {
            guard !trimmedName.isEmpty else { return }
            settings.profileName = trimmedName
            settings.profilePhoto = photo
        }
        settings.hasSeenWelcome = true
        dismiss()
    }

    // MARK: Pages

    private var introPage: some View {
        pageView(symbol: nil,
                 title: "Bowerbird",
                 lead: "Keep anything. Find it by asking.",
                 body: "A private vault for the things you want to keep: photos, documents, links and notes. No folders to set up; just save, and ask when you need it.")
    }

    private var featuresPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("What you can do")
                    .font(.largeTitle.weight(.bold))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.bottom, 4)
                feature("square.and.arrow.up", "Save from any app",
                        "Share photos, links, PDFs and notes from any app, or add them here.")
                feature("text.magnifyingglass", "Ask in plain words",
                        "\u{201C}Where's my passport?\u{201D} Answers show the items they came from.")
                feature("bell.badge", "Never miss a date",
                        "Return-by, warranty and renewal dates become reminders you confirm.")
                feature("square.grid.2x2", "Sorted for you",
                        "Titles and collections are suggested, so there's nothing to file.")
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 40)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var birdPage: some View {
        pageView(symbol: "sparkle",
                 title: "Why Bowerbird?",
                 lead: "A bird that collects treasures.",
                 body: "The bowerbird gathers small things it values, a blue feather, a shell, a bottle cap, and keeps them in its bower, where it can always find them. This app is your bower: everything you want to keep, in one place, ready when you ask.")
    }

    private var privacyPage: some View {
        pageView(symbol: "lock.shield",
                 title: "Private by design",
                 lead: "And free.",
                 body: "Text is read on this device. Your vault syncs only through your own iCloud. There are no servers of ours, no tracking, no ads and no subscriptions.")
    }

    private var profilePage: some View {
        ScrollView {
            VStack(spacing: 22) {
                VStack(spacing: 8) {
                    Text("What should we call you?")
                        .font(.title.weight(.bold))
                        .multilineTextAlignment(.center)
                    Text("Your name is needed; a photo is up to you. Both stay on this device.")
                        .font(.body)
                        .foregroundStyle(Palette.secondary)
                        .multilineTextAlignment(.center)
                }
                ProfileFields(name: $name, photo: $photo) { next() }
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 40)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
    }

    private func feature(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Palette.tint)
                .frame(width: 48, height: 48)
                .background(Palette.tintSoft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(Palette.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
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
                Image(AppIconManager.current.previewImage)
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
