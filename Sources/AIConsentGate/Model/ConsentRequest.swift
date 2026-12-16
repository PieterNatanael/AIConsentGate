import Foundation

/// A pending question to the user: may data be sent to this provider?
///
/// The built-in presenter shows ``AIConsentView`` for each request. To show
/// your own UI instead, read ``AIConsentManager/currentRequest`` and answer
/// with ``AIConsentManager/resolve(_:with:)``.
public struct ConsentRequest: Identifiable, Equatable, Sendable {
    /// A unique identifier for this request.
    public let id: UUID

    /// What to show the user.
    public let disclosure: AIDataDisclosure

    /// The status before asking. ``ConsentStatus/outdated(grantedVersion:)``
    /// means the user agreed before and the disclosure has changed since.
    public let previousStatus: ConsentStatus

    /// Who receives the data.
    public var provider: AIProvider { disclosure.provider }

    init(disclosure: AIDataDisclosure, previousStatus: ConsentStatus) {
        self.id = UUID()
        self.disclosure = disclosure
        self.previousStatus = previousStatus
    }
}

/// The user's answer to a ``ConsentRequest``.
public enum ConsentDecision: Hashable, Sendable {
    /// The user tapped Allow. Recorded as granted.
    case granted
    /// The user tapped Not now. Recorded as denied.
    case denied
    /// The user closed the sheet without choosing. Nothing is recorded.
    case dismissed
}
