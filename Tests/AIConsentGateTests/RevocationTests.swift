import Foundation
import Testing
@testable import AIConsentGate

@MainActor
@Suite("Revocation")
struct RevocationTests {
    let clock = TestClock()

    @Test func revokeWithdrawsConsent() throws {
        let manager = AIConsentManager.make(clock: clock)
        try manager.grant(.anthropic)
        clock.advance()
        manager.revoke(.anthropic)
        #expect(manager.status(for: .anthropic) == .denied(date: clock.date))
        #expect(manager.records.last?.decision == .revoked)
    }

    @Test func revokeOutdatedConsent() throws {
        let store = InMemoryConsentStore()
        try AIConsentManager.make([makeDisclosure(version: 1)], store: store, clock: clock).grant(.anthropic)
        let updated = AIConsentManager.make([makeDisclosure(version: 2)], store: store, clock: clock)
        updated.revoke(.anthropic)
        #expect(updated.records.last?.decision == .revoked)
    }

    @Test func revokeWithoutConsentDoesNothing() throws {
        let manager = AIConsentManager.make(clock: clock)
        manager.revoke(.anthropic)
        #expect(manager.records.isEmpty)

        try manager.deny(.anthropic)
        manager.revoke(.anthropic)
        #expect(manager.records.map(\.decision) == [.denied])
    }

    @Test func revokeAllOnlyTouchesGrantedProviders() throws {
        let manager = AIConsentManager.make(
            [makeDisclosure(.anthropic), makeDisclosure(.openAI), makeDisclosure(.google)], clock: clock)
        try manager.grant(.anthropic)
        try manager.grant(.openAI)
        manager.revokeAll()
        #expect(!manager.isGranted(for: .anthropic))
        #expect(!manager.isGranted(for: .openAI))
        #expect(manager.status(for: .google) == .notDetermined)
    }

    @Test func revocationSurvivesRelaunch() throws {
        let store = InMemoryConsentStore()
        let manager = AIConsentManager.make(store: store, clock: clock)
        try manager.grant(.anthropic)
        manager.revoke(.anthropic)
        #expect(!AIConsentManager.make(store: store, clock: clock).isGranted(for: .anthropic))
    }
}
