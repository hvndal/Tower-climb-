// The shared files: clean JPEG bytes, the size limit, and temporary files. Foundation only.

import Foundation

/// JPEG rules of section 5: under 5 MB and nothing hidden inside.
enum ShareJPEG {
    static let byteLimit = 5_000_000
    /// Tried in this order until the file is small enough.
    static let qualities: [Double] = [0.92, 0.86, 0.78, 0.68, 0.55, 0.4, 0.25]

    /// The first encoding that is clean and under the limit, or nil.
    static func encode(limit: Int = byteLimit, using encoder: (Double) -> Data?) -> Data? {
        for quality in qualities {
            guard let raw = encoder(quality), let clean = stripped(raw) else { continue }
            if clean.count < limit { return clean }
        }
        return nil
    }

    /// The same picture without metadata segments: EXIF and XMP (APP1), IPTC (APP13), comments
    /// and every other application segment, and anything after the end of the image. JFIF, the
    /// colour profile and Adobe's colour marker stay. Nil if this is not a JPEG.
    static func stripped(_ data: Data) -> Data? {
        let bytes = [UInt8](data)
        guard bytes.count > 4, bytes[0] == 0xFF, bytes[1] == 0xD8 else { return nil }
        var output: [UInt8] = [0xFF, 0xD8]
        output.reserveCapacity(bytes.count)
        var index = 2
        while index + 1 < bytes.count {
            guard bytes[index] == 0xFF else { return nil }
            let marker = bytes[index + 1]
            if marker == 0xFF {
                // A fill byte before a marker.
                index += 1
                continue
            }
            if marker == 0xD9 {
                output += [0xFF, 0xD9]
                return Data(output)
            }
            if marker == 0x01 || (0xD0...0xD7).contains(marker) {
                output += [0xFF, marker]
                index += 2
                continue
            }
            guard index + 3 < bytes.count else { return nil }
            let length = Int(bytes[index + 2]) << 8 | Int(bytes[index + 3])
            let end = index + 2 + length
            guard length >= 2, end <= bytes.count else { return nil }
            if keeps(marker, payload: bytes[(index + 4)..<end]) {
                output += bytes[index..<end]
            }
            index = end
            guard marker == 0xDA else { continue }
            // Entropy coded data runs until the next real marker.
            var next = index
            while next + 1 < bytes.count {
                if bytes[next] == 0xFF {
                    let follower = bytes[next + 1]
                    if follower != 0x00, follower != 0xFF, !(0xD0...0xD7).contains(follower) { break }
                }
                next += 1
            }
            guard next + 1 < bytes.count else { return nil }
            output += bytes[index..<next]
            index = next
        }
        return nil
    }

    /// The marker bytes of the segments before the first scan, for tests.
    static func headerMarkers(_ data: Data) -> [UInt8] {
        let bytes = [UInt8](data)
        var markers: [UInt8] = []
        var index = 2
        while index + 3 < bytes.count, bytes[index] == 0xFF {
            let marker = bytes[index + 1]
            markers.append(marker)
            if marker == 0xDA { break }
            index += 2 + (Int(bytes[index + 2]) << 8 | Int(bytes[index + 3]))
        }
        return markers
    }

    private static func keeps(_ marker: UInt8, payload: ArraySlice<UInt8>) -> Bool {
        switch marker {
        case 0xE0, 0xEE: true
        case 0xE2: payload.starts(with: Array("ICC_PROFILE".utf8))
        case 0xE1, 0xE3...0xED, 0xEF, 0xFE: false
        default: true
        }
    }
}

/// The temporary files handed to the share sheet. One folder per share, removed once the sheet has
/// really gone, and everything left over is removed at the next launch or share.
struct ShareFiles: Sendable {
    struct Picture: Sendable {
        /// Without extension. The apps that receive the file may show it.
        var name: String
        var data: Data
    }

    struct Batch: Sendable {
        var folder: URL
        var files: [URL]
    }

    var root: URL

    static var standard: ShareFiles {
        ShareFiles(root: FileManager.default.temporaryDirectory.appendingPathComponent("FactumShare", isDirectory: true))
    }

    func write(_ pictures: [Picture]) throws -> Batch {
        let folder = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var files: [URL] = []
        do {
            for picture in pictures {
                let url = folder.appendingPathComponent(picture.name + ".jpg", isDirectory: false)
                try picture.data.write(to: url, options: .atomic)
                files.append(url)
            }
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
        return Batch(folder: folder, files: files)
    }

    func remove(_ batch: Batch) {
        try? FileManager.default.removeItem(at: batch.folder)
    }

    /// Call only when no share sheet is open.
    func clearLeftovers() {
        try? FileManager.default.removeItem(at: root)
    }

    /// "factum-day-2026-12-22" or "factum-week-2026-12-14-2".
    static func name(type: String, first: String, position: Int? = nil) -> String {
        let base = "factum-\(type)-\(first)"
        return position.map { "\(base)-\($0)" } ?? base
    }
}
