import ImageIO
import XCTest

/// Opens the share sheet from the recap and takes the finished JPEGs out of the app's temporary
/// folder while it is open, so the real share images are kept beside the screenshots and checked.
final class ShareImageTests: FactumUITestCase {
    func testShareButtonOnACard() {
        launch()
        settleToday()
        guard tap("today.openDay") else { return }
        // The second card is the comparison.
        walkRecap(label: nil, limit: 2)
        let start = Date()
        guard tap("recap.share.card") else { return }
        waitForShareSheet()
        shot("80-share-sheet-card")
        XCTAssertEqual(keepSharedImages(since: start, name: "card").count, 1, "one JPEG for one card")
    }

    func testShareBar() {
        guard openShareCard() else { return }
        shot("81-share-card")

        var start = Date()
        if tap("share.share") {
            waitForShareSheet()
            shot("82-share-sheet")
            XCTAssertEqual(keepSharedImages(since: start, name: "share").count, 1, "Share gives one JPEG")
            guard dismissSheet() else { return }
        }
        start = Date()
        if tap("share.all") {
            waitForShareSheet()
            shot("83-share-all")
            // The example day has three cards with their own share button, plus the last one.
            XCTAssertGreaterThanOrEqual(keepSharedImages(since: start, name: "all").count, 3, "Share all")
            guard dismissSheet() else { return }
        }
        if tap("share.edit") {
            require("share.preview")
            wait(2)
            shot("84-share-edit")
            auditText("84-share-edit")
            app.swipeUp()
            wait(1)
            shot("85-share-edit-scrolled")
            tap("share.edit.done")
        }
    }

    /// The system photo picker; it needs no permission.
    func testMyPhotoOpensThePicker() {
        guard openShareCard(), tap("share.myPhoto") else { return }
        wait(4)
        shot("86-my-photo")
    }

    /// Saving asks for add only access. The answer is "no", which the app must handle.
    func testSaveAndDecline() {
        guard openShareCard(), tap("share.save") else { return }
        let alert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        if alert.waitForExistence(timeout: 8) {
            shot("87-save-permission")
            let decline = alert.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Don'")).firstMatch
            if decline.exists { decline.tap() }
        }
        wait(2)
        shot("88-save-declined")
        XCTAssertEqual(app.state, .runningForeground)
    }

    // MARK: Steps

    private func openShareCard() -> Bool {
        launch()
        settleToday()
        guard tap("today.openDay") else { return false }
        walkRecap(label: nil)
        return require("share.share", timeout: 10)
    }

    private func waitForShareSheet() {
        _ = app.otherElements["ActivityListView"].firstMatch.waitForExistence(timeout: 20)
        wait(2)
    }

    /// False when the recap could not be brought back.
    private func dismissSheet() -> Bool {
        // The sheet's own button: the recap behind it has a "Close" too.
        let close = app.otherElements["ActivityListView"].buttons["Close"].firstMatch
        if close.exists, close.isHittable {
            close.tap()
        } else {
            let middle = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55))
            middle.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1)))
        }
        wait(1.5)
        if element("share.share").exists, element("share.share").isHittable { return true }
        return openShareCard()
    }

    // MARK: The files

    /// Simulator apps share the Mac's file system, and their containers sit beside the test
    /// runner's. The share files live there until the sheet is dismissed.
    private func sharedImages(since start: Date) -> [URL] {
        let manager = FileManager.default
        let containers = URL(fileURLWithPath: NSHomeDirectory()).deletingLastPathComponent()
        var found: [URL] = []
        for container in (try? manager.contentsOfDirectory(at: containers, includingPropertiesForKeys: nil)) ?? [] {
            let metadata = container.appendingPathComponent(".com.apple.mobile_container_manager.metadata.plist")
            guard let data = try? Data(contentsOf: metadata),
                let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
                plist["MCMMetadataIdentifier"] as? String == "tech.mander.factum"
            else { continue }
            for folder in ["tmp", "Library/Caches"] {
                let root = container.appendingPathComponent(folder)
                let files = manager.enumerator(at: root, includingPropertiesForKeys: [.contentModificationDateKey])
                while let file = files?.nextObject() as? URL {
                    guard ["jpg", "jpeg"].contains(file.pathExtension.lowercased()),
                        let changed = try? file.resourceValues(forKeys: [.contentModificationDateKey])
                            .contentModificationDate,
                        changed >= start.addingTimeInterval(-1)
                    else { continue }
                    found.append(file)
                }
            }
        }
        return found.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// Attaches each file and checks the brief's rules: 1080 wide story or post, under 5 MB, and no
    /// location in the metadata.
    private func keepSharedImages(since start: Date, name: String) -> [URL] {
        let files = sharedImages(since: start)
        var lines: [String] = []
        for (index, file) in files.enumerated() {
            guard let data = try? Data(contentsOf: file),
                let source = CGImageSourceCreateWithData(data as CFData, nil),
                let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                let width = properties[kCGImagePropertyPixelWidth] as? Int,
                let height = properties[kCGImagePropertyPixelHeight] as? Int
            else {
                XCTFail("not an image: \(file.lastPathComponent)")
                continue
            }
            lines.append("\(file.lastPathComponent): \(width) x \(height) px, \(data.count) bytes")
            XCTAssertEqual(width, 1080, file.lastPathComponent)
            XCTAssertTrue([1350, 1920].contains(height), "\(file.lastPathComponent) is \(height) px high")
            XCTAssertLessThan(data.count, 5_000_000, file.lastPathComponent)
            XCTAssertNil(properties[kCGImagePropertyGPSDictionary], "location in \(file.lastPathComponent)")

            let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.jpeg")
            attachment.name = "share-\(textSize.rawValue)-\(name)-\(index + 1)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        note(lines.isEmpty ? "no share files found" : lines.joined(separator: "\n"), name: "share-\(name)-files")
        return files
    }
}
