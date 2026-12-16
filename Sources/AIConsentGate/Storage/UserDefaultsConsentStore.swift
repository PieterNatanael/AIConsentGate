import Foundation

/// Saves consent records as JSON in `UserDefaults`, on this device only.
///
/// Pass a `suiteName` to share consent with an app extension through an
/// App Group.
public struct UserDefaultsConsentStore: ConsentStore {
    /// The `UserDefaults` suite, or `nil` for the standard defaults.
    public let suiteName: String?

    /// The key the records are saved under.
    public let key: String

    /// Creates a store.
    ///
    /// - Parameters:
    ///   - suiteName: A `UserDefaults` suite name, such as an App Group ID.
    ///     `nil` uses `UserDefaults.standard`.
    ///   - key: The key to save under.
    public init(suiteName: String? = nil, key: String = "AIConsentGate.records") {
        self.suiteName = suiteName
        self.key = key
    }

    private var defaults: UserDefaults {
        suiteName.flatMap(UserDefaults.init(suiteName:)) ?? .standard
    }

    public func load() throws -> [ConsentRecord] {
        guard let data = defaults.data(forKey: key) else { return [] }
        return try JSONDecoder.consent.decode([ConsentRecord].self, from: data)
    }

    public func save(_ records: [ConsentRecord]) throws {
        let data = try JSONEncoder.consent.encode(records)
        defaults.set(data, forKey: key)
    }
}

extension JSONEncoder {
    /// The encoder used for saving and exporting records: readable,
    /// stable key order, ISO 8601 dates.
    static var consent: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}

extension JSONDecoder {
    static var consent: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
