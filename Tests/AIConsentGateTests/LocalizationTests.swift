import Foundation
import Testing
@testable import AIConsentGate

/// The parts of a String Catalog the tests read.
struct StringCatalog: Decodable {
    struct Entry: Decodable {
        var localizations: [String: Localization]?
    }
    struct Localization: Decodable {
        var stringUnit: StringUnit?
    }
    struct StringUnit: Decodable {
        var state: String
        var value: String
    }

    var sourceLanguage: String
    var strings: [String: Entry]

    /// The kit's catalog, read from the source tree.
    static func load() throws -> StringCatalog {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/AIConsentGate/Resources/Localizable.xcstrings")
        return try JSONDecoder().decode(StringCatalog.self, from: Data(contentsOf: url))
    }

    func translation(of key: String, in language: String) -> String? {
        guard let unit = strings[key]?.localizations?[language]?.stringUnit,
              unit.state == "translated"
        else { return nil }
        return unit.value
    }
}

@Suite("Localization")
struct LocalizationTests {
    /// Format placeholders such as %@ and %lld, in order.
    static func placeholders(_ string: String) -> [String] {
        string.matches(of: /%(?:\d+\$)?(?:lld|ld|d|@|f)/).map { String($0.output) }
    }

    // The two catalog checks read source files, which the iOS simulator may not
    // be allowed to open, so they run on macOS (`swift test`).
    #if os(macOS)
    @Test func catalogIsEnglishAndNotEmpty() throws {
        let catalog = try StringCatalog.load()
        #expect(catalog.sourceLanguage == "en")
        #expect(catalog.strings.count >= 30)
    }

    @Test(arguments: AIConsentGateResources.languages.filter { $0 != "en" })
    func everyStringIsTranslated(into language: String) throws {
        let catalog = try StringCatalog.load()
        for key in catalog.strings.keys.sorted() {
            let value = catalog.translation(of: key, in: language)
            #expect(value?.isEmpty == false, "Missing \(language) for \"\(key)\"")
            if let value {
                #expect(Self.placeholders(value) == Self.placeholders(key),
                        "Placeholders differ in \(language) for \"\(key)\"")
            }
        }
    }

    /// Indonesian speaks to the user as "kamu", like most Indonesian consumer
    /// apps, never the formal "Anda", so the kit's lines match the app around them.
    @Test func indonesianUsesTheInformalYou() throws {
        let catalog = try StringCatalog.load()
        for key in catalog.strings.keys.sorted() {
            guard let value = catalog.translation(of: key, in: "id") else { continue }
            #expect(!value.contains(/\bAnda\b/), "Formal \"Anda\" in Indonesian for \"\(key)\": \(value)")
        }
    }

    #endif

    /// "Not now" in each language, as the built bundle serves it.
    static let notNow: [String: String] = [
        "id": "Jangan Sekarang", "es": "Ahora no", "fr": "Plus tard", "de": "Nicht jetzt", "pt-BR": "Agora não",
        "ja": "今はしない", "ko": "나중에", "zh-Hans": "以后", "it": "Non ora", "nl": "Niet nu",
    ]

    @Test(arguments: AIConsentGateResources.languages.filter { $0 != "en" })
    func builtBundleServes(_ language: String) throws {
        let path = try #require(AIConsentGateResources.bundle.path(forResource: language, ofType: "lproj"),
                                "The built bundle has no \(language).lproj")
        let bundle = try #require(Bundle(path: path))
        #expect(bundle.localizedString(forKey: "Not now", value: nil, table: nil) == Self.notNow[language])
    }

    @Test func indonesianFormatsKeepTheirPlaceholder() throws {
        let path = try #require(AIConsentGateResources.bundle.path(forResource: "id", ofType: "lproj"))
        let indonesian = try #require(Bundle(path: path))
        #expect(indonesian.localizedString(forKey: "Allowed on %@.", value: nil, table: nil) == "Diizinkan pada %@.")
    }
}
