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
/// On macOS the rows open their pages in a sheet with a Done button instead,
/// so the section also works in a `Settings` window, which has no back button.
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
                PageRow(title: Text(verbatim: disclosure.provider.displayName)) {
                    LabeledContent {
                        StatusText(status: manager.status(for: disclosure.provider))
                    } label: {
                        Text(verbatim: disclosure.provider.displayName)
                    }
                } page: {
                    AIConsentDetailView(manager, provider: disclosure.provider)
                }
            }
            if manager.keepsHistory {
                PageRow(title: Text("Consent history", bundle: #bundle,
                                    comment: "Title of the consent history screen.")) {
                    Text("Consent history", bundle: #bundle,
                         comment: "Settings row that opens the list of past consent decisions.")
                } page: {
                    AIConsentHistoryView(manager)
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

/// A settings row that opens a page.
///
/// On iOS and visionOS it pushes the page onto the surrounding
/// `NavigationStack`. On macOS it opens the page in a sheet with a Done
/// button: a Mac `Settings` window keeps its toolbar for the tabs and shows no
/// back button, so a pushed page there would leave the user stuck on it.
struct PageRow<Label: View, Page: View>: View {
    let title: Text
    @ViewBuilder let label: Label
    @ViewBuilder let page: () -> Page

    #if os(macOS)
    @State private var isShowingPage = false
    #endif

    var body: some View {
        #if os(macOS)
        Button {
            isShowingPage = true
        } label: {
            HStack {
                label
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $isShowingPage) {
            PageSheet(title: title, page: page)
        }
        #else
        NavigationLink(destination: page) { label }
        #endif
    }
}

#if os(macOS)
/// A page from the settings section, in a sheet: its title, the page, and a
/// Done button (Return or Esc closes it too).
struct PageSheet<Page: View>: View {
    let title: Text
    let page: () -> Page

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            title
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .padding(.vertical, 12)
                .padding(.horizontal, 20)
            Divider()
            page()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .environment(\.aiConsentIsInSheet, true)
            Divider()
            HStack {
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Text("Done", bundle: #bundle, comment: "Closes a consent page opened from the settings section.")
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding(12)
        }
        .frame(minWidth: 420, idealWidth: 520, minHeight: 300, idealHeight: 520)
        .onExitCommand { dismiss() }
    }
}
#endif

extension EnvironmentValues {
    /// True inside the macOS sheet the settings section opens, where the
    /// page's toolbar isn't shown.
    @Entry var aiConsentIsInSheet = false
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
