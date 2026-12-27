// The views the recap screens use: the small share button on a card and the glass bar of the last
// card. All of it is free.

import FactumCore
import FactumDesign
import SwiftUI
import UIKit

/// The small glass button next to close. Empty on cards that are never shared (the busiest hour,
/// "your type") and on the last card, which has `RecapShareBar` instead.
struct RecapCardShareButton: View {
    let recap: Recap
    let cardIndex: Int
    /// True from the tap until the share sheet is gone, so the story can hold still.
    var onSharingChange: @MainActor (Bool) -> Void = { _ in }

    @Environment(AppModel.self) private var model
    @Environment(\.layoutDirection) private var direction
    @Environment(\.locale) private var locale
    @State private var isBusy = false
    @State private var notice: ShareNotice?

    var body: some View {
        if SharePlan.hasCardButton(recap, cardIndex: cardIndex) {
            GlassCircleButton(systemImage: "square.and.arrow.up", label: L10n.string("share.button.card")) {
                share()
            }
            .accessibilityIdentifier("recap.share.card")
            .symbolEffect(.pulse, isActive: isBusy)
            .disabled(isBusy)
            .shareNotice($notice)
        }
    }

    private func share() {
        guard !isBusy else { return }
        isBusy = true
        onSharingChange(true)
        let maker = ShareMaker(model: model, direction: direction, locale: locale)
        Task {
            let picture = await maker.picture(recap: recap, cardIndex: cardIndex, options: ShareOptions())
            let shown = await ShareSheetPresenter.present(picture.map { [$0] } ?? []) { onSharingChange(false) }
            if !shown {
                notice = .renderFailed
                onSharingChange(false)
            }
            isBusy = false
        }
    }
}

/// The glass bar of the last card: Share, Share all, My photo, Save, Edit.
struct RecapShareBar: View {
    let recap: Recap

    @Environment(AppModel.self) private var model
    @Environment(\.layoutDirection) private var direction
    @Environment(\.locale) private var locale
    @State private var options = ShareOptions()
    @State private var isEditing = false
    @State private var isPickingPhoto = false
    /// The item being worked on: its symbol pulses.
    @State private var busy: ShareJob?
    @State private var notice: ShareNotice?

    private var maker: ShareMaker { ShareMaker(model: model, direction: direction, locale: locale) }

    var body: some View {
        if let index = SharePlan.mainCardIndex(recap) {
            ShareBar {
                ShareBarItem(title: L10n.string("share.action.share"), systemImage: "square.and.arrow.up", isPrimary: true) {
                    run(.share) { await ShareActions.share(await onePicture(index)) }
                }
                .symbolEffect(.pulse, isActive: busy == .share)
                .accessibilityIdentifier("share.share")
                // The share sheet's own "Save Images" saves them all; so does holding the button.
                ShareBarItem(title: L10n.string("share.action.shareAll"), systemImage: "square.on.square") {
                    run(.shareAll) { await ShareActions.share(await maker.allPictures(recap: recap, options: options)) }
                }
                .symbolEffect(.pulse, isActive: busy == .shareAll)
                .contextMenu {
                    Button(L10n.string("share.all.save"), systemImage: "arrow.down.to.line") {
                        run(.shareAll) { await ShareActions.save(await maker.allPictures(recap: recap, options: options)) }
                    }
                }
                .accessibilityIdentifier("share.all")
                ShareBarItem(title: L10n.string("share.action.photo"), systemImage: "photo") {
                    isPickingPhoto = true
                }
                .accessibilityIdentifier("share.myPhoto")
                ShareBarItem(title: L10n.string("share.action.save"), systemImage: "arrow.down.to.line") {
                    run(.save) { await ShareActions.save(await onePicture(index)) }
                }
                .symbolEffect(.pulse, isActive: busy == .save)
                .accessibilityIdentifier("share.save")
                ShareBarItem(title: L10n.string("share.action.edit"), systemImage: "slider.horizontal.3") {
                    isEditing = true
                }
                .accessibilityIdentifier("share.edit")
            }
            .disabled(busy != nil)
            .sheet(isPresented: $isEditing) {
                ShareEditView(recap: recap, cardIndex: index, options: $options)
                    .environment(model)
            }
            .stickerPicker(isPresented: $isPickingPhoto, recap: recap, cardIndex: index, options: options, notice: $notice)
            .shareNotice($notice)
        }
    }

    private func onePicture(_ index: Int) async -> [ShareFiles.Picture] {
        await maker.picture(recap: recap, cardIndex: index, options: options).map { [$0] } ?? []
    }

    private func run(_ job: ShareJob, _ work: @escaping @MainActor () async -> ShareNotice?) {
        guard busy == nil else { return }
        busy = job
        Task {
            notice = await work()
            busy = nil
        }
    }
}

/// What a share button set going, so that it alone shows it.
enum ShareJob {
    case share, shareAll, save
}

/// The picture's own shape, held while it is drawn.
struct SharePlaceholder: View {
    let size: CGSize
    let cornerRadius: CGFloat

    var body: some View {
        SkeletonBlock(cornerRadius: cornerRadius)
            .aspectRatio(size.width / size.height, contentMode: .fit)
            // VoiceOver hears the system's own "in progress".
            .accessibilityRepresentation { ProgressView() }
            .transition(.opacity)
    }
}

/// What Share and Save do with finished pictures. The result is what to tell the person, if anything.
@MainActor
enum ShareActions {
    static func share(_ pictures: [ShareFiles.Picture]) async -> ShareNotice? {
        await ShareSheetPresenter.present(pictures) ? nil : .renderFailed
    }

    static func save(_ pictures: [ShareFiles.Picture]) async -> ShareNotice? {
        guard !pictures.isEmpty else { return .renderFailed }
        return switch await PhotoSaver.save(pictures.map(\.data)) {
        case .saved: .saved(pictures.count)
        case .denied: .denied
        case .failed: .saveFailed
        }
    }
}

enum ShareNotice: Equatable {
    case saved(Int)
    case denied, saveFailed, renderFailed, photoFailed

    var title: String {
        switch self {
        case .saved(let count): L10n.string("share.save.done", count)
        case .denied: L10n.string("share.save.denied.title")
        case .saveFailed: L10n.string("share.save.failed")
        case .renderFailed: L10n.string("share.error.render")
        case .photoFailed: L10n.string("share.photo.failed")
        }
    }

    var haptic: FactumHaptic {
        if case .saved = self { .success } else { .error }
    }
}

private struct ShareNoticeAlert: ViewModifier {
    @Binding var notice: ShareNotice?
    @Environment(\.openURL) private var openURL

    func body(content: Content) -> some View {
        content
            .factumHaptic(trigger: notice) { _, new in new?.haptic }
            .alert(
                notice?.title ?? "",
                isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } }),
                presenting: notice
            ) { shown in
                if shown == .denied {
                    Button(L10n.string("share.save.openSettings")) {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    Button(L10n.string("share.cancel"), role: .cancel) {}
                } else {
                    Button(L10n.string("share.ok")) {}
                }
            } message: { shown in
                if shown == .denied { Text(L10n.string("share.save.denied.message")) }
            }
    }
}

extension View {
    func shareNotice(_ notice: Binding<ShareNotice?>) -> some View {
        modifier(ShareNoticeAlert(notice: notice))
    }
}
