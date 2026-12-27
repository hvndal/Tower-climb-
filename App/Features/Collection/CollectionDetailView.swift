import FactumContent
import FactumCore
import FactumDesign
import SwiftUI
import UIKit

/// A frame zoomed to full screen: the photo, what was matched, its story and where the figure
/// comes from.
struct CollectionDetailView: View {
    @Environment(AppModel.self) private var model
    let item: CollectionShelf.Item
    @State private var image: UIImage?

    private var photo: PhotoManifest.Photo? { item.photoID.flatMap { model.photos?.photo($0) } }

    var body: some View {
        let title = CollectionCopy.title(item, model: model)
        ZStack {
            backdrop
            GeometryReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(CollectionCopy.date(item.entry, timeZone: model.calendar.timeZone))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.factumTextSecondary)
                        LimeHeadline(title, spec: .restHeadline.sized(36))
                        if let story { DetailText(story) }
                        if let runLine { DetailText(runLine, size: 16) }
                        Text(truthText)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Color.factumTextSecondary)
                        if let url = URL(string: item.source), let host = url.host() {
                            Link(destination: url) {
                                Label(L10n.string("collection.detail.source", host), systemImage: "arrow.up.right.square")
                                    .font(.footnote.weight(.semibold))
                                    .frame(minHeight: Metrics.minimumHitTarget)
                            }
                            .foregroundStyle(Color.factumTextPrimary)
                        }
                    }
                    .padding(.horizontal, Metrics.textMargin)
                    .padding(.vertical, 24)
                    // Text sits low, under the photo's subject, and scrolls when it is larger than the screen.
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .bottomLeading)
                }
            }
        }
        .background(Color.factumInk.ignoresSafeArea())
        .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("collection.detail")
        .task(id: item.photoID) {
            guard let photo else { return }
            let loaded = await CollectionPhotoCache.shared.image(file: photo.file, maxPixel: 2400, graded: false)
            guard !Task.isCancelled else { return }
            withAnimation(Motion.reduced) { image = loaded }
        }
    }

    @ViewBuilder
    private var backdrop: some View {
        if let photo, photo.isCutout != true, let image {
            PhotoBackdrop(
                image: Image(uiImage: image), imageSize: image.size, focalPoint: photo.focalPoint,
                fade: .tall, drifts: true)
            .transition(.opacity)
        } else if let photo, photo.isCutout == true {
            CollectionPhoto(photo: photo, anchor: CGPoint(x: 0.5, y: 0.34))
                .overlay { InkFade(.tall) }
                .ignoresSafeArea()
        } else {
            FactumGradientBackdrop()
        }
    }

    private var story: String? {
        let key: String
        switch item.words {
        case .featName(let id): key = FeatKeys.story(id)
        case .sentence(let result): key = ComparisonKeys.detail(result.comparisonID)
        }
        let text = L10n.string(key)
        // A row without a written line shows none, never the key.
        return text == key ? nil : text
    }

    private var truthText: String {
        switch item.truth {
        case .recorded: L10n.string("collection.truth.recorded")
        case .disputed: L10n.string("collection.truth.disputed")
        case .legend: L10n.string("collection.truth.legend")
        }
    }

    /// For something passed during a run: how long that run was.
    private var runLine: String? {
        guard item.entry.window == .run else { return nil }
        let run = model.runs.first { run in
            run.hits.contains { $0.featID == item.entry.itemID && model.calendar.day(of: $0.date) == item.entry.day }
        }
        return run.map {
            L10n.string("collection.detail.run", FactumFormat.distance($0.metres, units: model.settings.units))
        }
    }
}
