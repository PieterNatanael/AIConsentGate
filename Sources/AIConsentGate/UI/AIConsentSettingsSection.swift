import SwiftUI

/// A settings section where users review and withdraw consent: one row per
/// provider, plus the consent history when ``AIConsentManager/keepsHistory`` is on.
///
/// Put it in your settings `Form` or `List`, inside a `NavigationStack`:
///
/// ```swift
/// NavigationStack {
///     Form {
///         AIConsentSettingsSection(consent)
///     }
/// }
/// ```
///
/// To match your other sections, give your own heading and footer views. Each
/// closure receives the kit's text, already translated, so you only style it:
///
/// ```swift
/// AIConsentSettingsSection(consent) { title in
///     MySectionHeading(title)
/// } footer: { note in
///     Text(note).font(.footnote)
/// }
/// ```
///
/// App Review guideline 5.1.1(ii) asks for "an easily accessible and
/// understandable way to withdraw consent"; this section is that way.
public struct AIConsentSettingsSection<Header: View, Footer: View>: View {
    private let manager: AIConsentManager
    private let header: (String) -> Header
    private let footer: (String) -> Footer

    /// Creates the section with your own heading and footer.
    ///
    /// - Parameters:
    ///   - manager: The app's consent manager.
    ///   - header: Builds the heading from the kit's title ("AI services").
    ///   - footer: Builds the footer from the kit's note about turning services off.
    public init(
        _ manager: AIConsentManager,
        @ViewBuilder header: @escaping (_ title: String) -> Header,
        @ViewBuilder footer: @escaping (_ note: String) -> Footer
    ) {
        self.manager = manager
        self.header = header
        self.footer = footer
    }

    public var body: some View {
        Section {
            ForEach(manager.disclosures, id: \.provider.id) { disclosure in
                NavigationLink {
                    AIConsentDetailView(manager, provider: disclosure.provider)
                } label: {
                    LabeledContent {
                        StatusText(status: manager.status(for: disclosure.provider))
                    } label: {
                        Text(verbatim: disclosure.provider.displayName)
                    }
                }
            }
            if manager.keepsHistory {
                NavigationLink {
                    AIConsentHistoryView(manager)
                } label: {
                    Text("Consent history", bundle: #bundle,
                         comment: "Settings row that opens the list of past consent decisions.")
                }
            }
        } header: {
            header(AIConsentSettingsText.title)
        } footer: {
            footer(AIConsentSettingsText.note)
        }
    }
}

extension AIConsentSettingsSection where Header == Text, Footer == Text {
    /// Creates the section with the kit's heading and footer.
    public init(_ manager: AIConsentManager) {
        self.init(manager) { Text(verbatim: $0) } footer: { Text(verbatim: $0) }
    }
}

extension AIConsentSettingsSection where Footer == Text {
    /// Creates the section with your own heading and the kit's footer.
    ///
    /// - Parameters:
    ///   - manager: The app's consent manager.
    ///   - header: Builds the heading from the kit's title ("AI services").
    public init(_ manager: AIConsentManager, @ViewBuilder header: @escaping (_ title: String) -> Header) {
        self.init(manager, header: header) { Text(verbatim: $0) }
    }
}

/// The section's heading and footer text, translated from the kit's catalog.
enum AIConsentSettingsText {
    static var title: String {
        String(localized: "AI services", bundle: #bundle,
               comment: "Settings section header for third-party AI consent.")
    }

    static var note: String {
        String(localized: "These services receive your data only after you allow it. Turn one off to stop sending data to it.",
               bundle: #bundle, comment: "Settings section footer explaining AI consent.")
    }
}

/// A short status, such as "Allowed" or "Off".
struct StatusText: View {
    let status: ConsentStatus

    var body: some View {
        switch status {
        case .granted:
            Text("Allowed", bundle: #bundle, comment: "Consent status: the user allowed sending data.")
        case .denied:
            Text("Off", bundle: #bundle, comment: "Consent status: the user declined or withdrew consent.")
        case .notDetermined:
            Text("Not asked yet", bundle: #bundle, comment: "Consent status: the user hasn't been asked.")
        case .outdated:
            Text("Needs review", bundle: #bundle, comment: "Consent status: what is shared changed since the user agreed.")
        }
    }
}

/// Everything about one provider: what is shared, the current status, and a
/// switch to allow or withdraw consent.
///
/// ``AIConsentSettingsSection`` links here. You can also show it on its own.
public struct AIConsentDetailView: View {
    private let manager: AIConsentManager
    private let provider: AIProvider

    @Environment(\.aiConsentAppearance) private var appearance

    /// Creates the detail page for a provider.
    public init(_ manager: AIConsentManager, provider: AIProvider) {
        self.manager = manager
        self.provider = provider
    }

    public var body: some View {
        ScrollView {
            if let disclosure = manager.disclosure(for: provider) {
                VStack(alignment: .leading, spacing: 24) {
                    Text(disclosure.purpose)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .leading, spacing: 8) {
                        Toggle(isOn: isAllowed) {
                            Text("Allow sending data", bundle: #bundle,
                                 comment: "Switch that allows or stops sending data to the AI provider.")
                        }
                        StatusDetail(status: manager.status(for: provider))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(16)
                    .background(.fill.quaternary, in: .rect(cornerRadius: 14))

                    DisclosureDetails(disclosure: disclosure)
                    PrivacyLinks(disclosure: disclosure)
                }
                .padding(24)
                .frame(maxWidth: 560, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
        .tint(appearance.tint)
        .navigationTitle(Text(verbatim: provider.displayName))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    /// Turning it on here counts as consent: the user is looking at the full
    /// disclosure on this page.
    private var isAllowed: Binding<Bool> {
        Binding(
            get: { manager.isGranted(for: provider) },
            set: { allowed in
                if allowed {
                    try? manager.grant(provider)
                } else {
                    manager.revoke(provider)
                }
            }
        )
    }
}

/// A sentence about the current status, with its date.
private struct StatusDetail: View {
    let status: ConsentStatus

    var body: some View {
        switch status {
        case .granted(_, let date):
            Text("Allowed on \(date, format: .dateTime.day().month().year()).", bundle: #bundle,
                 comment: "Consent status with date. %@ is the date the user allowed it.")
        case .denied(let date):
            Text("Off since \(date, format: .dateTime.day().month().year()). Nothing is sent.", bundle: #bundle,
                 comment: "Consent status with date. %@ is the date the user declined or withdrew.")
        case .notDetermined:
            Text("You haven't been asked yet. Nothing is sent.", bundle: #bundle,
                 comment: "Consent status when the user hasn't decided.")
        case .outdated:
            Text("What we send has changed since you agreed. Nothing is sent until you allow it again.", bundle: #bundle,
                 comment: "Consent status when the disclosure changed after the user agreed.")
        }
    }
}
