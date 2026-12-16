import AIConsentGate
import SwiftUI

@main
struct AIConsentDemoApp: App {
    /// One manager for the whole app. `keepsHistory` turns on the local
    /// consent history shown in Settings.
    @State private var consent: AIConsentManager

    init() {
        // Launch with `-resetConsent` to start fresh, as on first install.
        if CommandLine.arguments.contains("-resetConsent") {
            UserDefaults.standard.removeObject(forKey: "AIConsentGate.records")
        }
        _consent = State(initialValue: AIConsentManager(
            disclosures: [.summaries],
            keepsHistory: true
        ))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(consent)
                .aiConsentPresenter(consent)
        }
    }
}

extension AIDataDisclosure {
    /// What the demo tells users before sending text to Claude.
    /// In your app, describe exactly what your feature sends.
    static let summaries = AIDataDisclosure(
        provider: .anthropic,
        version: 1,
        purpose: "To summarize the text you type or paste.",
        dataSent: ["The text you ask to summarize"],
        dataNotSent: ["Your name, email or account", "Anything else on this device"],
        appPrivacyPolicyURL: URL(string: "https://github.com/PieterNatanael/AIConsentGate#privacy")!
    )
}

struct RootView: View {
    var body: some View {
        TabView {
            SummarizeView()
                .tabItem {
                    Label("Summarize", systemImage: "text.badge.star")
                }
            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
        }
    }
}
