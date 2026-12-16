import AIConsentGate
import AIConsentGateOnDevice
import SwiftUI

/// The gated AI feature: summarize text with Claude if the user allows it,
/// otherwise with Apple's on-device model.
struct SummarizeView: View {
    @Environment(AIConsentManager.self) private var consent

    @State private var text = String(localized: "Apple updated its App Review Guidelines so that apps must tell users when personal data goes to third-party AI, and ask first. Apps that skip this step can be rejected. A clear consent screen, a way to withdraw consent later and an on-device fallback cover most of what reviewers look for.", comment: "Sample text the demo summarizes.")
    @State private var outcome: Outcome?
    @State private var isWorking = false

    enum Outcome {
        case answer(String, AIAnswerSource)
        case declined(OnDeviceAvailability)
        case dismissed
        case failed(String)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    DemoNotice()

                    TextEditor(text: $text)
                        .frame(minHeight: 160)
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .background(.fill.quaternary, in: .rect(cornerRadius: 12))
                        .accessibilityLabel(Text("Text to summarize"))

                    Button {
                        Task { await summarize() }
                    } label: {
                        Label("Summarize", systemImage: "sparkles")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(isWorking || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    if isWorking {
                        ProgressView().frame(maxWidth: .infinity)
                    }

                    if let outcome {
                        OutcomeView(outcome: outcome) {
                            Task {
                                if await consent.requestConsent(for: .anthropic) {
                                    await summarize()
                                }
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Summarize")
        }
    }

    private func summarize() async {
        isWorking = true
        defer { isWorking = false }
        let input = text

        do {
            let answer = try await consent.requireConsent(for: .anthropic) {
                try await SimulatedCloudAI.summarize(input)
            } orOnDevice: {
                try await OnDeviceModel(instructions: "Summarize the user's text in two short sentences.")
                    .respond(to: input)
            }
            outcome = .answer(answer.value, answer.source)
        } catch let error as AIUnavailableError {
            switch error.consent {
            case .dismissed: outcome = .dismissed
            default: outcome = .declined(error.onDevice)
            }
        } catch is CancellationError {
            outcome = nil
        } catch {
            outcome = .failed(error.localizedDescription)
        }
    }
}

/// Makes clear that this is a demo: nothing is really sent.
private struct DemoNotice: View {
    var body: some View {
        Label {
            Text("Demo: the cloud call is simulated, so nothing leaves this device. In your app, this is where you'd call Claude.")
        } icon: {
            Image(systemName: "info.circle")
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }
}

private struct OutcomeView: View {
    let outcome: SummarizeView.Outcome
    let turnOnCloudAI: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch outcome {
            case .answer(let summary, let source):
                SourceBadge(source: source)
                Text(summary)
                    .textSelection(.enabled)

            case .declined(let onDevice):
                Label("Cloud AI is off", systemImage: "icloud.slash")
                    .font(.headline)
                Text(onDevice.explanation)
                Button("Turn on cloud AI", action: turnOnCloudAI)
                    .buttonStyle(.bordered)

            case .dismissed:
                Label("Nothing was sent", systemImage: "hand.raised")
                    .font(.headline)
                Text("You closed the question without choosing. You'll be asked again next time.")

            case .failed(let message):
                Label("Something went wrong", systemImage: "exclamationmark.triangle")
                    .font(.headline)
                Text(message)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.fill.quaternary, in: .rect(cornerRadius: 12))
    }
}

private struct SourceBadge: View {
    let source: AIAnswerSource

    var body: some View {
        switch source {
        case .cloud(let provider):
            Label("Answered by \(provider.displayName)", systemImage: "cloud")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.tint)
        case .onDevice:
            Label("Answered on this device", systemImage: "iphone")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.green)
        }
    }
}

/// Stands in for a real Claude call so the demo runs without an API key.
/// It never touches the network.
enum SimulatedCloudAI {
    static func summarize(_ text: String) async throws -> String {
        try await Task.sleep(for: .seconds(1))
        let firstSentence = text.split(whereSeparator: { ".!?".contains($0) }).first.map(String.init) ?? text
        return String(localized: "Simulated summary: \(firstSentence.trimmingCharacters(in: .whitespaces)).")
    }
}
