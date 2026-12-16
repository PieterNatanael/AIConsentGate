import AIConsentGate
import Foundation

/// Which AI produced an answer.
public enum AIAnswerSource: Hashable, Sendable {
    /// The cloud provider, with the user's consent.
    case cloud(AIProvider)
    /// Apple's on-device model. Nothing left the device.
    case onDevice
}

/// A result and where it came from, so your UI can say "Answered on device".
public struct AIAnswer<Value> {
    /// The result.
    public let value: Value
    /// Which AI produced it.
    public let source: AIAnswerSource
}

extension AIAnswer: Sendable where Value: Sendable {}
extension AIAnswer: Equatable where Value: Equatable {}

/// Neither AI could run: the user didn't allow the cloud provider and the
/// on-device model isn't available.
public struct AIUnavailableError: Error, Hashable, Sendable {
    /// Why the cloud call didn't run (declined or dismissed).
    public let consent: AIConsentError
    /// Why the on-device model couldn't run. Show its `explanation` to users.
    public let onDevice: OnDeviceAvailability
}

extension AIConsentManager {
    /// Runs `cloud` if the user allows sending data to `provider`; otherwise
    /// runs `onDevice`, so the feature keeps working without data leaving the device.
    ///
    /// ```swift
    /// let answer = try await consent.requireConsent(for: .anthropic) {
    ///     try await claude.summarize(text)
    /// } orOnDevice: {
    ///     try await OnDeviceModel(instructions: "Summarize.").respond(to: text)
    /// }
    /// show(answer.value, onDevice: answer.source == .onDevice)
    /// ```
    ///
    /// The on-device path is used when the user chose Not now (now or earlier)
    /// or closed the consent sheet. It never asks again after a Not now.
    ///
    /// This also helps with App Review guideline 5.1.1(ii): paid features
    /// shouldn't stop working because the user declined to share data.
    ///
    /// - Parameter locale: The language of the user's input, used to check
    ///   on-device support.
    /// - Throws: ``AIUnavailableError`` if neither AI can run, other
    ///   `AIConsentError`s (such as `.noPresenter`), `CancellationError`, or
    ///   errors from the closure that ran.
    public func requireConsent<T>(
        for provider: AIProvider,
        locale: Locale = .current,
        isolation: isolated (any Actor)? = #isolation,
        _ cloud: () async throws -> T,
        orOnDevice onDevice: () async throws -> T
    ) async throws -> AIAnswer<T> {
        try await requireConsent(
            for: provider,
            isolation: isolation,
            cloud,
            orOnDevice: onDevice,
            onDeviceAvailability: { OnDeviceModel().availability(for: locale) }
        )
    }

    /// The same, with the availability check injectable for tests.
    func requireConsent<T>(
        for provider: AIProvider,
        isolation: isolated (any Actor)? = #isolation,
        _ cloud: () async throws -> T,
        orOnDevice onDevice: () async throws -> T,
        onDeviceAvailability: () -> OnDeviceAvailability
    ) async throws -> AIAnswer<T> {
        do {
            try await ensureConsent(for: provider)
        } catch let error as AIConsentError {
            switch error {
            case .declined, .dismissed:
                let availability = onDeviceAvailability()
                guard availability.isAvailable else {
                    throw AIUnavailableError(consent: error, onDevice: availability)
                }
                return AIAnswer(value: try await onDevice(), source: .onDevice)
            case .noPresenter, .unknownProvider:
                throw error
            }
        }
        return AIAnswer(value: try await cloud(), source: .cloud(provider))
    }
}
