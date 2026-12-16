import Foundation
import Testing
@testable import AIConsentGate
@testable import AIConsentGateOnDevice
#if canImport(FoundationModels)
import FoundationModels
#endif

// MARK: - Availability

@Suite("On-device availability")
struct OnDeviceAvailabilityTests {
    let indonesian = Locale.Language(identifier: "id")

    #if canImport(FoundationModels)
    @Test func mapsFrameworkAvailability() throws {
        guard #available(iOS 26, macOS 26, visionOS 26, *) else { return }
        typealias A = SystemLanguageModel.Availability
        #expect(OnDeviceAvailability(A.available, supportsLocale: true, language: indonesian) == .available)
        #expect(OnDeviceAvailability(A.available, supportsLocale: false, language: indonesian)
                == .unsupportedLanguage(indonesian))
        #expect(OnDeviceAvailability(A.unavailable(.deviceNotEligible), supportsLocale: true, language: indonesian)
                == .deviceNotEligible)
        #expect(OnDeviceAvailability(A.unavailable(.appleIntelligenceNotEnabled), supportsLocale: true, language: indonesian)
                == .appleIntelligenceNotEnabled)
        #expect(OnDeviceAvailability(A.unavailable(.modelNotReady), supportsLocale: true, language: indonesian)
                == .modelNotReady)
    }

    @Test func deviceProblemsComeBeforeLanguage() throws {
        guard #available(iOS 26, macOS 26, visionOS 26, *) else { return }
        // The user should fix settings first; telling them about the language
        // would hide the real problem.
        #expect(OnDeviceAvailability(.unavailable(.appleIntelligenceNotEnabled), supportsLocale: false, language: indonesian)
                == .appleIntelligenceNotEnabled)
    }
    #endif

    @Test func languageMatching() {
        // The 24 languages the model reported on macOS 27.2, in part.
        let supported: Set<Locale.Language> = ["en", "en-GB", "zh", "zh-HK", "zh-TW", "pt", "es-419"]
            .reduce(into: []) { $0.insert(Locale.Language(identifier: $1)) }
        func supports(_ id: String) -> Bool {
            OnDeviceModel.supports(Locale.Language(identifier: id), in: supported)
        }
        #expect(supports("en-US"))
        #expect(supports("en-ID"))       // English speaker in Indonesia
        #expect(supports("pt-BR"))
        #expect(supports("zh-Hant-TW"))
        #expect(!supports("id-ID"))      // Indonesian isn't supported
        #expect(!supports("id"))
        #expect(!supports("ms-MY"))
    }

    @Test func onlyAvailableIsAvailable() {
        let all: [OnDeviceAvailability] = [
            .available, .deviceNotEligible, .appleIntelligenceNotEnabled, .modelNotReady,
            .unsupportedLanguage(indonesian), .unsupportedOS, .unavailable,
        ]
        #expect(all.filter(\.isAvailable) == [.available])
    }

    @Test func respondFailsClearlyWhenUnavailable() async throws {
        let model = OnDeviceModel()
        let availability = model.availability(for: Locale(identifier: "id_ID"))
        guard !availability.isAvailable else { return }   // Indonesian may be supported one day.
        await #expect(throws: OnDeviceModelError.unavailable(availability)) {
            try await model.respond(to: "Halo", locale: Locale(identifier: "id_ID"))
        }
    }
}

// MARK: - Consent or on-device

@MainActor
@Suite("Consent or on-device")
struct FallbackTests {
    let disclosure = AIDataDisclosure(
        provider: .anthropic, version: 1,
        purpose: "To summarize text you select",
        dataSent: ["The text you select"],
        appPrivacyPolicyURL: URL(string: "https://example.com/privacy")!
    )

    func manager() -> AIConsentManager {
        let manager = AIConsentManager(disclosures: [disclosure], store: InMemoryConsentStore())
        manager.presenterGracePeriod = .zero
        manager.attachPresenter()
        return manager
    }

    func run(
        _ manager: AIConsentManager,
        onDevice availability: OnDeviceAvailability = .available
    ) async throws -> AIAnswer<String> {
        try await manager.requireConsent(
            for: .anthropic,
            { "cloud" },
            orOnDevice: { "device" },
            onDeviceAvailability: { availability }
        )
    }

    func shownRequest(_ manager: AIConsentManager) async throws -> ConsentRequest {
        let deadline = ContinuousClock.now + .seconds(2)
        while manager.currentRequest == nil, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(1))
        }
        return try #require(manager.currentRequest)
    }

    @Test func grantedUsesCloud() async throws {
        let manager = manager()
        try manager.grant(.anthropic)
        let answer = try await run(manager)
        #expect(answer == AIAnswer(value: "cloud", source: .cloud(.anthropic)))
    }

    @Test func allowingInTheSheetUsesCloud() async throws {
        let manager = manager()
        let call = Task { try await run(manager) }
        manager.resolve(try await shownRequest(manager), with: .granted)
        #expect(try await call.value.source == .cloud(.anthropic))
    }

    @Test func declinedUsesOnDeviceWithoutAsking() async throws {
        let manager = manager()
        try manager.deny(.anthropic)
        let answer = try await run(manager)
        #expect(answer == AIAnswer(value: "device", source: .onDevice))
        #expect(manager.pendingRequests.isEmpty)
    }

    @Test func notNowInTheSheetUsesOnDevice() async throws {
        let manager = manager()
        let call = Task { try await run(manager) }
        manager.resolve(try await shownRequest(manager), with: .denied)
        #expect(try await call.value.source == .onDevice)
    }

    @Test func dismissedUsesOnDeviceAndRecordsNothing() async throws {
        let manager = manager()
        let call = Task { try await run(manager) }
        manager.resolve(try await shownRequest(manager), with: .dismissed)
        #expect(try await call.value.source == .onDevice)
        #expect(manager.status(for: .anthropic) == .notDetermined)
    }

    @Test func neitherAvailableExplainsBoth() async throws {
        let manager = manager()
        try manager.deny(.anthropic)
        await #expect(throws: AIUnavailableError(consent: .declined(.anthropic), onDevice: .appleIntelligenceNotEnabled)) {
            try await run(manager, onDevice: .appleIntelligenceNotEnabled)
        }
    }

    @Test func setupErrorsAreNotHiddenByFallback() async throws {
        let manager = AIConsentManager(disclosures: [disclosure], store: InMemoryConsentStore())
        manager.presenterGracePeriod = .zero   // no presenter attached
        await #expect(throws: AIConsentError.noPresenter) { try await run(manager) }
    }
}

// MARK: - Localization

@Suite("On-device localization")
struct OnDeviceLocalizationTests {
    // Reads a source file, which the iOS simulator may not be allowed to open.
    #if os(macOS)
    @Test func everyExplanationIsTranslated() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/AIConsentGateOnDevice/Resources/Localizable.xcstrings")
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
        let strings = try #require(json?["strings"] as? [String: [String: Any]])
        #expect(strings.count == 7)
        for (key, entry) in strings {
            for language in AIConsentGateResources.languages where language != "en" {
                let localization = (entry["localizations"] as? [String: Any])?[language] as? [String: Any]
                let unit = localization?["stringUnit"] as? [String: String]
                #expect(unit?["state"] == "translated" && unit?["value"]?.isEmpty == false,
                        "Missing \(language) for \"\(key)\"")
            }
        }
    }

    #endif

    @Test func explanationResolvesInIndonesian() {
        var resource = OnDeviceAvailability.unsupportedLanguage(.init(identifier: "id")).explanation
        resource.locale = Locale(identifier: "id")
        #expect(String(localized: resource) == "Apple Intelligence belum mendukung bahasa Anda.")

        resource.locale = Locale(identifier: "en")
        #expect(String(localized: resource) == "Apple Intelligence doesn't support your language yet.")
    }
}
