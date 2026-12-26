// From a stored recap and the app model to a finished JPEG.

import FactumContent
import FactumCore
import FactumDesign
import SwiftUI

@MainActor
struct ShareMaker {
    let model: AppModel
    let direction: LayoutDirection
    let locale: Locale

    private var context: ShareContext {
        ShareContext(
            today: model.today, calendar: model.calendar, units: model.settings.units, name: model.settings.name,
            // Sample numbers are never passed off as the person's own. Demo mode is for screenshots.
            isExample: model.isExample && !model.options.isDemo, locale: locale,
            photoRoles: model.photos?.roles ?? [:])
    }

    /// The mark's switch is a stored setting; everything else is chosen each time. A Pro style
    /// falls back to Classic if the subscription has ended.
    func current(_ options: ShareOptions) -> ShareOptions {
        var options = options
        options.showMark = model.settings.showMarkOnShares
        if options.style.needsPro, !model.isAllowed(.extraShareStyles) { options.style = .classic }
        return options
    }

    func content(recap: Recap, cardIndex: Int, options: ShareOptions) async -> ShareCardContent? {
        guard let facts = SharePlan.facts(of: recap, cardIndex: cardIndex) else { return nil }
        var row: Comparison?
        var sentence: String?
        var highlight: String?
        if let result = facts.result {
            if case .comparison(let found)? = model.item(result.comparisonID) { row = found }
            sentence = model.sentence(for: result, voice: .me)
            if let sentence, let row { highlight = lime(in: sentence, row: row) }
        }
        var days: [DayTotals] = []
        if case .bestDay = facts { days = await model.snapshot(for: recap.period)?.days ?? [] }
        return ShareText.content(
            facts: facts, recap: recap, options: options, context: context, row: row, sentence: sentence,
            highlight: highlight, days: days)
    }

    /// The recap screens' rule, so the picture has the same lime words as the card.
    private func lime(in sentence: String, row: Comparison) -> String? {
        let key = "recap.lime.\(row.id)"
        let missing = "\u{F001}"
        let stored = Bundle.main.localizedString(forKey: key, value: missing, table: nil)
        let names = stored == missing || stored == key ? [row.subject] : [stored, row.subject]
        return RecapStory.lime(in: sentence, names: names)
    }

    func assets(for content: ShareCardContent) async -> ShareAssets {
        guard let id = content.photoID, let photo = model.photos?.photo(id) else { return ShareAssets() }
        var assets = ShareAssets()
        assets.focalPoint = photo.focalPoint
        assets.isCutout = photo.isCutout == true
        if case .rings = content.graphic { assets.geometry = HeroGeometry.load(photoID: id) }
        // The lap scene has its own colour treatment, and a cutout is not graded.
        assets.photo = await ShareImages.bundled(file: photo.file, graded: assets.geometry == nil && !assets.isCutout)
        return assets
    }

    /// The story or post picture of one card. Nil when the card may not be shared or cannot be drawn.
    func picture(recap: Recap, cardIndex: Int, options: ShareOptions, position: Int? = nil) async -> ShareFiles.Picture? {
        let options = current(options)
        let format: ShareFormat = options.format == .post ? .post : .story
        guard let content = await content(recap: recap, cardIndex: cardIndex, options: options) else { return nil }
        // Only Classic has a photo behind it.
        let assets = options.style == .classic ? await assets(for: content) : ShareAssets()
        let view = ShareCardView(
            content: content, format: format, showMark: options.showMark, assets: assets, style: options.style)
        return await file(view, size: ShareLayout.canvas(format), recap: recap, position: position)
    }

    /// One picture for every shareable card, in order. Empty if any of them failed.
    func allPictures(recap: Recap, options: ShareOptions) async -> [ShareFiles.Picture] {
        var pictures: [ShareFiles.Picture] = []
        for (position, index) in SharePlan.shareAllIndices(recap).enumerated() {
            guard let picture = await picture(recap: recap, cardIndex: index, options: options, position: position + 1)
            else { return [] }
            pictures.append(picture)
        }
        return pictures
    }

    /// The sticker on the person's own photo, redrawn 1080 pixels wide.
    func stickerPicture(
        recap: Recap, photo: ShareBitmap, content: ShareCardContent, placement: StickerPlacement, style: ShareStyle
    ) async -> ShareFiles.Picture? {
        let view = StickerCanvasView(
            photo: photo, content: content, placement: placement, showMark: model.settings.showMarkOnShares,
            direction: direction, style: current(ShareOptions(style: style)).style)
        let size = ShareLayout.canvas(.sticker, photoWidth: photo.size.width, photoHeight: photo.size.height)
        return await file(view, size: size, recap: recap, position: nil)
    }

    private func file(_ view: some View, size: CGSize, recap: Recap, position: Int?) async -> ShareFiles.Picture? {
        guard let bitmap = ShareRenderer.image(view, size: size, direction: direction, locale: locale),
            let data = await ShareImages.jpeg(bitmap)
        else { return nil }
        let name = ShareFiles.name(type: recap.type.rawValue, first: "\(recap.period.first)", position: position)
        return ShareFiles.Picture(name: name, data: data)
    }
}
