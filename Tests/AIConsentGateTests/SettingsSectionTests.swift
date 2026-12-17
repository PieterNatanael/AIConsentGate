import Foundation
import SwiftUI
import Testing
@testable import AIConsentGate

@Suite("Settings section")
@MainActor
struct SettingsSectionTests {
    let manager = AIConsentManager(disclosures: [makeDisclosure()], store: InMemoryConsentStore())

    @Test func buildsWithTheKitsHeadingAndFooter() {
        let section: AIConsentSettingsSection<Text, Text> = AIConsentSettingsSection(manager)
        _ = section.body
    }

    @Test func buildsWithTheAppsOwnHeading() {
        let section = AIConsentSettingsSection(manager) { title in
            Text(title.uppercased()).bold()
        }
        _ = section.body
    }

    @Test func buildsWithTheAppsOwnHeadingAndFooter() {
        let section = AIConsentSettingsSection(manager) { title in
            Label(title, systemImage: "sparkles")
        } footer: { note in
            Text(note).font(.footnote)
        }
        _ = section.body
    }

    @Test func handsOverTheKitsText() {
        #expect(AIConsentSettingsText.title == "AI services")
        #expect(AIConsentSettingsText.note.hasPrefix("These services receive your data"))
    }

    @Test func indonesianTextIsTheKamuVersion() throws {
        let path = try #require(AIConsentGateResources.bundle.path(forResource: "id", ofType: "lproj"))
        let indonesian = try #require(Bundle(path: path))
        let note = indonesian.localizedString(
            forKey: "These services receive your data only after you allow it. Turn one off to stop sending data to it.",
            value: nil, table: nil)
        #expect(note.hasPrefix("Layanan ini hanya menerima datamu"))
        #expect(indonesian.localizedString(forKey: "AI services", value: nil, table: nil) == "Layanan AI")
    }
}

#if os(macOS)
@Suite("Settings section on macOS")
@MainActor
struct MacSettingsSheetTests {
    let manager = AIConsentManager(disclosures: [makeDisclosure()], store: InMemoryConsentStore(), keepsHistory: true)

    @Test func providerPageOpensInASheetWithDone() {
        let sheet = PageSheet(title: Text(verbatim: "Anthropic (Claude)")) {
            AIConsentDetailView(manager, provider: .anthropic)
        }
        _ = sheet.body
    }

    @Test func historyPageOpensInASheetWithDone() {
        let sheet = PageSheet(title: Text(verbatim: "Consent history")) {
            AIConsentHistoryView(manager)
        }
        _ = sheet.body
    }
}
#endif
