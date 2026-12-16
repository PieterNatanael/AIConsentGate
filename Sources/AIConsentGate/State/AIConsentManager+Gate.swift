import Foundation

extension AIConsentManager {
    // MARK: - The gate

    /// Runs `operation` only if the user has allowed sending data to `provider`.
    ///
    /// ```swift
    /// let summary = try await consent.requireConsent(for: .anthropic) {
    ///     try await claude.summarize(text)
    /// }
    /// ```
    ///
    /// - If the user already allowed it, `operation` runs right away.
    /// - If they haven't decided, or the disclosure changed since they agreed,
    ///   the consent sheet appears and the call waits for their answer.
    /// - If they said Not now, the call fails at once. The sheet is not shown
    ///   again; offer a button that calls ``requestConsent(for:)`` instead.
    ///
    /// `operation` runs in the caller's isolation, so it can be any async work.
    ///
    /// - Throws: ``AIConsentError`` if consent is missing, or `CancellationError`
    ///   if the task is cancelled while waiting. Errors from `operation` are rethrown.
    public func requireConsent<T>(
        for provider: AIProvider,
        isolation: isolated (any Actor)? = #isolation,
        _ operation: () async throws -> T
    ) async throws -> T {
        try await ensureConsent(for: provider)
        return try await operation()
    }

    /// Makes sure the user has allowed sending data to `provider`, asking them
    /// if needed. Returns normally only when sending is allowed.
    ///
    /// Use it when the AI call can't be wrapped in a closure. See
    /// ``requireConsent(for:isolation:_:)`` for the rules.
    ///
    /// - Throws: ``AIConsentError/declined(_:)``, ``AIConsentError/dismissed(_:)``,
    ///   ``AIConsentError/noPresenter``, ``AIConsentError/unknownProvider(_:)``,
    ///   or `CancellationError`.
    public func ensureConsent(for provider: AIProvider) async throws {
        guard let disclosure = disclosure(for: provider) else {
            throw AIConsentError.unknownProvider(provider)
        }
        let status = status(for: provider)
        switch status {
        case .granted:
            return
        case .denied:
            throw AIConsentError.declined(provider)
        case .notDetermined, .outdated:
            switch try await ask(disclosure, previousStatus: status) {
            case .granted: return
            case .denied: throw AIConsentError.declined(provider)
            case .dismissed: throw AIConsentError.dismissed(provider)
            }
        }
    }

    /// Shows the consent sheet because the user asked for it, for example from
    /// a "Turn on cloud AI" button after they declined earlier.
    ///
    /// - Returns: `true` if sending is allowed afterwards. `false` if the user
    ///   declined or closed the sheet, or no sheet could be shown.
    @discardableResult
    public func requestConsent(for provider: AIProvider) async -> Bool {
        guard let disclosure = disclosure(for: provider) else { return false }
        let status = status(for: provider)
        if status.allowsSending { return true }
        return (try? await ask(disclosure, previousStatus: status)) == .granted
    }

    // MARK: - Answering requests

    /// The request the presenter should show now, if any.
    public var currentRequest: ConsentRequest? {
        pendingRequests.first
    }

    /// Answers a request: records the decision (nothing for
    /// ``ConsentDecision/dismissed``) and resumes every caller waiting on it.
    ///
    /// Requests that were already answered are ignored, so it's safe to call
    /// this from both a button and the sheet's dismissal.
    public func resolve(_ request: ConsentRequest, with decision: ConsentDecision) {
        guard let index = pendingRequests.firstIndex(where: { $0.id == request.id }) else { return }
        pendingRequests.remove(at: index)

        switch decision {
        case .granted: try? grant(request.provider)
        case .denied: try? deny(request.provider)
        case .dismissed: break
        }

        for continuation in (waiters.removeValue(forKey: request.id) ?? [:]).values {
            continuation.resume(returning: decision)
        }
    }

    // MARK: - Presenters

    func attachPresenter() {
        presenterCount += 1
    }

    func detachPresenter() {
        presenterCount = max(0, presenterCount - 1)
    }

    // MARK: - Private

    /// Queues a request (or joins one already queued for the same provider)
    /// and waits for the user's answer.
    private func ask(_ disclosure: AIDataDisclosure, previousStatus: ConsentStatus) async throws -> ConsentDecision {
        try await waitForPresenter()

        let request: ConsentRequest
        if let existing = pendingRequests.first(where: { $0.provider.id == disclosure.provider.id }) {
            request = existing
        } else {
            request = ConsentRequest(disclosure: disclosure, previousStatus: previousStatus)
            pendingRequests.append(request)
        }

        let waiterID = UUID()
        let decision = await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                waiters[request.id, default: [:]][waiterID] = continuation
            }
        } onCancel: {
            Task { @MainActor in self.cancelWaiter(waiterID, of: request.id) }
        }
        try Task.checkCancellation()
        return decision
    }

    /// Stops one caller from waiting. If nobody else is waiting, the request
    /// is withdrawn and the sheet closes, without recording anything.
    private func cancelWaiter(_ waiterID: UUID, of requestID: UUID) {
        guard let continuation = waiters[requestID]?.removeValue(forKey: waiterID) else { return }
        if waiters[requestID]?.isEmpty == true {
            waiters[requestID] = nil
            pendingRequests.removeAll { $0.id == requestID }
        }
        continuation.resume(returning: .dismissed)
    }

    private func waitForPresenter() async throws {
        let deadline = ContinuousClock.now + presenterGracePeriod
        while presenterCount == 0 {
            guard ContinuousClock.now < deadline else { throw AIConsentError.noPresenter }
            try await Task.sleep(for: .milliseconds(20))
        }
    }
}
