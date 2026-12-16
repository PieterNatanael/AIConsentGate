import Foundation

/// The user's current consent for one ``AIProvider``.
public enum ConsentStatus: Hashable, Sendable {
    /// The user hasn't decided yet. Closing the consent sheet without choosing
    /// keeps this status.
    case notDetermined

    /// The user allowed sending data, under the current disclosure version.
    case granted(version: Int, date: Date)

    /// The user chose "Not now" or withdrew consent in settings.
    /// The gate never asks again on its own; the user has to turn it back on.
    case denied(date: Date)

    /// The user agreed to an older disclosure version. Data must not be sent
    /// until they agree to the current one.
    case outdated(grantedVersion: Int)

    /// Whether data may be sent to the provider right now.
    public var allowsSending: Bool {
        if case .granted = self { return true }
        return false
    }
}
