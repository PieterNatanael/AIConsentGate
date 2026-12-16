import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Whether Apple's on-device model can answer right now, and if not, why.
///
/// Every case has a user-facing ``explanation`` (English and Indonesian
/// included), so you can tell users what to do instead of failing silently.
public enum OnDeviceAvailability: Hashable, Sendable {
    /// The model is ready.
    case available
    /// This device can't run Apple Intelligence.
    case deviceNotEligible
    /// The device supports it, but the user hasn't turned on Apple Intelligence.
    case appleIntelligenceNotEnabled
    /// The model is still downloading or getting ready. Try again later.
    case modelNotReady
    /// The model doesn't support this language, for example Indonesian.
    case unsupportedLanguage(Locale.Language)
    /// The system is older than iOS, macOS or visionOS 26.
    case unsupportedOS
    /// Unavailable for a reason this version of the kit doesn't know about.
    case unavailable

    /// Whether the on-device model can be used.
    public var isAvailable: Bool {
        self == .available
    }

    /// A short, plain explanation to show users.
    public var explanation: LocalizedStringResource {
        switch self {
        case .available:
            LocalizedStringResource("Apple Intelligence on this device is ready.",
                                    bundle: .atURL(#bundle.bundleURL),
                                    comment: "On-device AI status: ready.")
        case .deviceNotEligible:
            LocalizedStringResource("This device doesn't support Apple Intelligence.",
                                    bundle: .atURL(#bundle.bundleURL),
                                    comment: "On-device AI status: hardware not supported.")
        case .appleIntelligenceNotEnabled:
            LocalizedStringResource("Turn on Apple Intelligence in Settings to use this feature on your device.",
                                    bundle: .atURL(#bundle.bundleURL),
                                    comment: "On-device AI status: the user hasn't enabled Apple Intelligence.")
        case .modelNotReady:
            LocalizedStringResource("Apple Intelligence is still getting ready. Try again later.",
                                    bundle: .atURL(#bundle.bundleURL),
                                    comment: "On-device AI status: the model is downloading.")
        case .unsupportedLanguage:
            LocalizedStringResource("Apple Intelligence doesn't support your language yet.",
                                    bundle: .atURL(#bundle.bundleURL),
                                    comment: "On-device AI status: the user's language isn't supported.")
        case .unsupportedOS:
            LocalizedStringResource("Update your device's software to use this feature on your device.",
                                    bundle: .atURL(#bundle.bundleURL),
                                    comment: "On-device AI status: the OS is too old.")
        case .unavailable:
            LocalizedStringResource("On-device AI isn't available right now.",
                                    bundle: .atURL(#bundle.bundleURL),
                                    comment: "On-device AI status: unavailable for an unknown reason.")
        }
    }
}

#if canImport(FoundationModels)
@available(iOS 26, macOS 26, visionOS 26, *)
extension OnDeviceAvailability {
    /// Maps the framework's availability and language support to a single answer.
    /// Device and settings problems come first, because they need a different fix
    /// than an unsupported language.
    init(_ availability: SystemLanguageModel.Availability, supportsLocale: Bool, language: Locale.Language) {
        switch availability {
        case .available:
            self = supportsLocale ? .available : .unsupportedLanguage(language)
        case .unavailable(.deviceNotEligible):
            self = .deviceNotEligible
        case .unavailable(.appleIntelligenceNotEnabled):
            self = .appleIntelligenceNotEnabled
        case .unavailable(.modelNotReady):
            self = .modelNotReady
        case .unavailable:
            self = .unavailable
        @unknown default:
            self = .unavailable
        }
    }
}
#endif
