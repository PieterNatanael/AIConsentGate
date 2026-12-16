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

    @Test func everyStringHasIndonesian() throws {
        let catalog = try StringCatalog.load()
        for key in catalog.strings.keys.sorted() {
            let value = catalog.translation(of: key, in: "id")
            #expect(value?.isEmpty == false, "Missing Indonesian for \"\(key)\"")
            if let value {
                #expect(Self.placeholders(value) == Self.placeholders(key),
                        "Placeholders differ in Indonesian for \"\(key)\"")
            }
        }
    }

    #endif

    @Test func builtBundleServesIndonesian() throws {
        let path = try #require(AIConsentGateResources.bundle.path(forResource: "id", ofType: "lproj"),
                                "The built bundle has no id.lproj")
        let indonesian = try #require(Bundle(path: path))
        #expect(indonesian.localizedString(forKey: "Allow", value: nil, table: nil) == "Izinkan")
        #expect(indonesian.localizedString(forKey: "Not now", value: nil, table: nil) == "Jangan Sekarang")
        #expect(indonesian.localizedString(forKey: "Allowed on %@.", value: nil, table: nil) == "Diizinkan pada %@.")
    }
}
