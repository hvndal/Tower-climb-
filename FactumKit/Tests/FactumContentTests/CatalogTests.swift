import FactumCore
import Foundation
import Testing

@testable import FactumContent

@Suite struct CatalogTests {
    @Test func bundledCatalogLoadsWithUniqueIDs() throws {
        let catalog = try BundledCatalog.load(language: "en")
        #expect(catalog.version >= 1)
        #expect(catalog.comparisons.count == 255)
        #expect(catalog.feats.count >= 150)
        #expect(Set(catalog.comparisons.map(\.id)).count == catalog.comparisons.count)
        #expect(Set(catalog.feats.map(\.id)).count == catalog.feats.count)
    }

    @Test func everyResourceLoads() throws {
        _ = try BundledCatalog.load()
        _ = try PhotoManifest.load()
        #expect(try LocalLine.load().count == Repository.csv("brief/data/local-lines.csv").count)
        #expect(try RecapCopy.load().count == Repository.csv("brief/data/recap-copy.csv").count)
        #expect(try BundledCatalog.lineLanguages().keys.allSatisfy { !$0.hasPrefix("en") })
    }

    @Test func comparisonsMatchTheCSV() throws {
        let rows = try Repository.csv("brief/data/comparisons.csv")
        let comparisons = try BundledCatalog.load(language: "en").comparisons
        #expect(comparisons.count == rows.count)
        for (row, comparison) in zip(rows, comparisons) {
            #expect(comparison.id == row["id"])
            #expect(comparison.value == Length(landmarkMetres: Double(row["value_m"] ?? "") ?? -1), "\(comparison.id)")
            #expect(comparison.truth.rawValue == row["truth"], "\(comparison.id)")
            #expect(comparison.source == row["source"] && comparison.source.hasPrefix("http"), "\(comparison.id)")
            #expect(comparison.shareOK == (row["share_ok"] == "yes"), "\(comparison.id)")
            #expect(!comparison.detail.isEmpty && !comparison.detail.contains("{"), "\(comparison.id)")
            for form in LineForm.allCases {
                #expect(comparison.lines[form] ?? "" == row[form.csvColumn] ?? "", "\(comparison.id) \(form)")
            }
        }
    }

    @Test func everyComparisonSentenceIsInTheStringSourceInBothVoices() throws {
        let strings = try Repository.strings("comparisons")
        for comparison in try BundledCatalog.load(language: "en").comparisons {
            for (form, line) in comparison.lines {
                for voice in LineVoice.allCases {
                    let key = ComparisonKeys.line(comparison.id, form, voice)
                    let text = try #require(strings[key], "\(key)")
                    #expect(line.contains("{n}") == text.contains("%2$@"), "\(key): \(text)")
                    #expect(!text.contains("{n}"), "\(key)")
                    if voice == .me {
                        let words = text.lowercased().split { !$0.isLetter && $0 != "'" }
                        #expect(!words.contains { $0 == "you" || $0 == "your" || $0.hasPrefix("you'") }, "\(key): \(text)")
                    }
                }
            }
            #expect(strings[ComparisonKeys.detail(comparison.id)] != nil, "\(comparison.id)")
        }
    }

    @Test func everyFeatHasStringsASourceAndAWindow() throws {
        let strings = try Repository.strings("feats")
        for feat in try BundledCatalog.load(language: "en").feats {
            #expect(feat.value > 0 && !feat.windows.isEmpty, "\(feat.id)")
            #expect(feat.source.hasPrefix("http"), "\(feat.id)")
            for key in [FeatKeys.name(feat.id), FeatKeys.headline(feat.id), FeatKeys.story(feat.id)] {
                let text = try #require(strings[key], "\(key)")
                #expect(!text.isEmpty && !text.contains("{") && !text.contains("%"), "\(key): \(text)")
            }
            #expect(strings["feat.kind.\(feat.kind)"] != nil, "\(feat.id): \(feat.kind)")
        }
    }

    @Test func featSourcesAreCheckedRowsOrTwiceSourcedAdditions() throws {
        var allowed: Set<String> = []
        let held = try Repository.heldBackRows()
        for (index, row) in try Repository.csv("brief/data/checked-facts.csv").enumerated() {
            guard ["confirmed", "corrected"].contains(row["check"]), !held.contains(index) else { continue }
            allowed.insert((row["source"] ?? "").components(separatedBy: " ; ")[0].trimmingCharacters(in: .whitespaces))
        }
        for row in try Repository.csv("brief/data/comparisons.csv") { allowed.insert(row["source"] ?? "") }
        let added = try JSONDecoder().decode(
            [String: [String]].self, from: Repository.data("Content/source/sources-added.json"))
        for (id, urls) in added {
            #expect(Set(urls).count >= 2, "\(id)")
            allowed.insert(urls[0])
        }
        for feat in try BundledCatalog.load(language: "en").feats {
            #expect(allowed.contains(feat.source), "\(feat.id): \(feat.source)")
        }
    }

    @Test func nothingBannedShips() throws {
        let strings = try Repository.strings("feats")
        let text = strings.values.joined(separator: "\n")
        // A few of the living athletes named in the checked facts.
        for name in ["Bolt", "Sawe", "Assefa", "Kejelcha", "Kerr", "Messi", "Pogacar", "Ledecky", "Rick Hansen", "Gibb", "Lorena"] {
            #expect(!text.contains(name), "\(name)")
        }
        #expect(!text.contains("Ironman"))
        for feat in try BundledCatalog.load(language: "en").feats {
            #expect(!feat.id.contains("uluru") && !feat.id.contains("salt_march") && !feat.id.contains("selma"), "\(feat.id)")
        }
    }

    @Test func storeRegionsHaveHomeFeats() throws {
        let feats = try BundledCatalog.load(language: "en").feats
        for region in ["US", "GB", "CA", "AU", "IN", "ZA", "NO", "SE", "DK", "FI", "BE", "NL", "JP", "KR", "DE", "AT",
                       "CH", "FR", "IT", "ES", "MX", "BR", "PT", "TW", "HK", "GR"] {
            #expect(feats.count { $0.regions.contains(region) } >= 3, "\(region)")
        }
    }

    /// The table in section 6 of the base brief, against the shipped feats.
    @Test(arguments: [
        (PeriodKind.day, 0.0, 16, "colosseum_height"),
        (.day, 5300, 0, "zoo_elephant_day"),
        (.month, 0, 108, "eiffel_tower_height"),
        (.week, 42_200, 0, "marathon"),
        (.day, 1000, 0, "apollo11_whole_walk"),
    ])
    func briefMatchingTable(kind: PeriodKind, metres: Double, flights: Int, expected: String) throws {
        let today = DayStamp(year: 2026, month: 12, day: 22)
        let period: ActivityPeriod = switch kind {
        case .week: .week(containing: today, calendar: CalendarContext())
        case .month: .month(containing: today)
        default: .day(today)
        }
        let snapshot = ActivitySnapshot(period: period, walkingRunningMetres: metres, flightsClimbed: flights)
        let feat = FeatMatcher().match(
            snapshot, feats: try BundledCatalog.load(language: "en").feats, collection: [], today: today, region: nil)
        #expect(feat?.id == expected)
    }

    @Test func aLanguageWithoutItsOwnLinesGetsEveryRow() throws {
        #expect(try BundledCatalog.load(language: "en-GB").comparisons.count == 255)
        #expect(try BundledCatalog.load(language: "xx").comparisons.count == 255)
        for (language, ids) in try BundledCatalog.lineLanguages() {
            #expect(try BundledCatalog.load(language: language).comparisons.map(\.id).sorted() == ids.sorted())
        }
    }

    /// A 30 m day still gets a comparison, and its sentence reads properly.
    @Test(arguments: [UInt64(0), 1, 2, 3, 4, 5, 6, 7])
    func aTinyDayGetsAComparison(seed: UInt64) throws {
        let catalog = try BundledCatalog.load(language: "en")
        let snapshot = ActivitySnapshot(period: .day(DayStamp(year: 2026, month: 12, day: 22)), walkingRunningMetres: 30, steps: 40)
        var history = DeckHistory()
        let recap = RecapAssembler().recap(
            RecapRequest(
                type: .day, snapshot: snapshot, calendar: CalendarContext(), installSeed: seed, region: "US",
                now: Date(timeIntervalSinceReferenceDate: 800_000_000)),
            catalog: catalog, history: &history)
        let result = try #require(recap?.card(.forComparison)?.payload.comparisonResult)
        let row = try #require(catalog.comparisons.first { $0.id == result.comparisonID })
        let sentence = try #require(ComparisonText.english(row, verdict: result.verdict))
        #expect(sentence.hasPrefix("You ") && sentence.hasSuffix("."), "\(sentence)")
        #expect(!sentence.contains("{") && !sentence.contains("%"), "\(sentence)")
    }

    @Test func thirtyMetresIsAboutABlueWhale() throws {
        let row = try #require(try BundledCatalog.load(language: "en").comparisons.first { $0.id == "blue_whale_length" })
        let verdict = ComparisonEvaluator().verdict(for: row, covered: LengthRange(personMetres: 30))
        #expect(ComparisonText.english(row, verdict: verdict) == "You went the length of the longest blue whale ever measured.")
    }

    @Test func photosExistAndCoverEveryReference() throws {
        let manifest = try PhotoManifest.load()
        let catalog = try BundledCatalog.load(language: "en")
        let ids = Set(manifest.photos.map(\.id))
        for photo in manifest.photos {
            #expect(FileManager.default.fileExists(atPath: Repository.url("Shared/Photos/\(photo.file)").path), "\(photo.file)")
            #expect((0...1).contains(photo.focalPoint.x) && (0...1).contains(photo.focalPoint.y), "\(photo.id)")
            for overlay in photo.overlays {
                let numbers = (overlay.points ?? []).flatMap { $0 } + (overlay.occluder ?? []).flatMap { $0 }
                #expect(numbers.allSatisfy { (0...1).contains($0) }, "\(photo.id)")
                #expect(overlay.kind == .ring ? overlay.ring != nil && overlay.occluder != nil : overlay.points?.count ?? 0 >= 2)
            }
        }
        #expect(!manifest.photos.contains { $0.file.contains("example-own-photo") })
        #expect(manifest.roles.values.allSatisfy(ids.contains))
        #expect((catalog.comparisons.compactMap(\.photoID) + catalog.feats.compactMap(\.photoID)).allSatisfy(ids.contains))
    }

    @Test func everyComparisonAndFeatHasAPhoto() throws {
        let manifest = try PhotoManifest.load()
        let catalog = try BundledCatalog.load(language: "en")
        let items = catalog.comparisons.map { ($0.id, $0.photoID) } + catalog.feats.map { ($0.id, $0.photoID) }
        for (id, photoID) in items {
            let photo = photoID.flatMap(manifest.photo)
            #expect(photo != nil, "\(id) has no photo in the manifest")
            guard let photo else { continue }
            for path in ["Shared/Photos/\(photo.file)", "Watch/Photos/watch-\(photo.file)"] {
                #expect(FileManager.default.fileExists(atPath: Repository.url(path).path), "\(id): \(path)")
            }
        }
    }
}

private enum Repository {
    static func url(_ path: String) -> URL {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<4 { root.deleteLastPathComponent() }
        return root.appendingPathComponent(path)
    }

    static func data(_ path: String) throws -> Data {
        try Data(contentsOf: url(path))
    }

    /// The English text of each key in `Localization/en/<area>.json`.
    static func strings(_ area: String) throws -> [String: String] {
        struct Entry: Decodable {
            var en: String
        }
        return try JSONDecoder().decode([String: Entry].self, from: data("Localization/en/\(area).json")).mapValues(\.en)
    }

    static func heldBackRows() throws -> Set<Int> {
        struct Row: Decodable {
            var row: Int
        }
        return Set(try JSONDecoder().decode([Row].self, from: data("Content/needs-legal-review.json")).map(\.row))
    }

    static func csv(_ path: String) throws -> [[String: String]] {
        var records: [[String]] = []
        var record: [String] = []
        var field = String.UnicodeScalarView()
        var quoted = false
        var previous: Unicode.Scalar = " "
        for scalar in String(decoding: try data(path), as: UTF8.self).unicodeScalars {
            if quoted {
                if scalar == "\"" { quoted = false } else { field.append(scalar) }
            } else if scalar == "\"" {
                if previous == "\"" { field.append(scalar) }
                quoted = true
            } else if scalar == "," {
                record.append(String(field))
                field = .init()
            } else if scalar == "\n" {
                record.append(String(field))
                records.append(record)
                record = []
                field = .init()
            } else if scalar != "\r" && scalar != "\u{FEFF}" {
                field.append(scalar)
            }
            previous = scalar
        }
        if !field.isEmpty || !record.isEmpty {
            record.append(String(field))
            records.append(record)
        }
        let header = records.first ?? []
        return records.dropFirst().filter { $0.count == header.count }.map {
            Dictionary(uniqueKeysWithValues: zip(header, $0))
        }
    }
}
