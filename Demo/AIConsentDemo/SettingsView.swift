import AIConsentGate
import SwiftUI

/// Review and withdraw consent: the kit's ready-made settings section.
struct SettingsView: View {
    @Environment(AIConsentManager.self) private var consent

    var body: some View {
        NavigationStack {
            Form {
                AIConsentSettingsSection(consent)
            }
            .navigationTitle("Settings")
        }
    }
}
