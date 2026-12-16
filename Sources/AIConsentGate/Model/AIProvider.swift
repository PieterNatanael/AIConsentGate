import Foundation

/// A third-party AI service that may receive the user's data.
///
/// The consent screen shows ``displayName`` prominently, so users see exactly
/// who receives their data, for example "Anthropic (Claude)".
///
/// Use a built-in provider or create your own:
///
/// ```swift
/// let mistral = AIProvider(
///     id: "mistral",
///     company: "Mistral AI",
///     product: "Le Chat",
///     privacyPolicyURL: URL(string: "https://mistral.ai/terms#privacy-policy")
/// )
/// ```
public struct AIProvider: Hashable, Sendable, Identifiable {
    /// A stable identifier used to store consent. Never change it after release,
    /// or users who already decided are asked again.
    public let id: String

    /// The company that runs the service, for example "Anthropic".
    public var company: String

    /// The product or model family users may know better, for example "Claude".
    public var product: String?

    /// The provider's own privacy policy, linked from the consent screen.
    public var privacyPolicyURL: URL?

    /// Creates a provider.
    ///
    /// - Parameters:
    ///   - id: A stable identifier used to store consent.
    ///   - company: The company that runs the service. Brand names are not translated.
    ///   - product: The product users may know better, if any.
    ///   - privacyPolicyURL: The provider's privacy policy.
    public init(id: String, company: String, product: String? = nil, privacyPolicyURL: URL? = nil) {
        self.id = id
        self.company = company
        self.product = product
        self.privacyPolicyURL = privacyPolicyURL
    }

    /// The name shown to users: the company, followed by the product in
    /// parentheses when there is one. For example "Anthropic (Claude)".
    public var displayName: String {
        guard let product, !product.isEmpty, product != company else { return company }
        return "\(company) (\(product))"
    }
}

extension AIProvider {
    /// Anthropic (Claude).
    public static let anthropic = AIProvider(
        id: "anthropic",
        company: "Anthropic",
        product: "Claude",
        privacyPolicyURL: URL(string: "https://www.anthropic.com/legal/privacy")
    )

    /// OpenAI (ChatGPT).
    public static let openAI = AIProvider(
        id: "openai",
        company: "OpenAI",
        product: "ChatGPT",
        privacyPolicyURL: URL(string: "https://openai.com/policies/privacy-policy/")
    )

    /// Google (Gemini).
    public static let google = AIProvider(
        id: "google",
        company: "Google",
        product: "Gemini",
        privacyPolicyURL: URL(string: "https://policies.google.com/privacy")
    )
}
