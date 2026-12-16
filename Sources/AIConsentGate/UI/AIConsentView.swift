import SwiftUI

/// The consent screen: who receives the data, why, what is and isn't sent,
/// and two equally weighted choices.
///
/// The presenter from `aiConsentPresenter(_:)` shows it for you. You can also
/// show it yourself, for example during onboarding.
///
/// Design rules it follows, so it stays free of dark patterns:
/// - The provider's name is the largest text on screen.
/// - "Not now" and "Allow" have the same style and size; nothing is preselected.
/// - Closing the screen records nothing.
public struct AIConsentView: View {
    private let request: ConsentRequest
    private let onDecision: (ConsentDecision) -> Void

    @Environment(\.aiConsentAppearance) private var appearance

    /// Creates the consent screen for a request.
    ///
    /// - Parameters:
    ///   - request: What to ask about.
    ///   - onDecision: Called with ``ConsentDecision/granted`` or ``ConsentDecision/denied``.
    public init(request: ConsentRequest, onDecision: @escaping (ConsentDecision) -> Void) {
        self.request = request
        self.onDecision = onDecision
    }

    public var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    ConsentHeader(request: request, appearance: appearance)
                    DisclosureDetails(disclosure: request.disclosure)
                    footer
                }
                .padding(24)
                .frame(maxWidth: 560, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)

            Divider()
            ConsentButtons(provider: request.provider, appearance: appearance, onDecision: onDecision)
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
                .frame(maxWidth: 560)
        }
        .tint(appearance.tint)
        #if os(macOS)
        .frame(minWidth: 440, idealWidth: 480, minHeight: 520, idealHeight: 620)
        #endif
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 12) {
            Group {
                if let footnote = appearance.footnote {
                    Text(footnote)
                } else {
                    Text("You can change this anytime in Settings.", bundle: #bundle,
                         comment: "Note under the consent details, telling users consent can be withdrawn.")
                }
            }
            .font(.footnote)
            .foregroundStyle(.secondary)

            PrivacyLinks(disclosure: request.disclosure)
        }
    }
}

/// Icon, provider name and purpose.
private struct ConsentHeader: View {
    let request: ConsentRequest
    let appearance: AIConsentAppearance

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            icon
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Group {
                    if let title = appearance.title {
                        Text(title)
                    } else {
                        Text("Allow sending data to", bundle: #bundle,
                             comment: "Shown above the AI provider's name on the consent screen.")
                    }
                }
                .font(.title3)
                .foregroundStyle(.secondary)

                Text(verbatim: request.provider.displayName)
                    .font(.largeTitle.bold())
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            if case .outdated = request.previousStatus {
                Label {
                    Text("What we send has changed since you last agreed. Please review it again.", bundle: #bundle,
                         comment: "Notice on the consent screen when the disclosure was updated.")
                } icon: {
                    Image(systemName: "exclamationmark.circle.fill")
                        .foregroundStyle(.orange)
                        .accessibilityHidden(true)
                }
                .font(.callout.weight(.medium))
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.orange.opacity(0.15), in: .rect(cornerRadius: 12))
            }

            Text(request.disclosure.purpose)
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private var icon: some View {
        if let image = appearance.icon {
            image
                .resizable()
                .scaledToFit()
                .frame(width: 56, height: 56)
                .clipShape(.rect(cornerRadius: 13))
        } else {
            Image(systemName: "sparkles")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(.tint)
                .frame(width: 56, height: 56)
                .background(.tint.opacity(0.15), in: .rect(cornerRadius: 13))
        }
    }
}

/// "Not now" and "Allow": same style, same size. Stacked when text is large.
private struct ConsentButtons: View {
    let provider: AIProvider
    let appearance: AIConsentAppearance
    let onDecision: (ConsentDecision) -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { buttons }
            VStack(spacing: 12) { buttons }
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
    }

    @ViewBuilder private var buttons: some View {
        Button {
            onDecision(.denied)
        } label: {
            label(appearance.declineLabel) {
                Text("Not now", bundle: #bundle,
                     comment: "Button that declines sending data to the AI provider.")
            }
        }
        .accessibilityHint(Text("Nothing is sent to \(provider.displayName).", bundle: #bundle,
                                comment: "VoiceOver hint for Not now. %@ is the provider, for example Anthropic (Claude)."))

        Button {
            onDecision(.granted)
        } label: {
            label(appearance.allowLabel) {
                Text("Allow", bundle: #bundle,
                     comment: "Button that allows sending data to the AI provider.")
            }
        }
        .accessibilityHint(Text("Sends the data listed above to \(provider.displayName).", bundle: #bundle,
                                comment: "VoiceOver hint for Allow. %@ is the provider, for example Anthropic (Claude)."))
    }

    private func label(_ custom: LocalizedStringResource?, default text: () -> Text) -> some View {
        Group {
            if let custom { Text(custom) } else { text() }
        }
        .frame(maxWidth: .infinity)
    }
}
