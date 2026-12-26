import Foundation

@testable import FactumCore

// Foundation has its own `ComparisonResult`; this file and the other engine tests mean ours.
typealias ComparisonResult = FactumCore.ComparisonResult

/// Reads the CSV files of the brief, so the tests use the exact same data as the reference.
enum BriefData {
    static let folder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("brief/data")

    static func rows(_ name: String) throws -> [[String: String]] {
        let text = try String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)
        var records: [[String]] = []
        var record: [String] = []
        var field = ""
        var quoted = false
        var iterator = text.unicodeScalars.makeIterator()
        var pending: Unicode.Scalar?
        while let c = pending ?? iterator.next() {
            pending = nil
            if quoted {
                if c == "\"" {
                    let next = iterator.next()
                    if next == "\"" { field.unicodeScalars.append("\"") } else { quoted = false; pending = next }
                } else {
                    field.unicodeScalars.append(c)
                }
            } else if c == "\"" {
                quoted = true
            } else if c == "," {
                record.append(field); field = ""
            } else if c == "\n" {
                record.append(field); field = ""
                records.append(record); record = []
            } else if c != "\r" && c != "\u{FEFF}" {
                field.unicodeScalars.append(c)
            }
        }
        if !field.isEmpty || !record.isEmpty { record.append(field); records.append(record) }
        guard let header = records.first else { return [] }
        return records.dropFirst().filter { $0.count == header.count }.map {
            Dictionary(uniqueKeysWithValues: zip(header, $0))
        }
    }

    /// The rows the brief says count as having a photo.
    static let photoRows: Set<String> = [
        "colosseum_lap", "colosseum_height", "golden_gate_length", "golden_gate_tower_height", "marathon",
        "zoo_elephant_day", "zoo_elephant_week", "tokyo_tower_height", "challenger_deep", "average_ocean_depth",
        "deepest_whale_dive", "garden_snail_day", "space_karman_line", "space_tenth", "space_fifth", "space_quarter",
        "space_third", "space_half", "space_three_quarters", "jet_cruise_altitude", "jp_yamanote_loop", "han_river_swim",
    ]

    static let comparisons: [Comparison] = {
        do {
            return try rows("comparisons.csv").enumerated().map { order, row in
                var lines: [LineForm: String] = [:]
                for form in LineForm.allCases {
                    if let line = row[form.csvColumn], !line.isEmpty { lines[form] = line }
                }
                return Comparison(
                    id: row["id"]!, place: row["place"]!, subject: row["subject"]!, deck: Deck(rawValue: row["deck"]!)!,
                    core: row["core"] == "yes", metric: ComparisonMetric(rawValue: row["metric"]!)!,
                    value: Length(landmarkMetres: Double(row["value_m"]!)!),
                    minimum: Length(landmarkMetres: Double(row["min_m"]!)!),
                    maximum: Length(landmarkMetres: Double(row["max_m"]!)!),
                    truth: TruthLabel(rawValue: row["truth"]!)!,
                    use: ComparisonUse(rawValue: row["use"]!)!, lines: lines, detail: row["detail"]!,
                    window: ComparisonWindow(rawValue: row["window"]!)!,
                    regions: row["region"]!.split(separator: " ").map(String.init), vivid: Int(row["vivid"]!)!,
                    shareOK: row["share_ok"] == "yes", wheelchairOK: row["wheelchair_ok"] == "yes",
                    asOf: row["as_of"]!.isEmpty ? nil : row["as_of"], kind: row["kind"]!, source: row["source"]!,
                    note: row["note"]!, photoID: photoRows.contains(row["id"]!) ? row["id"] : nil, fileOrder: order)
            }
        } catch {
            fatalError("Cannot read comparisons.csv: \(error)")
        }
    }()

    static let byID = Dictionary(uniqueKeysWithValues: comparisons.map { ($0.id, $0) })
}

struct TestCatalog: ContentCatalog {
    var version = 1
    var comparisons = BriefData.comparisons
    var feats: [Feat] = []
}
