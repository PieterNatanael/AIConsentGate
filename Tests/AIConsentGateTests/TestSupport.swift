import Foundation
@testable import AIConsentGate

/// A clock the tests move forward by hand.
@MainActor
final class TestClock {
    var date = Date(timeIntervalSince1970: 1_800_000_000)
    func advance(_ seconds: TimeInterval = 60) { date += seconds }
}

let policyURL = URL(string: "https://example.com/privacy")!

func makeDisclosure(_ provider: AIProvider = .anthropic, version: Int = 1) -> AIDataDisclosure {
    AIDataDisclosure(
        provider: provider,
        version: version,
        purpose: "To summarize text you select",
        dataSent: ["The text you select"],
        dataNotSent: ["Your name or email"],
        appPrivacyPolicyURL: policyURL
    )
}

struct StoreFailure: Error {}

/// A store that fails on demand.
final class FailingStore: ConsentStore, @unchecked Sendable {
    var failLoad = false
    var failSave = false
    var saved: [ConsentRecord] = []

    func load() throws -> [ConsentRecord] {
        if failLoad { throw StoreFailure() }
        return saved
    }

    func save(_ records: [ConsentRecord]) throws {
        if failSave { throw StoreFailure() }
        saved = records
    }
}

extension AIConsentManager {
    static func make(
        _ disclosures: [AIDataDisclosure] = [makeDisclosure()],
        store: any ConsentStore = InMemoryConsentStore(),
        keepsHistory: Bool = false,
        clock: TestClock
    ) -> AIConsentManager {
        AIConsentManager(disclosures: disclosures, store: store, keepsHistory: keepsHistory) { clock.date }
    }
}
