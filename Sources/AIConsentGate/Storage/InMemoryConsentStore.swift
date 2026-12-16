import Foundation
import os

/// Keeps consent records in memory only. Use it for tests and SwiftUI previews.
public final class InMemoryConsentStore: ConsentStore {
    private let records: OSAllocatedUnfairLock<[ConsentRecord]>

    /// Creates a store, optionally with existing records.
    public init(_ records: [ConsentRecord] = []) {
        self.records = OSAllocatedUnfairLock(initialState: records)
    }

    public func load() throws -> [ConsentRecord] {
        records.withLock { $0 }
    }

    public func save(_ newRecords: [ConsentRecord]) throws {
        records.withLock { $0 = newRecords }
    }
}
