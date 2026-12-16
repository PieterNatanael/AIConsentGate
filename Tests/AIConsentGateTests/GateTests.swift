import Foundation
import Testing
@testable import AIConsentGate

@MainActor
@Suite("Consent gate")
struct GateTests {
    let clock = TestClock()

    /// A manager with a presenter on screen, as in a running app.
    func presentedManager(_ disclosures: [AIDataDisclosure] = [makeDisclosure()]) -> AIConsentManager {
        let manager = AIConsentManager.make(disclosures, clock: clock)
        manager.presenterGracePeriod = .zero
        manager.attachPresenter()
        return manager
    }

    /// Waits until the gate is showing a request (as the sheet would).
    func shownRequest(_ manager: AIConsentManager, count: Int = 1) async throws -> ConsentRequest {
        let deadline = ContinuousClock.now + .seconds(2)
        while manager.pendingRequests.count < count, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(1))
        }
        return try #require(manager.currentRequest)
    }

    // MARK: Decided before

    @Test func grantedRunsWithoutAsking() async throws {
        let manager = presentedManager()
        try manager.grant(.anthropic)
        let result = try await manager.requireConsent(for: .anthropic) { "summary" }
        #expect(result == "summary")
        #expect(manager.pendingRequests.isEmpty)
    }

    @Test func deniedFailsWithoutAsking() async throws {
        let manager = presentedManager()
        try manager.deny(.anthropic)
        var ran = false
        await #expect(throws: AIConsentError.declined(.anthropic)) {
            try await manager.requireConsent(for: .anthropic) { ran = true }
        }
        #expect(!ran)
        #expect(manager.pendingRequests.isEmpty)
    }

    @Test func unknownProviderFails() async {
        let manager = presentedManager()
        await #expect(throws: AIConsentError.unknownProvider(.google)) {
            try await manager.requireConsent(for: .google) {}
        }
    }

    // MARK: Asking

    @Test func allowRunsAndRecordsGrant() async throws {
        let manager = presentedManager()
        let call = Task { try await manager.requireConsent(for: .anthropic) { "summary" } }

        let request = try await shownRequest(manager)
        #expect(request.provider == .anthropic)
        #expect(request.previousStatus == .notDetermined)
        manager.resolve(request, with: .granted)

        #expect(try await call.value == "summary")
        #expect(manager.isGranted(for: .anthropic))
        #expect(manager.pendingRequests.isEmpty)
    }

    @Test func notNowFailsAndRecordsDenial() async throws {
        let manager = presentedManager()
        let call = Task { try await manager.requireConsent(for: .anthropic) { "summary" } }

        manager.resolve(try await shownRequest(manager), with: .denied)

        await #expect(throws: AIConsentError.declined(.anthropic)) { try await call.value }
        #expect(manager.status(for: .anthropic) == .denied(date: clock.date))
    }

    @Test func dismissingFailsAndRecordsNothing() async throws {
        let manager = presentedManager()
        let call = Task { try await manager.requireConsent(for: .anthropic) { "summary" } }

        manager.resolve(try await shownRequest(manager), with: .dismissed)

        await #expect(throws: AIConsentError.dismissed(.anthropic)) { try await call.value }
        #expect(manager.status(for: .anthropic) == .notDetermined)
        #expect(manager.records.isEmpty)
    }

    @Test func outdatedConsentAsksAgain() async throws {
        let store = InMemoryConsentStore()
        try AIConsentManager.make([makeDisclosure(version: 1)], store: store, clock: clock).grant(.anthropic)
        let manager = AIConsentManager.make([makeDisclosure(version: 2)], store: store, clock: clock)
        manager.presenterGracePeriod = .zero
        manager.attachPresenter()

        let call = Task { try await manager.requireConsent(for: .anthropic) { "summary" } }
        let request = try await shownRequest(manager)
        #expect(request.previousStatus == .outdated(grantedVersion: 1))
        manager.resolve(request, with: .granted)

        #expect(try await call.value == "summary")
        #expect(manager.status(for: .anthropic) == .granted(version: 2, date: clock.date))
    }

    @Test func answeringTwiceIsIgnored() async throws {
        let manager = presentedManager()
        let call = Task { try await manager.requireConsent(for: .anthropic) { "summary" } }

        let request = try await shownRequest(manager)
        manager.resolve(request, with: .granted)
        manager.resolve(request, with: .dismissed)   // e.g. the sheet's onDisappear

        #expect(try await call.value == "summary")
        #expect(manager.records.map(\.decision) == [.granted])
    }

    // MARK: Several callers

    @Test func concurrentCallsShareOneSheet() async throws {
        let manager = presentedManager()
        let first = Task { try await manager.requireConsent(for: .anthropic) { 1 } }
        let second = Task { try await manager.requireConsent(for: .anthropic) { 2 } }

        let request = try await shownRequest(manager)
        for _ in 0..<1_000 where (manager.waiters[request.id]?.count ?? 0) < 2 {
            await Task.yield()
        }
        #expect(manager.pendingRequests.count == 1)
        manager.resolve(request, with: .granted)

        #expect(try await first.value == 1)
        #expect(try await second.value == 2)
    }

    @Test func providersAreAskedOneAtATime() async throws {
        let manager = presentedManager([makeDisclosure(.anthropic), makeDisclosure(.openAI)])
        let claude = Task { try await manager.requireConsent(for: .anthropic) { "claude" } }
        let firstRequest = try await shownRequest(manager)
        let openAI = Task { try await manager.requireConsent(for: .openAI) { "openai" } }
        _ = try await shownRequest(manager, count: 2)

        #expect(manager.currentRequest?.provider == .anthropic)
        manager.resolve(firstRequest, with: .granted)
        #expect(manager.currentRequest?.provider == .openAI)
        manager.resolve(try #require(manager.currentRequest), with: .denied)

        #expect(try await claude.value == "claude")
        await #expect(throws: AIConsentError.declined(.openAI)) { try await openAI.value }
    }

    // MARK: No presenter, cancellation

    @Test func noPresenterFailsWithoutAsking() async throws {
        let manager = AIConsentManager.make(clock: clock)
        manager.presenterGracePeriod = .milliseconds(50)
        var ran = false
        await #expect(throws: AIConsentError.noPresenter) {
            try await manager.requireConsent(for: .anthropic) { ran = true }
        }
        #expect(!ran)
        #expect(manager.pendingRequests.isEmpty)
    }

    @Test func presenterAppearingLateIsWaitedFor() async throws {
        let manager = AIConsentManager.make(clock: clock)
        manager.presenterGracePeriod = .seconds(5)
        let call = Task { try await manager.requireConsent(for: .anthropic) { "summary" } }

        try await Task.sleep(for: .milliseconds(50))
        manager.attachPresenter()
        manager.resolve(try await shownRequest(manager), with: .granted)

        #expect(try await call.value == "summary")
    }

    @Test func cancellingWithdrawsTheSheet() async throws {
        let manager = presentedManager()
        let call = Task { try await manager.requireConsent(for: .anthropic) { "summary" } }
        _ = try await shownRequest(manager)

        call.cancel()

        await #expect(throws: CancellationError.self) { try await call.value }
        for _ in 0..<1_000 where !manager.pendingRequests.isEmpty {
            await Task.yield()
        }
        #expect(manager.pendingRequests.isEmpty)
        #expect(manager.records.isEmpty)
    }

    // MARK: Asking on purpose

    @Test func requestConsentAsksEvenAfterDenial() async throws {
        let manager = presentedManager()
        try manager.deny(.anthropic)
        let ask = Task { await manager.requestConsent(for: .anthropic) }

        manager.resolve(try await shownRequest(manager), with: .granted)

        #expect(await ask.value)
        #expect(manager.isGranted(for: .anthropic))
    }

    @Test func requestConsentReturnsFalseWhenDismissed() async throws {
        let manager = presentedManager()
        let ask = Task { await manager.requestConsent(for: .anthropic) }
        manager.resolve(try await shownRequest(manager), with: .dismissed)
        #expect(await ask.value == false)
    }

    @Test func requestConsentWhenGrantedDoesNotAsk() async throws {
        let manager = presentedManager()
        try manager.grant(.anthropic)
        #expect(await manager.requestConsent(for: .anthropic))
        #expect(manager.pendingRequests.isEmpty)
    }
}

/// The gate can be used from outside the main actor, and the operation runs
/// in the caller's isolation.
actor BackgroundCaller {
    var calls = 0

    func summarize(using manager: AIConsentManager) async throws -> Int {
        try await manager.requireConsent(for: .anthropic) {
            calls += 1   // actor-isolated state: compiles only if the closure runs on this actor
            return calls
        }
    }
}

@Suite("Consent gate isolation")
struct GateIsolationTests {
    @Test func callableFromAnActor() async throws {
        let manager = await MainActor.run {
            let manager = AIConsentManager(disclosures: [makeDisclosure()], store: InMemoryConsentStore())
            try? manager.grant(.anthropic)
            return manager
        }
        #expect(try await BackgroundCaller().summarize(using: manager) == 1)
    }
}
