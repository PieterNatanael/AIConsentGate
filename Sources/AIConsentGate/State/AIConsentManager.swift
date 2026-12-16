import Foundation
import Observation

/// Keeps track of the user's consent for each AI provider and saves it on the device.
///
/// Create one manager for your app, give it a disclosure for every provider you
/// use, and put it in the SwiftUI environment:
///
/// ```swift
/// @State private var consent = AIConsentManager(disclosures: [summaryDisclosure])
///
/// var body: some Scene {
///     WindowGroup { ContentView().environment(consent) }
/// }
/// ```
///
/// Statuses are worked out from saved ``ConsentRecord``s, so views that read
/// ``status(for:)`` update when the user decides or withdraws consent.
///
/// The manager never sends anything over the network.
@MainActor
@Observable
public final class AIConsentManager {
    /// The disclosures this manager knows about, one per provider.
    public let disclosures: [AIDataDisclosure]

    /// Whether every decision is kept as a local history.
    ///
    /// When `false` (the default), only the latest decision per provider is kept,
    /// which is all the gate needs. When `true`, every decision is kept on the
    /// device so your app can show or export it with ``history`` and
    /// ``exportHistory()``. Turning it off deletes the older entries.
    public var keepsHistory: Bool {
        didSet {
            guard !keepsHistory, oldValue else { return }
            pruneToLatest()
            persist()
        }
    }

    /// The saved decisions, oldest first.
    public private(set) var records: [ConsentRecord]

    /// The last error from loading or saving records, if any.
    ///
    /// If records can't be loaded, the manager starts with none, so no
    /// provider counts as granted. If they can't be saved, decisions still
    /// apply until the app quits.
    public private(set) var lastStorageError: (any Error)?

    /// Questions waiting for the user, oldest first. The presenter shows the
    /// first one; see ``currentRequest``.
    public internal(set) var pendingRequests: [ConsentRequest] = []

    @ObservationIgnored private let store: any ConsentStore
    @ObservationIgnored private let now: () -> Date

    /// Callers waiting for an answer, by request, then by caller.
    @ObservationIgnored var waiters: [UUID: [UUID: CheckedContinuation<ConsentDecision, Never>]] = [:]
    /// How many presenters are on screen.
    @ObservationIgnored var presenterCount = 0
    /// How long the gate waits for a presenter to appear before failing with
    /// ``AIConsentError/noPresenter``. Covers views that start AI work before
    /// the root view has appeared.
    @ObservationIgnored var presenterGracePeriod: Duration = .seconds(1)

    /// Creates a manager and loads saved decisions.
    ///
    /// - Parameters:
    ///   - disclosures: One disclosure per provider your app sends data to.
    ///   - store: Where decisions are saved. Defaults to `UserDefaults`.
    ///   - keepsHistory: Whether to keep every decision, not only the latest.
    ///   - now: The clock. Replace it in tests.
    public init(
        disclosures: [AIDataDisclosure],
        store: any ConsentStore = UserDefaultsConsentStore(),
        keepsHistory: Bool = false,
        now: @escaping () -> Date = Date.init
    ) {
        let ids = disclosures.map(\.provider.id)
        precondition(Set(ids).count == ids.count, "Each provider needs exactly one disclosure.")

        self.disclosures = disclosures
        self.store = store
        self.keepsHistory = keepsHistory
        self.now = now

        do {
            records = try store.load()
        } catch {
            records = []
            lastStorageError = error
        }

        if !keepsHistory {
            let count = records.count
            pruneToLatest()
            if records.count != count { persist() }
        }
    }

    // MARK: - Reading consent

    /// The disclosure for a provider, or `nil` if the manager doesn't know it.
    public func disclosure(for provider: AIProvider) -> AIDataDisclosure? {
        disclosures.first { $0.provider.id == provider.id }
    }

    /// The user's current consent for a provider.
    ///
    /// Providers without a disclosure are always ``ConsentStatus/notDetermined``.
    public func status(for provider: AIProvider) -> ConsentStatus {
        guard let disclosure = disclosure(for: provider),
              let latest = latestRecord(for: provider.id)
        else { return .notDetermined }

        switch latest.decision {
        case .granted:
            return latest.disclosureVersion >= disclosure.version
                ? .granted(version: latest.disclosureVersion, date: latest.date)
                : .outdated(grantedVersion: latest.disclosureVersion)
        case .denied, .revoked:
            return .denied(date: latest.date)
        }
    }

    /// Whether data may be sent to the provider right now.
    public func isGranted(for provider: AIProvider) -> Bool {
        status(for: provider).allowsSending
    }

    // MARK: - Recording decisions

    /// Records that the user allowed sending data under the current disclosure.
    ///
    /// - Throws: ``AIConsentError/unknownProvider(_:)`` if the provider has no disclosure.
    public func grant(_ provider: AIProvider) throws(AIConsentError) {
        try record(.granted, for: provider)
    }

    /// Records that the user chose "Not now".
    ///
    /// - Throws: ``AIConsentError/unknownProvider(_:)`` if the provider has no disclosure.
    public func deny(_ provider: AIProvider) throws(AIConsentError) {
        try record(.denied, for: provider)
    }

    /// Withdraws consent for a provider, for example from a settings screen.
    ///
    /// Does nothing unless the user had allowed it (at any version).
    public func revoke(_ provider: AIProvider) {
        guard latestRecord(for: provider.id)?.decision == .granted else { return }
        try? record(.revoked, for: provider)
    }

    /// Withdraws consent for every provider the user had allowed.
    public func revokeAll() {
        for disclosure in disclosures {
            revoke(disclosure.provider)
        }
    }

    // MARK: - History

    /// Every saved decision, newest first.
    ///
    /// Contains only the latest decision per provider unless ``keepsHistory`` is `true`.
    public var history: [ConsentRecord] {
        records.reversed()
    }

    /// Saved decisions for one provider, newest first.
    public func history(for provider: AIProvider) -> [ConsentRecord] {
        history.filter { $0.providerID == provider.id }
    }

    /// The saved decisions as JSON, for the user to keep or share.
    ///
    /// Nothing is sent anywhere; your app decides what to do with the data,
    /// for example offer it through a `ShareLink`.
    public func exportHistory() throws -> Data {
        try JSONEncoder.consent.encode(ConsentHistoryExport(exportedAt: now(), records: history))
    }

    /// Deletes older entries, keeping the latest decision per provider so
    /// current consent is unchanged.
    public func clearHistory() {
        pruneToLatest()
        persist()
    }

    // MARK: - Private

    private func latestRecord(for providerID: String) -> ConsentRecord? {
        records.last { $0.providerID == providerID }
    }

    private func record(_ decision: ConsentRecord.Decision, for provider: AIProvider) throws(AIConsentError) {
        guard let disclosure = disclosure(for: provider) else {
            throw .unknownProvider(provider)
        }
        if !keepsHistory {
            records.removeAll { $0.providerID == provider.id }
        }
        records.append(ConsentRecord(
            providerID: provider.id,
            decision: decision,
            disclosureVersion: disclosure.version,
            date: now(),
            disclosure: .init(disclosure)
        ))
        persist()
    }

    private func pruneToLatest() {
        var seen = Set<String>()
        let latest = records.reversed().filter { seen.insert($0.providerID).inserted }
        records = latest.reversed()
    }

    private func persist() {
        do {
            try store.save(records)
            lastStorageError = nil
        } catch {
            lastStorageError = error
        }
    }
}

/// The shape of ``AIConsentManager/exportHistory()``.
struct ConsentHistoryExport: Codable {
    var exportedAt: Date
    var records: [ConsentRecord]
}
