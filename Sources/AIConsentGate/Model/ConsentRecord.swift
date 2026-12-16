import Foundation

/// One consent decision, as saved on the device.
///
/// Each record keeps a plain-text copy of what the user saw, so the history
/// still says what was agreed even after the disclosure changes.
public struct ConsentRecord: Codable, Hashable, Sendable, Identifiable {
    /// What the user decided.
    public enum Decision: String, Codable, Hashable, Sendable {
        /// The user tapped Allow.
        case granted
        /// The user tapped Not now.
        case denied
        /// The user withdrew earlier consent, for example in settings.
        case revoked
    }

    /// A plain-text copy of the disclosure at the moment of the decision.
    public struct DisclosureSnapshot: Codable, Hashable, Sendable {
        /// The provider name shown to the user.
        public var providerName: String
        /// The purpose, in the language the user saw.
        public var purpose: String
        /// The data sent, in the language the user saw.
        public var dataSent: [String]
        /// The data not sent, in the language the user saw.
        public var dataNotSent: [String]
        /// The app's privacy policy link at the time.
        public var appPrivacyPolicyURL: URL

        /// Creates a snapshot from already-resolved text.
        public init(
            providerName: String,
            purpose: String,
            dataSent: [String],
            dataNotSent: [String],
            appPrivacyPolicyURL: URL
        ) {
            self.providerName = providerName
            self.purpose = purpose
            self.dataSent = dataSent
            self.dataNotSent = dataNotSent
            self.appPrivacyPolicyURL = appPrivacyPolicyURL
        }

        /// Resolves a disclosure's text in the given locale.
        public init(_ disclosure: AIDataDisclosure, locale: Locale = .current) {
            func text(_ resource: LocalizedStringResource) -> String {
                var resource = resource
                resource.locale = locale
                return String(localized: resource)
            }
            self.init(
                providerName: disclosure.provider.displayName,
                purpose: text(disclosure.purpose),
                dataSent: disclosure.dataSent.map(text),
                dataNotSent: disclosure.dataNotSent.map(text),
                appPrivacyPolicyURL: disclosure.appPrivacyPolicyURL
            )
        }
    }

    /// A unique identifier for this record.
    public var id: UUID
    /// The ``AIProvider/id`` the decision is about.
    public var providerID: String
    /// What the user decided.
    public var decision: Decision
    /// The disclosure version the user saw.
    public var disclosureVersion: Int
    /// When the user decided.
    public var date: Date
    /// What the user saw.
    public var disclosure: DisclosureSnapshot

    /// Creates a record.
    public init(
        id: UUID = UUID(),
        providerID: String,
        decision: Decision,
        disclosureVersion: Int,
        date: Date,
        disclosure: DisclosureSnapshot
    ) {
        self.id = id
        self.providerID = providerID
        self.decision = decision
        self.disclosureVersion = disclosureVersion
        self.date = date
        self.disclosure = disclosure
    }
}
