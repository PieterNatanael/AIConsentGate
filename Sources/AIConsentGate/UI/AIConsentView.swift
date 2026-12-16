import SwiftUI

/// The consent screen: who receives the data, what is sent and why, what is
/// not sent, and two equally weighted choices.
///
/// The presenter from `aiConsentPresenter(_:)` shows it for you. You can also
/// show it yourself, for example in onboarding.
public struct AIConsentView: View {
    private let request: ConsentRequest
    private let onDecision: (ConsentDecision) -> Void

    /// Creates the consent screen for a request.
    ///
    /// - Parameters:
    ///   - request: What to ask about.
    ///   - onDecision: Called with ``ConsentDecision/granted`` or ``ConsentDecision/denied``.
    public init(request: ConsentRequest, onDecision: @escaping (ConsentDecision) -> Void) {
        self.request = request
        self.onDecision = onDecision
    }

    private var disclosure: AIDataDisclosure { request.disclosure }

    public var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    section("What is sent", items: disclosure.dataSent, systemImage: "arrow.up.circle")
                    if !disclosure.dataNotSent.isEmpty {
                        section("What is not sent", items: disclosure.dataNotSent, systemImage: "lock.circle")
                    }
                    links
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            buttons
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Send data to", bundle: .module)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(verbatim: disclosure.provider.displayName)
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            if case .outdated = request.previousStatus {
                Text("What we send has changed since you last agreed.", bundle: .module)
                    .font(.callout.weight(.semibold))
            }
            Text(disclosure.purpose)
                .font(.body)
        }
    }

    private func section(_ title: LocalizedStringKey, items: [LocalizedStringResource], systemImage: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label {
                Text(title, bundle: .module)
            } icon: {
                Image(systemName: systemImage)
            }
            .font(.headline)
            .accessibilityAddTraits(.isHeader)
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                Text(item)
                    .padding(.leading, 4)
            }
        }
    }

    private var links: some View {
        VStack(alignment: .leading, spacing: 8) {
            Link(destination: disclosure.appPrivacyPolicyURL) {
                Text("Our privacy policy", bundle: .module)
            }
            if let providerURL = disclosure.provider.privacyPolicyURL {
                Link(destination: providerURL) {
                    Text("\(disclosure.provider.company) privacy policy", bundle: .module)
                }
            }
        }
        .font(.callout)
    }

    private var buttons: some View {
        HStack(spacing: 12) {
            Button {
                onDecision(.denied)
            } label: {
                Text("Not now", bundle: .module).frame(maxWidth: .infinity)
            }
            Button {
                onDecision(.granted)
            } label: {
                Text("Allow", bundle: .module).frame(maxWidth: .infinity)
            }
        }
        // Same style and size for both, so neither choice is pushed.
        .buttonStyle(.bordered)
        .controlSize(.large)
        .padding(24)
    }
}
