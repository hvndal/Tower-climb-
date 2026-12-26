// The story and post pictures, and the sticker. Plain text, images and shapes only: no shaders,
// glass or blur, which ImageRenderer may leave blank. The same views are the preview and the file.

import FactumCore
import FactumDesign
import SwiftUI

/// The pictures a card needs.
struct ShareAssets {
    var photo: ShareBitmap?
    var focalPoint = FocalPoint()
    var isCutout = false
    /// Set when lap rings go around the real building.
    var geometry: HeroGeometry?
}

/// A designed story (360 x 640 pt) or post (360 x 450 pt).
struct ShareCardView: View {
    let content: ShareCardContent
    let format: ShareFormat
    let showMark: Bool
    let assets: ShareAssets
    var style = ShareStyle.classic
    /// Set on the preview only: tapping the mark hides or shows it.
    var onTapMark: (() -> Void)?

    private var isLime: Bool { style == .lime }
    private var isStory: Bool { format != .post }
    private var insets: ShareLayout.Insets { ShareLayout.insets(format) }
    private var size: CGSize { ShareLayout.canvas(isStory ? .story : .post) }

    var body: some View {
        ZStack {
            Color.factumInk
            switch style {
            case .classic: backdrop
            case .plain: FactumGradientBackdrop()
            case .lime: Color.factumLime
            }
            VStack(spacing: 14) {
                drawing
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                words
                    .padding(.leading, insets.leading)
                    .padding(.trailing, insets.trailing)
                    .shadow(color: .factumInk.opacity(style == .classic ? 0.6 : 0), radius: 8)
            }
            .padding(.top, insets.top)
            .padding(.bottom, insets.bottom)
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .environment(\.factumIsExport, true)
        .environment(\.colorScheme, .dark)
        .environment(\.dynamicTypeSize, .large)
    }

    // MARK: Backdrop

    @ViewBuilder
    private var backdrop: some View {
        if let photo = assets.photo, let geometry = assets.geometry, case .rings(let laps) = content.graphic {
            ZStack {
                LandmarkLapsView(
                    image: Image(decorative: photo.image, scale: 1), geometry: geometry, laps: laps,
                    containerAnchorY: 0.353, widthFactor: isStory ? 1.63 : 1.625)
                fade
            }
        } else if let photo = assets.photo, assets.isCutout {
            ZStack(alignment: .top) {
                FactumGradientBackdrop()
                Image(decorative: photo.image, scale: 1)
                    .resizable()
                    .scaledToFit()
                    .padding(.horizontal, 16)
                    .padding(.top, size.height * 0.18)
                fade
            }
            .environment(\.layoutDirection, .leftToRight)
        } else if let photo = assets.photo {
            // Laid out here and not with `PhotoBackdrop`, so no shader effect is attached at all.
            let frame = PhotoLayout.aspectFill(
                image: photo.size, container: size, focalPoint: assets.focalPoint, anchor: CGPoint(x: 0.5, y: 0.34))
            ZStack(alignment: .topLeading) {
                Image(decorative: photo.image, scale: 1)
                    .resizable()
                    .frame(width: frame.width, height: frame.height)
                    .offset(x: frame.minX, y: frame.minY)
                    .frame(width: size.width, height: size.height, alignment: .topLeading)
                    .clipped()
                fade
            }
            .environment(\.layoutDirection, .leftToRight)
        } else {
            FactumGradientBackdrop()
        }
    }

    /// The design's fade for share pictures: lightly shaded at the top, ink behind the words. It
    /// is not `InkFade`, whose dark top is there for the story's buttons, which a picture has none of.
    private var fade: some View {
        LinearGradient(
            stops: [
                .init(color: .factumInk.opacity(0.2), location: 0),
                .init(color: .factumInk.opacity(0), location: 0.26),
                .init(color: .factumInk.opacity(0), location: 0.46),
                .init(color: .factumInk, location: isStory ? 0.64 : 0.72),
                .init(color: .factumInk, location: 1),
            ],
            startPoint: .top, endPoint: .bottom)
    }

    // MARK: Drawing

    /// Everything above the words. Laps on the real building are part of the backdrop instead.
    @ViewBuilder
    private var drawing: some View {
        // The line drawings are lime, so on lime only the rings are drawn, in ink.
        if isLime {
            if case .rings(let laps) = content.graphic {
                FlatLapRings(laps: laps, isInk: true).padding(.horizontal, 44)
            } else {
                Color.clear
            }
        } else {
            lineDrawing
        }
    }

    @ViewBuilder
    private var lineDrawing: some View {
        switch content.graphic {
        case .none:
            Color.clear
        case .rings(let laps):
            if assets.geometry != nil && assets.photo != nil {
                Color.clear
            } else if assets.photo == nil {
                FlatLapRings(laps: laps)
                    .padding(.horizontal, 44)
                    .frame(maxHeight: .infinity)
            } else {
                FlatLapRings(laps: laps).padding(.horizontal, 70)
            }
        case .towards(let fraction, let start, let end):
            TowardsLineView(fraction: fraction, startLabel: start, endLabel: end)
                .padding(.leading, insets.leading)
                .padding(.trailing, insets.trailing)
        case .across(let crossings, let label):
            AcrossLineView(crossings: crossings, label: label)
                .padding(.leading, insets.leading)
                .padding(.trailing, insets.trailing)
        case .rising(let fraction, let label):
            RisingLineView(fraction: fraction, label: label)
        case .vertical(let up, let label):
            VerticalScaleView(direction: up ? .up : .down, value: 1, label: label)
        case .dayBars(let days):
            fittedBars(days)
        }
    }

    /// Seven bars have a fixed height, so they are scaled down where there is less room.
    private func fittedBars(_ days: [ShareDay]) -> some View {
        GeometryReader { proxy in
            let natural = CGFloat(days.count) * 56
            let scale = min(1, proxy.size.height / max(natural, 1))
            DayBarsView(days: days.map { DayBarsView.Day(name: $0.name, valueText: $0.valueText, value: $0.metres) })
                .frame(width: proxy.size.width / max(scale, 0.01))
                .scaleEffect(scale, anchor: .top)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
        }
    }

    // MARK: Words

    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(content.eyebrows.enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.system(size: isStory ? 14 : 13, weight: .semibold))
                    .foregroundStyle(isLime ? Color.factumTextOnLime : Color.factumTextSecondary)
                    .padding(.bottom, 4)
            }
            ShareHeadline(content: content, size: isStory ? 37 : 34, isInk: isLime)
                .padding(.top, content.eyebrows.isEmpty ? 0 : 4)
            if !content.stats.isEmpty {
                if let detail = content.detail { detailText(detail).padding(.top, 10) }
                ShareStatsRow(stats: content.stats, valueSize: isStory ? 21 : 19, isInk: isLime)
                    .padding(.top, isStory ? 14 : 12)
                mark.padding(.top, isStory ? 14 : 12)
            } else if isStory {
                if let detail = content.detail { detailText(detail).padding(.top, 12) }
                mark.padding(.top, 14)
            } else {
                // Post: the mark sits at the right end of the detail line.
                HStack(alignment: .center, spacing: 12) {
                    if let detail = content.detail { detailText(detail) }
                    Spacer(minLength: 0)
                    mark
                }
                .padding(.top, 16)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func detailText(_ text: String) -> some View {
        ShareDetail(text: text, size: isStory ? 15 : 13.5, isInk: isLime)
    }

    private var mark: some View {
        ShareMarkSlot(fontSize: isStory ? 17 : 15, isOn: showMark, onLime: isLime, action: onTapMark)
    }
}

/// The mark's place on a picture. Hidden, it draws nothing but keeps its space, so nothing else
/// moves. With an `action` (preview only) it is a button, outlined while hidden.
struct ShareMarkSlot: View {
    let fontSize: CGFloat
    let isOn: Bool
    var onLime = false
    var action: (() -> Void)?

    /// The tile with a white name on dark pictures, the logo made for lime on lime.
    @ViewBuilder
    private var artwork: some View {
        if onLime {
            FactumLogo(.onLime)
                .frame(height: fontSize * 1.75)
                .environment(\.layoutDirection, .leftToRight)
        } else {
            ShareMark(fontSize: fontSize)
        }
    }

    var body: some View {
        if let action {
            Button(action: action) {
                artwork
                    .opacity(isOn ? 1 : 0)
                    .overlay {
                        if !isOn {
                            RoundedRectangle(cornerRadius: fontSize * 0.4, style: .continuous)
                                .strokeBorder(Color.factumTextTertiary, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        }
                    }
                    .contentShape(Rectangle().inset(by: -14))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(isOn ? L10n.string("share.mark.hide") : L10n.string("share.mark.show")))
        } else {
            artwork
                .opacity(isOn ? 1 : 0)
                .accessibilityHidden(!isOn)
        }
    }
}

/// Two or three small totals: a big number with a tiny label under it.
struct ShareStatsRow: View {
    let stats: [ShareStat]
    let valueSize: CGFloat
    var isInk = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(Array(stats.enumerated()), id: \.offset) { _, stat in
                VStack(alignment: .leading, spacing: 2) {
                    Text(stat.value)
                        .font(.factum(.cardHeadline, size: valueSize, profile: .of(stat.value)))
                        .foregroundStyle(isInk ? Color.factumTextOnLime : Color.factumTextPrimary)
                    Text(stat.label)
                        .font(.system(size: valueSize * 0.55, weight: .semibold))
                        .foregroundStyle(isInk ? Color.factumTextOnLime : Color.factumTextSecondary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// Flat lap rings for the sticker, and for laps around places without a traced photo. Whole laps
/// are closed; the newest is brighter and drawn to its true fraction.
struct FlatLapRings: View {
    let laps: Double
    /// Ink rings, for lime backgrounds.
    var isInk = false

    var body: some View {
        Canvas { context, size in
            // Drawn on a 226 x 92 grid.
            let unit = size.width / 226
            let count = max(1, Int((laps - 1e-9).rounded(.up)))
            let radius = (106 - 6 * CGFloat(min(count - 1, 10))) * unit
            let rings = LapRings(
                laps: laps, center: CGPoint(x: size.width / 2, y: size.height / 2),
                radiusX: radius, radiusY: radius * 0.385, step: 6 * unit)
            for ring in rings.rings() {
                var path = Path()
                path.addLines(rings.polyline(for: ring))
                if ring.fraction >= 1 { path.closeSubpath() }
                context.stroke(
                    path,
                    with: .color(
                        isInk
                            ? .factumTextOnLime.opacity(ring.isNewest ? 1 : ring.opacity)
                            : ring.isNewest ? .factumLimeBright : .factumLime.opacity(ring.opacity)),
                    style: StrokeStyle(lineWidth: (ring.isNewest ? 3 : 1.7) * unit, lineCap: .round, lineJoin: .round))
            }
        }
        .aspectRatio(226.0 / 92.0, contentMode: .fit)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// The words in white with one lime part, or all in ink on lime.
struct ShareHeadline: View {
    let content: ShareCardContent
    let size: Double
    let isInk: Bool

    var body: some View {
        if isInk {
            Text(content.headline)
                .factumType(.cardHeadline.sized(size), for: content.headline)
                .foregroundStyle(Color.factumTextOnLime)
                .multilineTextAlignment(.leading)
                .minimumScaleFactor(0.6)
                .lineLimit(6)
                .accessibilityAddTraits(.isHeader)
        } else {
            LimeHeadline(content.headline, highlight: content.highlight, spec: .cardHeadline.sized(size))
                .lineLimit(6)
        }
    }
}

struct ShareDetail: View {
    let text: String
    let size: CGFloat
    let isInk: Bool

    var body: some View {
        Text(text)
            .font(.system(size: size, weight: .semibold))
            .foregroundStyle(isInk ? Color.factumTextOnLime : Color.factumTextDetail)
            .multilineTextAlignment(.leading)
    }
}

/// The sticker that goes on the person's own photo.
struct StickerView: View {
    let content: ShareCardContent
    let showMark: Bool
    var style = ShareStyle.classic
    var onTapMark: (() -> Void)?

    static let width: CGFloat = 242
    private var isLime: Bool { style == .lime }

    private var tile: Color {
        switch style {
        case .classic: .factumInk.opacity(0.84)
        case .plain: .clear
        case .lime: .factumLime
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            drawing
            ForEach(Array(content.eyebrows.enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(isLime ? Color.factumTextOnLime : Color.factumTextSecondary)
                    .padding(.bottom, 2)
            }
            ShareHeadline(content: content, size: 21, isInk: isLime)
                .fixedSize(horizontal: false, vertical: true)
            if !content.stats.isEmpty {
                if let detail = content.detail { detailText(detail).padding(.top, 8) }
                ShareStatsRow(stats: content.stats, valueSize: 15, isInk: isLime).padding(.top, 8)
            }
            HStack(spacing: 8) {
                if content.stats.isEmpty, let detail = content.detail { detailText(detail) }
                Spacer(minLength: 0)
                ShareMarkSlot(fontSize: 13, isOn: showMark, onLime: isLime, action: onTapMark)
            }
            .padding(.top, 11)
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 13)
        .frame(width: Self.width, alignment: .leading)
        .background(tile, in: .rect(cornerRadius: 28, style: .continuous))
        // Without a tile the shadow falls behind the letters and keeps them readable.
        .shadow(
            color: .black.opacity(style == .plain ? 0.85 : 0.45), radius: style == .plain ? 6 : 17,
            y: style == .plain ? 1 : 12)
    }

    private func detailText(_ text: String) -> some View {
        ShareDetail(text: text, size: 12, isInk: isLime)
    }

    @ViewBuilder
    private var drawing: some View {
        switch content.graphic {
        case .rings(let laps):
            FlatLapRings(laps: laps, isInk: isLime).padding(.bottom, 8)
        case .towards(let fraction, let start, let end) where !isLime:
            TowardsLineView(fraction: fraction, startLabel: start, endLabel: end).padding(.bottom, 8)
        default:
            EmptyView()
        }
    }
}

/// The person's photo with the sticker where they put it, laid out 360 points wide.
struct StickerCanvasView: View {
    let photo: ShareBitmap
    let content: ShareCardContent
    let placement: StickerPlacement
    let showMark: Bool
    /// The reading direction of the words. The photo and the sticker's place never mirror.
    let direction: LayoutDirection
    var style = ShareStyle.classic
    var onTapMark: (() -> Void)?

    var body: some View {
        let size = ShareLayout.canvas(.sticker, photoWidth: photo.size.width, photoHeight: photo.size.height)
        ZStack {
            Image(decorative: photo.image, scale: 1)
                .resizable()
                .scaledToFill()
                .frame(width: size.width, height: size.height)
                .clipped()
            StickerView(content: content, showMark: showMark, style: style, onTapMark: onTapMark)
                .environment(\.layoutDirection, direction)
                .scaleEffect(CGFloat(placement.scale))
                .rotationEffect(.degrees(placement.degrees))
                .position(x: CGFloat(placement.x) * size.width, y: CGFloat(placement.y) * size.height)
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .environment(\.layoutDirection, .leftToRight)
        .environment(\.factumIsExport, true)
        .environment(\.colorScheme, .dark)
        .environment(\.dynamicTypeSize, .large)
    }
}
