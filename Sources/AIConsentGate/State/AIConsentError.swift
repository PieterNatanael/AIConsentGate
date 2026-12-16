import Foundation

/// Why a gated AI call did not run.
public enum AIConsentError: Error, Hashable, Sendable {
    /// The user chose "Not now", now or earlier. The call did not run.
    case declined(AIProvider)

    /// The user closed the consent sheet without choosing. Nothing was
    /// recorded, so they are asked again next time.
    case dismissed(AIProvider)

    /// Consent is needed but no consent sheet can be shown. Add
    /// `.aiConsentPresenter(_:)` near the root of your view hierarchy.
    case noPresenter

    /// The provider has no ``AIDataDisclosure`` in the ``AIConsentManager``.
    case unknownProvider(AIProvider)
}
