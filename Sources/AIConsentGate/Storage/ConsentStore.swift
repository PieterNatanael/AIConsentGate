import Foundation

/// Where consent records are saved. Everything stays on the device unless
/// you write a store that does otherwise.
///
/// The kit ships ``UserDefaultsConsentStore`` (the default) and
/// ``InMemoryConsentStore`` (for tests and previews). Records are saved in the
/// order they were made, oldest first.
public protocol ConsentStore: Sendable {
    /// Loads every saved record, oldest first.
    func load() throws -> [ConsentRecord]

    /// Replaces the saved records.
    func save(_ records: [ConsentRecord]) throws
}
