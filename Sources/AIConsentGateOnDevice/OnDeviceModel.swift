import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// A small wrapper around Apple's on-device model (the Foundation Models
/// framework). Nothing you send it leaves the device.
///
/// ```swift
/// let model = OnDeviceModel(instructions: "Summarize in two sentences.")
/// if model.availability().isAvailable {
///     let summary = try await model.respond(to: text)
/// }
/// ```
///
/// Each call to ``respond(to:)`` starts a fresh session, so earlier prompts
/// are never mixed in. For conversations or structured output, use
/// `LanguageModelSession` from Foundation Models directly.
///
/// This type uses only the on-device model, never Private Cloud Compute, so
/// "your data stays on this device" remains true.
public struct OnDeviceModel: Sendable {
    /// Instructions given to the model before every prompt.
    public var instructions: String?

    /// Creates a model wrapper.
    ///
    /// - Parameter instructions: How the model should behave, for example
    ///   "Summarize in plain language." Write instructions in a supported language.
    public init(instructions: String? = nil) {
        self.instructions = instructions
    }

    /// Whether the model can answer prompts written in `locale`'s language.
    ///
    /// Call it right before offering the feature; availability changes when
    /// the model finishes downloading or the user changes settings.
    public func availability(for locale: Locale = .current) -> OnDeviceAvailability {
        #if canImport(FoundationModels)
        if #available(iOS 26, macOS 26, visionOS 26, *) {
            let model = SystemLanguageModel.default
            let availability = model.availability
            // Read the language list only when the model is available. We use
            // `supportedLanguages` rather than `supportsLocale(_:)`: the latter
            // is missing from early iOS 26 builds even though the SDK marks it
            // 26.0, and calling it there crashes.
            let supported = availability == .available
                && Self.supports(locale.language, in: model.supportedLanguages)
            return OnDeviceAvailability(availability, supportsLocale: supported, language: locale.language)
        }
        #endif
        return .unsupportedOS
    }

    /// Whether `language` is in `supported`, matching on language code and,
    /// when both name one, script. Regions are ignored: a model that speaks
    /// English handles en-ID as well as en-US.
    static func supports(_ language: Locale.Language, in supported: Set<Locale.Language>) -> Bool {
        guard let code = language.languageCode else { return false }
        return supported.contains { candidate in
            guard candidate.languageCode == code else { return false }
            guard let script = language.script, let candidateScript = candidate.script else { return true }
            return script == candidateScript
        }
    }

    /// Generates a text reply on the device.
    ///
    /// - Parameters:
    ///   - prompt: The user's request.
    ///   - locale: The language of the prompt, used to check support. Defaults
    ///     to the user's current locale.
    /// - Throws: ``OnDeviceModelError/unavailable(_:)`` if the model can't be
    ///   used, or the framework's `LanguageModelSession.GenerationError`.
    public func respond(to prompt: String, locale: Locale = .current) async throws -> String {
        let availability = availability(for: locale)
        guard availability.isAvailable else {
            throw OnDeviceModelError.unavailable(availability)
        }
        #if canImport(FoundationModels)
        if #available(iOS 26, macOS 26, visionOS 26, *) {
            let session = LanguageModelSession(instructions: instructions)
            return try await session.respond(to: prompt).content
        }
        #endif
        throw OnDeviceModelError.unavailable(.unsupportedOS)
    }
}

/// Why ``OnDeviceModel`` couldn't answer.
public enum OnDeviceModelError: Error, Hashable, Sendable {
    /// The model can't be used right now. The associated value says why and
    /// has a user-facing explanation.
    case unavailable(OnDeviceAvailability)
}
