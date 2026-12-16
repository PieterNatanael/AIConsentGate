import Foundation
import Testing
@testable import AIConsentGate

@MainActor
@Suite("Consent history")
struct HistoryTests {
    let clock = TestClock()

    @Test func withoutHistoryOnlyLatestIsKept() throws {
        let manager = AIConsentManager.make([makeDisclosure(.anthropic), makeDisclosure(.openAI)], clock: clock)
        try manager.grant(.anthropic)
        try manager.deny(.openAI)
        manager.revoke(.anthropic)
        #expect(manager.records.count == 2)
        #expect(manager.history(for: .anthropic).map(\.decision) == [.revoked])
    }

    @Test func withHistoryEveryDecisionIsKeptNewestFirst() throws {
        let manager = AIConsentManager.make(keepsHistory: true, clock: clock)
        try manager.deny(.anthropic)
        clock.advance()
        try manager.grant(.anthropic)
        clock.advance()
        manager.revoke(.anthropic)
        #expect(manager.history(for: .anthropic).map(\.decision) == [.revoked, .granted, .denied])
    }

    @Test func turningHistoryOffPrunesAndSaves() throws {
        let store = InMemoryConsentStore()
        let manager = AIConsentManager.make(store: store, keepsHistory: true, clock: clock)
        try manager.deny(.anthropic)
        try manager.grant(.anthropic)
        manager.keepsHistory = false
        #expect(manager.records.map(\.decision) == [.granted])
        #expect(try store.load().map(\.decision) == [.granted])
    }

    @Test func launchingWithoutHistoryPrunesSavedHistory() throws {
        let store = InMemoryConsentStore()
        let manager = AIConsentManager.make(store: store, keepsHistory: true, clock: clock)
        try manager.deny(.anthropic)
        try manager.grant(.anthropic)

        let relaunched = AIConsentManager.make(store: store, keepsHistory: false, clock: clock)
        #expect(relaunched.records.map(\.decision) == [.granted])
        #expect(try store.load().count == 1)
        #expect(relaunched.isGranted(for: .anthropic))
    }

    @Test func clearHistoryKeepsCurrentConsent() throws {
        let manager = AIConsentManager.make(keepsHistory: true, clock: clock)
        try manager.deny(.anthropic)
        try manager.grant(.anthropic)
        manager.clearHistory()
        #expect(manager.records.count == 1)
        #expect(manager.isGranted(for: .anthropic))
    }

    @Test func exportIsReadableJSON() throws {
        let manager = AIConsentManager.make(keepsHistory: true, clock: clock)
        try manager.grant(.anthropic)
        let data = try manager.exportHistory()

        let decoded = try JSONDecoder.consent.decode(ConsentHistoryExport.self, from: data)
        #expect(decoded.exportedAt == clock.date)
        #expect(decoded.records == manager.history)

        let json = try #require(String(data: data, encoding: .utf8))
        #expect(json.contains("\"providerName\" : \"Anthropic (Claude)\""))
        #expect(json.contains("2027-01-15T08:00:00Z"))
    }

    @Test func userDefaultsStoreRoundTrips() throws {
        let suite = "AIConsentGateTests.\(UUID().uuidString)"
        defer { UserDefaults().removePersistentDomain(forName: suite) }
        let store = UserDefaultsConsentStore(suiteName: suite)

        try AIConsentManager.make(store: store, keepsHistory: true, clock: clock).grant(.anthropic)
        let loaded = try store.load()
        #expect(loaded.count == 1)
        #expect(loaded.first?.date == clock.date)
        #expect(AIConsentManager.make(store: store, clock: clock).isGranted(for: .anthropic))
    }
}
