// The system share sheet and saving to Photos.

import Photos
import UIKit

extension Notification.Name {
    /// Posted on the main thread when the share sheet reports that a card was shared or saved there.
    static let factumCardShared = Notification.Name("tech.mander.factum.cardShared")
}

/// Presents `UIActivityViewController` with JPEG files only: no caption, link or message, because
/// added text is reported to make Instagram and TikTok disappear from the sheet. Which app was
/// chosen is ignored; only whether something was done with them is passed on.
@MainActor
enum ShareSheetPresenter {
    /// Removes files a previous run left behind. Call once at launch.
    static func clearLeftovers() {
        ShareFiles.standard.clearLeftovers()
    }

    /// False when nothing could be shown. `onDismiss` runs once the sheet is off the screen.
    static func present(
        _ pictures: [ShareFiles.Picture], onDismiss: @escaping @MainActor () -> Void = {}
    ) async -> Bool {
        guard !pictures.isEmpty, let top = await topViewController(), !(top is UIActivityViewController)
        else { return false }
        let files = ShareFiles.standard
        // No sheet is open here, so anything older is no longer needed.
        files.clearLeftovers()
        guard let batch = try? files.write(pictures) else { return false }

        let sheet = UIActivityViewController(activityItems: batch.files, applicationActivities: nil)
        let cleanup = ShareSheetCleanup(sheet: sheet, batch: batch, files: files, onDismiss: onDismiss)
        // This can fire while the sheet is still open, so it only asks whether the sheet has gone.
        sheet.completionWithItemsHandler = { _, completed, _, _ in
            if completed { NotificationCenter.default.post(name: .factumCardShared, object: nil) }
            cleanup.checkSoon()
        }
        // And this catches a sheet that was swiped away.
        let sentinel = DismissSentinel()
        sentinel.onLeaveWindow = { cleanup.checkSoon() }
        sheet.view.addSubview(sentinel)

        if let popover = sheet.popoverPresentationController {
            popover.sourceView = top.view
            popover.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.maxY - 1, width: 1, height: 1)
        }
        top.present(sheet, animated: true)
        return true
    }

    /// The controller to present from, waiting out a menu that is still closing.
    private static func topViewController() async -> UIViewController? {
        for _ in 0..<10 {
            let scene = UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .first { $0.activationState == .foregroundActive }
            guard var top = scene?.keyWindow?.rootViewController else { return nil }
            while let presented = top.presentedViewController, !presented.isBeingDismissed { top = presented }
            if top.presentedViewController == nil { return top }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return nil
    }
}

/// Deletes the shared files once the sheet is really off the screen.
@MainActor
private final class ShareSheetCleanup {
    private weak var sheet: UIViewController?
    private let batch: ShareFiles.Batch
    private let files: ShareFiles
    private let onDismiss: @MainActor () -> Void
    private var isDone = false

    init(
        sheet: UIViewController, batch: ShareFiles.Batch, files: ShareFiles,
        onDismiss: @escaping @MainActor () -> Void
    ) {
        self.sheet = sheet
        self.batch = batch
        self.files = files
        self.onDismiss = onDismiss
    }

    func checkSoon() {
        Task {
            // Long enough for a dismissal animation to finish.
            try? await Task.sleep(for: .milliseconds(800))
            removeIfGone()
        }
    }

    private func removeIfGone() {
        guard !isDone else { return }
        if let sheet, sheet.presentingViewController != nil { return }
        isDone = true
        files.remove(batch)
        onDismiss()
    }
}

private final class DismissSentinel: UIView {
    var onLeaveWindow: (() -> Void)?

    init() {
        super.init(frame: .zero)
        isHidden = true
        isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Only created in code")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { onLeaveWindow?() }
    }
}

/// Saves pictures with add-only access, which is asked for only here (or by Save Image in the
/// share sheet). Factum never reads the library.
enum PhotoSaver {
    enum Outcome: Sendable {
        case saved, denied, failed
    }

    /// Nonisolated, because Photos runs the change block on its own queue.
    @concurrent
    static func save(_ pictures: [Data]) async -> Outcome {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return .denied }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                for data in pictures {
                    PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
                }
            }
            return .saved
        } catch {
            return .failed
        }
    }
}
