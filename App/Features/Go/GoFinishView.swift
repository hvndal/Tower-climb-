import FactumCore
import FactumDesign
import FactumRun
import MapKit
import SwiftUI

/// The finish: the route on a dark map with every feat pinned where it was hit, and "One run.
/// Five feats.". Only what was hit, never what was not.
struct GoFinishView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let record: RunRecord

    @Environment(AppModel.self) private var model
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var shareImage: Image?

    // Written out: with Xcode 27's @State macro the memberwise initializer may not be synthesized.
    init(record: RunRecord) {
        self.record = record
    }

    private var summary: RunSummary { RunSummary(record: record) }

    private var headline: String {
        GoText.summaryHeadline(activity: record.activity, featCount: record.hits.count)
    }

    private var detail: String {
        L10n.string(
            "go.summary.detail", FactumFormat.distance(record.metres, units: model.settings.units),
            FactumFormat.duration(record.movingSeconds))
    }

    /// The last feat's photo, or the runner.
    private var photo: GoPhoto? {
        for hit in record.hits.reversed() {
            if let photo = model.goPhoto(featID: hit.featID) { return photo }
        }
        return model.goRunnerPhoto
    }

    var body: some View {
        Group {
            // Wide enough that the names beside the pins stay on screen.
            if let bounds = RouteBounds(summary.route, padding: 2.5) {
                map(bounds)
            } else {
                withoutMap
            }
        }
        .overlay {
            if !record.hits.isEmpty {
                CelebrationOverlay()
            }
        }
        .task {
            // Start followed straight by End is not a run, and was not saved.
            if record.metres < 10, record.hits.isEmpty {
                model.run.dismissSummary()
                return
            }
            shareImage = GoShareCard(
                photo: photo, headline: headline, detail: detail, showsMark: model.settings.showMarkOnShares
            ).render(layoutDirection: layoutDirection)
        }
    }

    private func map(_ bounds: RouteBounds) -> some View {
        // The inset below keeps the framed route clear of the text.
        Map(initialPosition: .camera(bounds.tiltedCamera), interactionModes: [.pan, .zoom, .rotate, .pitch]) {
            RouteLine(summary.route)
            ForEach(summary.pins) { pin in
                RoutePin(
                    pin.location, label: GoText.standaloneName(pin.featID), isNewest: pin.isLast,
                    photo: model.goPhoto(featID: pin.featID)?.image)
            }
        }
        .factumMapStyle()
        .overlay {
            MapInkShade()
                .ignoresSafeArea()
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            panel(listsFeats: false)
                .background {
                    LinearGradient(
                        colors: [Color.factumInk.opacity(0), Color.factumInk.opacity(0.92), Color.factumInk],
                        startPoint: .top, endPoint: .bottom
                    )
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                }
        }
    }

    /// Without GPS there is no map, so the feats are listed instead.
    private var withoutMap: some View {
        ZStack {
            GoPhotoLayer(photo: photo, fade: .tall)
            ViewThatFits(in: .vertical) {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    panel(listsFeats: true)
                }
                ScrollView { panel(listsFeats: true) }
                    .defaultScrollAnchor(.bottom)
            }
        }
    }

    private func panel(listsFeats: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            LimeHeadline(headline, spec: .cardHeadline)
                .accessibilityIdentifier("go.summary.headline")
                .factumAppear(0)
            DetailText(detail)
                .factumAppear(1)
            if listsFeats {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(record.hits, id: \.featID) { hit in
                        DetailText(GoText.standaloneName(hit.featID), size: 16)
                    }
                }
                .padding(.top, 4)
                .factumAppear(2)
            } else {
                // Map pins are hard to reach with VoiceOver, so the feats are read from here too.
                VStack(spacing: 0) {
                    ForEach(record.hits, id: \.featID) { hit in
                        Color.clear
                            .frame(height: 1)
                            .accessibilityElement()
                            .accessibilityLabel(Text(GoText.standaloneName(hit.featID)))
                    }
                }
                .frame(width: 1)
            }
            actions
                .padding(.top, 8)
                .padding(.horizontal, Metrics.buttonMargin - Metrics.textMargin)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Metrics.textMargin)
        .padding(.top, 28)
        .padding(.bottom, 12)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("go.summary")
    }

    private var actions: some View {
        // Side by side, the words break apart at accessibility sizes.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 10))
            : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            Button(L10n.string("go.summary.done")) {
                if ReviewPolicy.isWinningRun(metres: record.metres, featCount: record.hits.count) {
                    model.recordWin("run:\(record.id)")
                }
                model.run.dismissSummary()
            }
            .buttonStyle(.factumGlassSecondary)
            .accessibilityIdentifier("go.summary.done")

            // The picture never has the route or a location on it. Its place is held while it is
            // drawn, so Done does not change width.
            ZStack {
                if let shareImage {
                    ShareLink(
                        item: shareImage,
                        preview: SharePreview(LocalizedStringResource("go.summary.share.preview"), image: shareImage)
                    ) {
                        Text(L10n.string("go.summary.share"))
                    }
                    .buttonStyle(.factumLime)
                    .transition(.opacity)
                } else {
                    Button(L10n.string("go.summary.share")) {}
                        .buttonStyle(.factumLime)
                        .disabled(true)
                        .transition(.opacity)
                }
            }
            .animation(Motion.fade, value: shareImage == nil)
        }
    }
}

/// The finish screen without controls, as a picture: a photo, the headline and the numbers. No
/// route, heart rate or location.
struct GoShareCard: View {
    let photo: GoPhoto?
    let headline: String
    let detail: String
    let showsMark: Bool

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            GoPhotoLayer(photo: photo, fade: .card)
            VStack(alignment: .leading, spacing: 12) {
                LimeHeadline(headline, spec: .shareHeadline)
                DetailText(detail)
                if showsMark {
                    ShareMark()
                        .padding(.top, 8)
                }
            }
            .padding(Metrics.textMargin)
        }
        .frame(width: 393, height: 698)
        .clipped()
    }

    @MainActor
    func render(layoutDirection: LayoutDirection) -> Image? {
        let renderer = ImageRenderer(
            content:
                environment(\.factumIsExport, true)
                .environment(\.colorScheme, .dark)
                .environment(\.layoutDirection, layoutDirection)
                .dynamicTypeSize(.large))
        renderer.scale = 3
        return renderer.uiImage.map { Image(uiImage: $0) }
    }
}
