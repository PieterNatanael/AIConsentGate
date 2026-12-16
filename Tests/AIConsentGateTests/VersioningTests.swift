import Foundation
import Testing
@testable import AIConsentGate

@MainActor
@Suite("Disclosure versioning")
struct VersioningTests {
    let clock = TestClock()
    let store = InMemoryConsentStore()

    @Test func newerDisclosureMakesConsentOutdated() throws {
        try AIConsentManager.make([makeDisclosure(version: 1)], store: store, clock: clock).grant(.anthropic)

        let updated = AIConsentManager.make([makeDisclosure(version: 2)], store: store, clock: clock)
        #expect(updated.status(for: .anthropic) == .outdated(grantedVersion: 1))
        #expect(!updated.isGranted(for: .anthropic))
    }

    @Test func grantingAgainCoversNewVersion() throws {
        try AIConsentManager.make([makeDisclosure(version: 1)], store: store, clock: clock).grant(.anthropic)

        let updated = AIConsentManager.make([makeDisclosure(version: 2)], store: store, clock: clock)
        clock.advance()
        try updated.grant(.anthropic)
        #expect(updated.status(for: .anthropic) == .granted(version: 2, date: clock.date))
    }

    @Test func denialStaysDeniedAfterVersionChange() throws {
        try AIConsentManager.make([makeDisclosure(version: 1)], store: store, clock: clock).deny(.anthropic)

        let updated = AIConsentManager.make([makeDisclosure(version: 2)], store: store, clock: clock)
        #expect(updated.status(for: .anthropic) == .denied(date: clock.date))
    }

    @Test func recordKeepsWhatUserSaw() throws {
        let manager = AIConsentManager.make(clock: clock)
        try manager.grant(.anthropic)
        let record = try #require(manager.records.last)
        #expect(record.disclosureVersion == 1)
        #expect(record.disclosure.providerName == "Anthropic (Claude)")
        #expect(record.disclosure.purpose == "To summarize text you select")
        #expect(record.disclosure.dataSent == ["The text you select"])
        #expect(record.disclosure.dataNotSent == ["Your name or email"])
        #expect(record.disclosure.appPrivacyPolicyURL == policyURL)
    }
}
