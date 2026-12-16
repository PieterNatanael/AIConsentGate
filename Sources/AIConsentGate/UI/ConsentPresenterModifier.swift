import SwiftUI

extension View {
    /// Shows the consent sheet whenever the gate needs the user's answer.
    ///
    /// Add it once, near the root of each window:
    ///
    /// ```swift
    /// ContentView()
    ///     .environment(consent)
    ///     .aiConsentPresenter(consent)
    /// ```
    ///
    /// Closing the sheet without choosing (swiping it down, pressing Escape)
    /// records nothing; the waiting call fails with ``AIConsentError/dismissed(_:)``.
    public func aiConsentPresenter(_ manager: AIConsentManager) -> some View {
        aiConsentPresenter(manager) { request, respond in
            AIConsentView(request: request, onDecision: respond)
        }
    }

    /// Shows your own view whenever the gate needs the user's answer.
    ///
    /// Call `respond` with ``ConsentDecision/granted`` or ``ConsentDecision/denied``
    /// from your buttons. Closing the sheet counts as ``ConsentDecision/dismissed``.
    public func aiConsentPresenter<SheetContent: View>(
        _ manager: AIConsentManager,
        @ViewBuilder content: @escaping (ConsentRequest, @escaping (ConsentDecision) -> Void) -> SheetContent
    ) -> some View {
        modifier(ConsentPresenterModifier(manager: manager, sheetContent: content))
    }
}

struct ConsentPresenterModifier<SheetContent: View>: ViewModifier {
    let manager: AIConsentManager
    let sheetContent: (ConsentRequest, @escaping (ConsentDecision) -> Void) -> SheetContent

    func body(content: Content) -> some View {
        content
            .sheet(item: currentRequest) { request in
                sheetContent(request) { decision in
                    manager.resolve(request, with: decision)
                }
                // However the sheet goes away, an unanswered request counts as
                // dismissed. Answered requests are ignored by `resolve`.
                .onDisappear { manager.resolve(request, with: .dismissed) }
            }
            .onAppear { manager.attachPresenter() }
            .onDisappear { manager.detachPresenter() }
    }

    /// SwiftUI only sets this to `nil` when the user closes the sheet.
    private var currentRequest: Binding<ConsentRequest?> {
        Binding(
            get: { manager.currentRequest },
            set: { newValue in
                if newValue == nil, let shown = manager.currentRequest {
                    manager.resolve(shown, with: .dismissed)
                }
            }
        )
    }
}
