// "My photo": pick a photo, then drag, pinch and turn the sticker on it. PhotosPicker needs no
// photo permission; it only picks.

import FactumCore
import FactumDesign
import PhotosUI
import SwiftUI

private struct ChosenPhoto: Identifiable {
    let id = UUID()
    let bitmap: ShareBitmap
}

@MainActor
private func loadPhoto(_ item: PhotosPickerItem) async -> ShareBitmap? {
    guard let picked = try? await item.loadTransferable(type: PickedPhoto.self) else { return nil }
    return await ShareImages.picked(picked.data)
}

/// The picker, then the editor once a photo has been read.
private struct StickerPickerFlow: ViewModifier {
    @Binding var isPresented: Bool
    let recap: Recap
    let cardIndex: Int
    let options: ShareOptions
    @Binding var notice: ShareNotice?

    @Environment(AppModel.self) private var model
    @State private var item: PhotosPickerItem?
    @State private var chosen: ChosenPhoto?

    func body(content: Content) -> some View {
        content
            .photosPicker(isPresented: $isPresented, selection: $item, matching: .images)
            .onChange(of: item) { _, new in
                guard let new else { return }
                // So that the same photo can be picked again.
                item = nil
                Task {
                    if let bitmap = await loadPhoto(new) {
                        chosen = ChosenPhoto(bitmap: bitmap)
                    } else {
                        notice = .photoFailed
                    }
                }
            }
            .fullScreenCover(item: $chosen) { photo in
                StickerEditorView(recap: recap, cardIndex: cardIndex, options: options, photo: photo.bitmap)
                    .environment(model)
            }
    }
}

extension View {
    func stickerPicker(
        isPresented: Binding<Bool>, recap: Recap, cardIndex: Int, options: ShareOptions,
        notice: Binding<ShareNotice?>
    ) -> some View {
        modifier(
            StickerPickerFlow(
                isPresented: isPresented, recap: recap, cardIndex: cardIndex, options: options, notice: notice))
    }
}

struct StickerEditorView: View {
    let recap: Recap
    let cardIndex: Int
    let options: ShareOptions

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.layoutDirection) private var direction
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var photo: ShareBitmap
    @State private var style: ShareStyle
    @State private var content: ShareCardContent?
    @State private var placement = StickerPlacement()
    @State private var item: PhotosPickerItem?
    @State private var isPickingPhoto = false
    @State private var busy: ShareJob?
    @State private var notice: ShareNotice?
    @GestureState private var drag = CGSize.zero
    @GestureState private var zoom: CGFloat = 1
    @GestureState private var turn = 0.0

    init(recap: Recap, cardIndex: Int, options: ShareOptions, photo: ShareBitmap) {
        self.recap = recap
        self.cardIndex = cardIndex
        self.options = options
        _photo = State(initialValue: photo)
        _style = State(initialValue: options.style)
    }

    private var maker: ShareMaker { ShareMaker(model: model, direction: direction, locale: locale) }

    var body: some View {
        NavigationStack {
            Group {
                // At the largest text sizes the words and buttons would squeeze the photo away.
                if typeSize.isAccessibilitySize {
                    ScrollView { editor }
                } else {
                    editor
                }
            }
            .background(Color.factumInk.ignoresSafeArea())
            .navigationTitle(L10n.string("share.photo.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.string("share.edit.done")) { dismiss() }
                }
            }
            .photosPicker(isPresented: $isPickingPhoto, selection: $item, matching: .images)
            .onChange(of: item) { _, new in
                guard let new else { return }
                item = nil
                Task {
                    if let bitmap = await loadPhoto(new) {
                        photo = bitmap
                        placement = StickerPlacement()
                    } else {
                        notice = .photoFailed
                    }
                }
            }
            .shareNotice($notice)
        }
        .preferredColorScheme(.dark)
        .task {
            content = await maker.content(recap: recap, cardIndex: cardIndex, options: maker.current(options))
            if content == nil { notice = .renderFailed }
        }
    }

    private var editor: some View {
        VStack(spacing: 14) {
            if typeSize.isAccessibilitySize {
                canvas
                    .frame(maxWidth: .infinity)
                    .containerRelativeFrame(.vertical) { height, _ in height * 0.6 }
            } else {
                canvas
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Text(L10n.string("share.photo.hint"))
                .font(.footnote)
                .foregroundStyle(Color.factumTextSecondary)
                .multilineTextAlignment(.center)
            ShareStylePicker(style: $style)
            buttons
        }
        .padding(.horizontal, Metrics.buttonMargin)
        .padding(.bottom, 12)
    }

    // MARK: Canvas

    private var canvas: some View {
        ZStack {
            let size = ShareLayout.canvas(.sticker, photoWidth: photo.size.width, photoHeight: photo.size.height)
            if let content {
                stickerCanvas(content, size: size)
            } else {
                SharePlaceholder(size: size, cornerRadius: 18)
            }
        }
        .animation(Motion.fade, value: content == nil)
    }

    private func stickerCanvas(_ content: ShareCardContent, size: CGSize) -> some View {
        GeometryReader { proxy in
            let scale = min(proxy.size.width / size.width, proxy.size.height / size.height)
            let shown = CGSize(width: size.width * scale, height: size.height * scale)
            StickerCanvasView(
                photo: photo, content: content, placement: live(in: shown),
                showMark: model.settings.showMarkOnShares, direction: direction,
                style: maker.current(ShareOptions(style: style)).style, onTapMark: toggleMark
            )
            .scaleEffect(scale)
            .frame(width: shown.width, height: shown.height)
            .clipShape(.rect(cornerRadius: 18, style: .continuous))
            .contentShape(.rect)
            .gesture(dragging(in: shown))
            .simultaneousGesture(pinching)
            .simultaneousGesture(turning)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(L10n.string("share.photo.sticker")))
            .accessibilityValue(Text(content.headline))
            .accessibilityAdjustableAction { change in
                placement = placement.zoomed(by: change == .increment ? 1.1 : 0.9)
            }
            .accessibilityActions {
                Button(L10n.string("share.photo.move.up")) { placement = placement.moved(dx: 0, dy: -0.08) }
                Button(L10n.string("share.photo.move.down")) { placement = placement.moved(dx: 0, dy: 0.08) }
                Button(L10n.string("share.photo.move.left")) { placement = placement.moved(dx: -0.08, dy: 0) }
                Button(L10n.string("share.photo.move.right")) { placement = placement.moved(dx: 0.08, dy: 0) }
                Button(L10n.string("share.photo.turn.left")) { placement = placement.turned(by: -5) }
                Button(L10n.string("share.photo.turn.right")) { placement = placement.turned(by: 5) }
                Button(model.settings.showMarkOnShares
                    ? L10n.string("share.mark.hide") : L10n.string("share.mark.show")) { toggleMark() }
            }
            // Finger movements are physical, so this never mirrors.
            .environment(\.layoutDirection, .leftToRight)
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    /// The committed place plus whatever the fingers are doing now.
    private func live(in shown: CGSize) -> StickerPlacement {
        placement
            .moved(dx: drag.width / max(shown.width, 1), dy: drag.height / max(shown.height, 1))
            .zoomed(by: zoom)
            .turned(by: turn)
    }

    private func dragging(in shown: CGSize) -> some Gesture {
        DragGesture()
            .updating($drag) { value, state, _ in state = value.translation }
            .onEnded { value in
                placement = placement.moved(
                    dx: value.translation.width / max(shown.width, 1),
                    dy: value.translation.height / max(shown.height, 1))
            }
    }

    private var pinching: some Gesture {
        MagnifyGesture()
            .updating($zoom) { value, state, _ in state = value.magnification }
            .onEnded { value in placement = placement.zoomed(by: value.magnification) }
    }

    private var turning: some Gesture {
        RotateGesture()
            .updating($turn) { value, state, _ in state = value.rotation.degrees }
            .onEnded { value in placement = placement.turned(by: value.rotation.degrees) }
    }

    // MARK: Actions

    private var buttons: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button(L10n.string("share.photo.change")) { isPickingPhoto = true }
                    .buttonStyle(.factumGlassSecondary)
                Button(L10n.string("share.action.save")) {
                    run(.save) { await ShareActions.save(await picture()) }
                }
                .buttonStyle(.factumGlassSecondary)
                .factumBusy(busy == .save)
            }
            Button(L10n.string("share.action.share")) {
                run(.share) { await ShareActions.share(await picture()) }
            }
            .buttonStyle(.factumLime)
            .factumBusy(busy == .share)
        }
        .disabled(busy != nil || content == nil)
    }

    private func toggleMark() {
        Task { await model.updateSettings { $0.showMarkOnShares.toggle() } }
    }

    private func picture() async -> [ShareFiles.Picture] {
        guard let content else { return [] }
        let picture = await maker.stickerPicture(
            recap: recap, photo: photo, content: content, placement: placement, style: style)
        return picture.map { [$0] } ?? []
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
