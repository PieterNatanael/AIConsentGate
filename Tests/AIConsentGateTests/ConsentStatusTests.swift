import Foundation
import Testing
@testable import AIConsentGate

@MainActor
@Suite("Consent status")
struct ConsentStatusTests {
    let clock = TestClock()

    @Test func startsNotDetermined() {
        let manager = AIConsentManager.make(clock: clock)
        #expect(manager.status(for: .anthropic) == .notDetermined)
        #expect(!manager.isGranted(for: .anthropic))
    }

    @Test func grantAllowsSending() throws {
        let manager = AIConsentManager.make(clock: clock)
        try manager.grant(.anthropic)
        #expect(manager.status(for: .anthropic) == .granted(version: 1, date: clock.date))
        #expect(manager.isGranted(for: .anthropic))
    }

    @Test func denyBlocksSending() throws {
        let manager = AIConsentManager.make(clock: clock)
        try manager.deny(.anthropic)
        #expect(manager.status(for: .anthropic) == .denied(date: clock.date))
        #expect(!manager.isGranted(for: .anthropic))
    }

    @Test func latestDecisionWins() throws {
        let manager = AIConsentManager.make(clock: clock)
        try manager.deny(.anthropic)
        clock.advance()
        try manager.grant(.anthropic)
        #expect(manager.isGranted(for: .anthropic))
    }

    @Test func providersAreIndependent() throws {
        let manager = AIConsentManager.make([makeDisclosure(.anthropic), makeDisclosure(.openAI)], clock: clock)
        try manager.grant(.anthropic)
        #expect(manager.isGranted(for: .anthropic))
        #expect(manager.status(for: .openAI) == .notDetermined)
    }

    @Test func unknownProviderThrowsAndIsNeverGranted() {
        let manager = AIConsentManager.make(clock: clock)
        #expect(throws: AIConsentError.unknownProvider(.google)) { try manager.grant(.google) }
        #expect(throws: AIConsentError.unknownProvider(.google)) { try manager.deny(.google) }
        #expect(manager.status(for: .google) == .notDetermined)
        #expect(manager.records.isEmpty)
    }

    @Test func decisionsSurviveRelaunch() throws {
        let store = InMemoryConsentStore()
        try AIConsentManager.make(store: store, clock: clock).grant(.anthropic)
        let relaunched = AIConsentManager.make(store: store, clock: clock)
        #expect(relaunched.isGranted(for: .anthropic))
    }

    @Test func unreadableStoreFailsClosed() {
        let store = FailingStore()
        store.failLoad = true
        let manager = AIConsentManager.make(store: store, clock: clock)
        #expect(manager.status(for: .anthropic) == .notDetermined)
        #expect(manager.lastStorageError is StoreFailure)
    }

    @Test func saveFailureKeepsDecisionForThisSession() throws {
        let store = FailingStore()
        store.failSave = true
        let manager = AIConsentManager.make(store: store, clock: clock)
        try manager.grant(.anthropic)
        #expect(manager.isGranted(for: .anthropic))
        #expect(manager.lastStorageError is StoreFailure)
    }

    @Test func providerDisplayName() {
        #expect(AIProvider.anthropic.displayName == "Anthropic (Claude)")
        #expect(AIProvider(id: "x", company: "Acme").displayName == "Acme")
        #expect(AIProvider(id: "x", company: "Acme", product: "Acme").displayName == "Acme")
    }
}
