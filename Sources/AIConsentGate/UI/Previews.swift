#if DEBUG
import SwiftUI

extension AIDataDisclosure {
    /// A realistic disclosure for previews.
    static let preview = AIDataDisclosure(
        provider: .anthropic,
        version: 2,
        purpose: "To summarize and explain the text you select.",
        dataSent: ["The text you select", "Your question about it, if you ask one"],
        dataNotSent: ["Your name, email or account details", "Anything you haven't selected"],
        appPrivacyPolicyURL: URL(string: "https://example.com/privacy")!
    )
}

extension ConsentRequest {
    static let preview = ConsentRequest(disclosure: .preview, previousStatus: .notDetermined)
    static let previewOutdated = ConsentRequest(disclosure: .preview, previousStatus: .outdated(grantedVersion: 1))
}

@MainActor
extension AIConsentManager {
    /// A manager with one decision and a history, stored in memory.
    static func preview() -> AIConsentManager {
        let manager = AIConsentManager(
            disclosures: [
                .preview,
                AIDataDisclosure(
                    provider: .openAI, version: 1,
                    purpose: "To transcribe voice notes.",
                    dataSent: ["Voice notes you record"],
                    appPrivacyPolicyURL: URL(string: "https://example.com/privacy")!
                ),
            ],
            store: InMemoryConsentStore(),
            keepsHistory: true
        )
        try? manager.deny(.anthropic)
        try? manager.grant(.anthropic)
        manager.attachPresenter()
        return manager
    }
}

#Preview("Consent – light") {
    AIConsentView(request: .preview) { _ in }
}

#Preview("Consent – dark") {
    AIConsentView(request: .preview) { _ in }
        .preferredColorScheme(.dark)
}

#Preview("Consent – largest text") {
    AIConsentView(request: .preview) { _ in }
        .dynamicTypeSize(.accessibility3)
}

#Preview("Consent – updated, branded") {
    AIConsentView(request: .previewOutdated) { _ in }
        .aiConsentAppearance(.init(tint: .indigo, footnote: "Change this anytime in Settings › AI."))
}

#Preview("Consent – Indonesian") {
    AIConsentView(request: .preview) { _ in }
        .environment(\.locale, Locale(identifier: "id"))
}

#Preview("Consent – iPad", traits: .fixedLayout(width: 820, height: 1180)) {
    AIConsentView(request: .preview) { _ in }
}

#Preview("Settings") {
    @Previewable @State var manager = AIConsentManager.preview()
    NavigationStack {
        Form {
            AIConsentSettingsSection(manager)
        }
        .navigationTitle("Settings")
    }
}

#Preview("Settings – your own heading") {
    @Previewable @State var manager = AIConsentManager.preview()
    NavigationStack {
        Form {
            AIConsentSettingsSection(manager) { title in
                Text(title.uppercased())
                    .font(.caption.weight(.heavy))
                    .tracking(1.5)
            } footer: { note in
                Text(note).font(.footnote).italic()
            }
        }
        .navigationTitle("Settings")
    }
}

#Preview("Detail") {
    @Previewable @State var manager = AIConsentManager.preview()
    NavigationStack {
        AIConsentDetailView(manager, provider: .anthropic)
    }
}

#Preview("Gate in action") {
    @Previewable @State var manager = AIConsentManager(disclosures: [.preview], store: InMemoryConsentStore())
    @Previewable @State var result = "Tap Summarize."
    VStack(spacing: 20) {
        Text(result)
        Button("Summarize") {
            Task {
                do {
                    result = try await manager.requireConsent(for: .anthropic) { "Summary from Claude." }
                } catch {
                    result = "Not sent: \(error)"
                }
            }
        }
        Button("Reset") {
            manager.revoke(.anthropic)
            manager.clearHistory()
        }
    }
    .aiConsentPresenter(manager)
}
#endif
