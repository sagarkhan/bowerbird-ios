#if os(iOS)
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
    @State private var keyboardUp = false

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
            // Own dots in the bottom bar: the system ones float over the
            // page and land on the name field once the keyboard is up.
            .tabViewStyle(.page(indexDisplayMode: .never))

            // Hidden while typing so the name field keeps the room.
            if !keyboardUp {
                PageDots(count: lastPage + 1, current: page)
                    .padding(.bottom, 14)
            }

            Button(buttonTitle, action: next)
                .buttonStyle(.primary)
                .disabled(onProfilePage && trimmedName.isEmpty)
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
                .frame(maxWidth: 480)
        }
        .background(Palette.ground)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            keyboardUp = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboardUp = false
        }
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
        if asksProfile { return "Let's go" }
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
                 lead: "Everything worth keeping, one question away.",
                 body: "Receipts, passports, warranties, the Wi-Fi password, that link you meant to read later. Save it in a tap, then just ask when you need it. No folders, no filing, no digging.")
    }

    private var featuresPage: some View {
        CenteredPage {
            VStack(alignment: .leading, spacing: 22) {
                Text("Save it once.\nFind it in seconds.")
                    .multilineTextAlignment(.center)
                    .font(.largeTitle.weight(.bold))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.bottom, 4)
                feature("square.and.arrow.up", "Save from anywhere",
                        "Tap Share in any app, and it lands safely here.")
                feature("text.magnifyingglass", "Just ask",
                        "\u{201C}Where's my passport?\u{201D} Get the answer, and the item it came from.")
                feature("bell.badge", "Never miss a deadline",
                        "Return windows, warranties and renewals turn into timely nudges.")
                feature("square.grid.2x2", "Tidy without trying",
                        "Titles and collections are suggested. Nothing to file.")
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 40)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
    }

    private var birdPage: some View {
        pageView(symbol: "sparkle",
                 title: "Why a bowerbird?",
                 lead: "Nature's most devoted collector.",
                 body: "The bowerbird gathers little treasures, a blue feather, a shell, a bright bottle cap, and arranges them with care in its bower. This is your bower: everything that matters to you, kept in one place and ready the moment you ask.")
    }

    private var privacyPage: some View {
        pageView(symbol: "lock.shield",
                 title: "Yours, and only yours",
                 lead: "Private by design. And free.",
                 body: "Everything is read right here on your device by Apple Intelligence. No account to create, no servers of ours, no tracking, no ads and no subscriptions. If you turn on sync, it travels only through your own iCloud.")
    }

    private var profilePage: some View {
        CenteredPage(keepsBottom: true) {
            VStack(spacing: 22) {
                VStack(spacing: 8) {
                    Text("First, what should we call you?")
                        .font(.title.weight(.bold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Your name makes Bowerbird feel like yours. Add a photo too, if you like. Both stay on this device.")
                        .font(.body)
                        .foregroundStyle(Palette.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ProfileFields(name: $name, photo: $photo) { next() }
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 40)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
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
        // Scrolls at large text sizes instead of clipping.
        CenteredPage {
            pageContent(symbol: symbol, title: title, lead: lead, body: body)
        }
    }

    private func pageContent(symbol: String?, title: String, lead: String, body: String) -> some View {
        VStack(spacing: 18) {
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
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(lead).font(.title3.weight(.semibold)).foregroundStyle(Palette.tint)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(body)
                .font(.body)
                .foregroundStyle(Palette.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 40)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Which welcome page this is, as dots. Read out as "Page 2 of 5".
private struct PageDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<count, id: \.self) { index in
                Circle()
                    .fill(index == current ? Palette.text : Palette.secondary.opacity(0.35))
                    .frame(width: 7, height: 7)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Palette.card2, in: Capsule())
        .animation(.default, value: current)
        .accessibilityElement()
        .accessibilityLabel("Page \(current + 1) of \(count)")
    }
}

/// A page that scrolls when it has to (a small phone, large text) and
/// otherwise sits a little above the middle like the other pages, instead of
/// at the top of a tall screen such as an iPad's.
private struct CenteredPage<Content: View>: View {
    /// Keeps the bottom in view when the page shrinks (the keyboard coming
    /// up), so a text field at the bottom stays visible while typing.
    var keepsBottom = false
    @ViewBuilder var content: Content
    @State private var height: CGFloat = 0

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                content
                Spacer(minLength: 0)
                Spacer(minLength: 0)
            }
            .frame(minHeight: height)
        }
        .scrollBounceBehavior(.basedOnSize)
        .defaultScrollAnchor(keepsBottom ? .bottom : nil, for: .sizeChanges)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
    }
}
#endif
