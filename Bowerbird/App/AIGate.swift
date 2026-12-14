import SwiftUI

#if canImport(FoundationModels)
import FoundationModels
#endif

/// Whether this device can run Bowerbird. The app reads, titles, sorts and
/// answers with the on-device Apple Intelligence model, so it only opens on
/// a device that has it, with Apple Intelligence turned on and ready.
enum AIReadiness: Equatable {
    case ready
    /// The device (or its OS version) can't run Apple Intelligence.
    case deviceNotEligible
    /// Supported, but Apple Intelligence is turned off in Settings.
    case notEnabled
    /// Turned on, the model is still downloading or setting up.
    case notReady

    static var current: AIReadiness {
        #if DEBUG
        // -aiGate deviceNotEligible | notEnabled | notReady, to see each screen.
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-aiGate"), i + 1 < args.count {
            switch args[i + 1] {
            case "deviceNotEligible": return .deviceNotEligible
            case "notEnabled": return .notEnabled
            case "notReady": return .notReady
            default: return .ready
            }
        }
        #endif
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                return .ready
            case .unavailable(.deviceNotEligible):
                return .deviceNotEligible
            case .unavailable(.appleIntelligenceNotEnabled):
                return .notEnabled
            case .unavailable(.modelNotReady):
                return .notReady
            case .unavailable:
                return .notReady
            }
        }
        #endif
        return .deviceNotEligible
    }
}

/// Shows the app only when Apple Intelligence is ready, and otherwise a
/// screen that says why and what to do. Checks again whenever the app comes
/// back to the front, and every few seconds while the model sets up.
struct AIGate<Content: View>: View {
    @ViewBuilder var content: Content
    @State private var readiness = AIReadiness.current
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if readiness == .ready {
                content
            } else {
                AIGateScreen(readiness: readiness) { readiness = AIReadiness.current }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { readiness = AIReadiness.current }
        }
        .task(id: readiness) {
            // Turning it on or finishing the download happens outside the app.
            guard readiness == .notReady || readiness == .notEnabled else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                let now = AIReadiness.current
                if now != readiness { readiness = now; return }
            }
        }
    }
}

private struct AIGateScreen: View {
    let readiness: AIReadiness
    let checkAgain: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                Image(systemName: symbol)
                    .font(.system(size: 52, weight: .regular))
                    .foregroundStyle(Palette.tint)
                    .frame(width: 104, height: 104)
                    .background(Palette.tintSoft, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .symbolEffect(.pulse, isActive: readiness == .notReady)

                VStack(spacing: 10) {
                    Text(title)
                        .font(.title.weight(.bold))
                        .multilineTextAlignment(.center)
                    Text(message)
                        .font(.body)
                        .foregroundStyle(Palette.secondary)
                        .multilineTextAlignment(.center)
                }
                .fixedSize(horizontal: false, vertical: true)

                if readiness == .notEnabled {
                    Text(settingsPath)
                        .font(.callout.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(Palette.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                if readiness == .notReady {
                    ProgressView()
                } else if readiness == .notEnabled {
                    Button("Check again", action: checkAgain)
                        .buttonStyle(.primary)
                        .frame(maxWidth: 320)
                }
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 60)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center)
        .background(Palette.ground.ignoresSafeArea())
    }

    private var symbol: String {
        switch readiness {
        case .deviceNotEligible:
            #if os(macOS)
            "desktopcomputer"
            #else
            "iphone.slash"
            #endif
        case .notEnabled: "sparkles"
        case .notReady, .ready: "arrow.down.circle"
        }
    }

    private var title: String {
        switch readiness {
        case .deviceNotEligible: "Bowerbird needs Apple Intelligence"
        case .notEnabled: "Turn on Apple Intelligence"
        case .notReady, .ready: "Getting Apple Intelligence ready"
        }
    }

    private var message: String {
        switch readiness {
        case .deviceNotEligible:
            #if os(macOS)
            "Bowerbird reads, sorts and finds your saves with Apple Intelligence, on this Mac. It needs a Mac with Apple silicon and macOS 26 or later, in a language and region where Apple Intelligence is offered."
            #else
            "Bowerbird reads, sorts and finds your saves with Apple Intelligence, on this device. It needs an iPhone or iPad that supports Apple Intelligence, with iOS 26 or later."
            #endif
        case .notEnabled:
            "Bowerbird reads, sorts and finds your saves with Apple Intelligence, on this device. Turn it on, then come back."
        case .notReady, .ready:
            "Apple Intelligence is still downloading or setting up on this device. Bowerbird opens as soon as it's ready."
        }
    }

    private var settingsPath: String {
        #if os(macOS)
        "System Settings > Apple Intelligence & Siri"
        #else
        "Settings > Apple Intelligence & Siri"
        #endif
    }
}
