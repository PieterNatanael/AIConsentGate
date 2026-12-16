import Foundation

/// What the user agrees to before data is sent to an ``AIProvider``.
///
/// Write it in plain language. It is shown on the consent screen and saved in
/// the consent history.
///
/// Raise ``version`` whenever what you send changes in a way the user should
/// know about (more data, a new purpose). Users who agreed to an older version
/// are asked again; see ``ConsentStatus/outdated(grantedVersion:)``.
public struct AIDataDisclosure: Equatable, Sendable {
    /// Who receives the data.
    public var provider: AIProvider

    /// The disclosure version. Start at 1 and only ever increase it.
    public var version: Int

    /// Why the data is sent, for example "To summarize text you select."
    public var purpose: LocalizedStringResource

    /// Each kind of data that is sent, for example "The text you select."
    public var dataSent: [LocalizedStringResource]

    /// Data that is not sent, to reassure users, for example "Your name or email."
    public var dataNotSent: [LocalizedStringResource]

    /// Your app's privacy policy, linked from the consent screen.
    /// App Review expects it to name the AI provider.
    public var appPrivacyPolicyURL: URL

    /// Creates a disclosure.
    public init(
        provider: AIProvider,
        version: Int,
        purpose: LocalizedStringResource,
        dataSent: [LocalizedStringResource],
        dataNotSent: [LocalizedStringResource] = [],
        appPrivacyPolicyURL: URL
    ) {
        precondition(version >= 1, "Disclosure versions start at 1.")
        self.provider = provider
        self.version = version
        self.purpose = purpose
        self.dataSent = dataSent
        self.dataNotSent = dataNotSent
        self.appPrivacyPolicyURL = appPrivacyPolicyURL
    }
}
