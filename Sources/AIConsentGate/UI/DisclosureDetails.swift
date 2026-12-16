import SwiftUI

/// What is sent, what is not, and the privacy links. Shared by the consent
/// screen and the settings detail page so both always say the same thing.
struct DisclosureDetails: View {
    let disclosure: AIDataDisclosure

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            DisclosureList(
                items: disclosure.dataSent,
                systemImage: "arrow.up.circle.fill",
                iconStyle: AnyShapeStyle(.tint)
            ) {
                Text("What is sent", bundle: #bundle,
                     comment: "Heading above the list of data sent to the AI provider.")
            }
            if !disclosure.dataNotSent.isEmpty {
                DisclosureList(
                    items: disclosure.dataNotSent,
                    systemImage: "lock.fill",
                    iconStyle: AnyShapeStyle(.secondary)
                ) {
                    Text("What is not sent", bundle: #bundle,
                         comment: "Heading above the list of data that stays private.")
                }
            }
        }
    }
}

/// A titled card with one row per item.
private struct DisclosureList<Title: View>: View {
    let items: [LocalizedStringResource]
    let systemImage: String
    let iconStyle: AnyShapeStyle
    @ViewBuilder let title: Title

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            title
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            ForEach(items.indices, id: \.self) { index in
                Label {
                    Text(items[index])
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: systemImage)
                        .foregroundStyle(iconStyle)
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(.fill.quaternary, in: .rect(cornerRadius: 14))
        .accessibilityElement(children: .contain)
    }
}

/// Links to the app's and the provider's privacy policies.
struct PrivacyLinks: View {
    let disclosure: AIDataDisclosure

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Link(destination: disclosure.appPrivacyPolicyURL) {
                Text("Our privacy policy", bundle: #bundle,
                     comment: "Link to the app's privacy policy.")
            }
            if let url = disclosure.provider.privacyPolicyURL {
                Link(destination: url) {
                    Text("\(disclosure.provider.company) privacy policy", bundle: #bundle,
                         comment: "Link to the AI provider's privacy policy. %@ is the company name, for example Anthropic.")
                }
            }
        }
        .font(.callout)
    }
}
