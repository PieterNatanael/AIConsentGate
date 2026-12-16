import SwiftUI

/// Branding and wording for the consent screen and settings.
///
/// Every property is optional; anything you leave `nil` uses the kit's
/// default, which is already translated.
///
/// ```swift
/// ContentView()
///     .aiConsentPresenter(consent)
///     .aiConsentAppearance(.init(
///         icon: Image("AppIconSmall"),
///         tint: .indigo,
///         footnote: "Change this anytime in Settings › AI."
///     ))
/// ```
///
/// Keep your wording honest and specific. App Review looks for a clear
/// statement of what is shared and with whom.
public struct AIConsentAppearance: Sendable {
    /// An image shown at the top of the consent screen, such as your app icon.
    /// `nil` shows a neutral symbol.
    public var icon: Image?

    /// The tint for buttons and links. `nil` uses the app's accent color.
    public var tint: Color?

    /// Replaces the line above the provider name ("Allow sending data to").
    public var title: LocalizedStringResource?

    /// Replaces the text below the details ("You can change this anytime in Settings.").
    public var footnote: LocalizedStringResource?

    /// Replaces "Allow".
    public var allowLabel: LocalizedStringResource?

    /// Replaces "Not now".
    public var declineLabel: LocalizedStringResource?

    /// Creates an appearance. Leave anything `nil` to use the default.
    public init(
        icon: Image? = nil,
        tint: Color? = nil,
        title: LocalizedStringResource? = nil,
        footnote: LocalizedStringResource? = nil,
        allowLabel: LocalizedStringResource? = nil,
        declineLabel: LocalizedStringResource? = nil
    ) {
        self.icon = icon
        self.tint = tint
        self.title = title
        self.footnote = footnote
        self.allowLabel = allowLabel
        self.declineLabel = declineLabel
    }

    /// The kit's defaults.
    public static let `default` = AIConsentAppearance()
}

extension EnvironmentValues {
    /// The appearance used by the kit's views.
    @Entry public var aiConsentAppearance: AIConsentAppearance = .default
}

extension View {
    /// Sets the branding and wording of the consent screen and settings views
    /// inside this view.
    public func aiConsentAppearance(_ appearance: AIConsentAppearance) -> some View {
        environment(\.aiConsentAppearance, appearance)
    }
}
